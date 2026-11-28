import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/restore_report.dart';
import '../remote/supabase/cloud_data_source.dart';
import 'conflict_store.dart';
import 'connectivity_service.dart';

/// UI-visible synchronization state (spec Task 04 & Task 25 indicators).
enum SyncState {
  /// Cloud unreachable / signed out — everything still works locally.
  offline,

  /// Changes saved locally; sync scheduled (debounce window).
  pending,

  /// Upload/download in progress.
  syncing,

  /// All local changes are safely in the cloud.
  synced,

  /// Last attempt failed — automatic retry scheduled.
  error,

  /// Unresolved multi-device conflicts detected — user action required (spec §75).
  conflict,
}

/// Lets repositories ask the engine to run a sync cycle.
abstract interface class SyncTrigger {
  /// Schedules a debounced sync cycle (call after every local write).
  void scheduleSync();

  /// Runs a sync cycle immediately.
  Future<void> syncNow();
}

/// Implemented by repositories that can push their pending rows.
abstract interface class SyncPusher {
  /// Uploads all pending rows. Returns the number of rows uploaded.
  ///
  /// MUST be idempotent: re-uploading an already-synced row is a no-op
  /// (upsert by id + rows marked synced only after success).
  Future<int> pushPending();
}

/// Implemented by repositories that can PULL from cloud with conflict resolution (Task 25).
abstract interface class SyncPuller {
  /// Pulls cloud changes since [since].
  /// Returns (inserted, updated, conflicts).
  Future<({int inserted, int updated, int conflicts})> pull(DateTime since);
}

/// Legacy / table puller (Task 04).
abstract interface class TablePuller {
  /// Fetches rows from the cloud and stores them into local SQLite.
  Future<int> pull();
}

/// The heart of offline-first operation.
///
/// WRITE PATH (instant, always works offline):
///   Repository writes to local SQLite → marks row `pending`
///   → calls [scheduleSync] (debounced).
///
/// SYNC PATH (background):
///   Engine waits for connectivity + authentication
///   Phase 1: PULL changes since lastSyncAt and detect conflicts
///   Phase 2: PUSH pending rows to cloud (idempotent upserts)
///   Phase 3: Save lastSyncAt
class SyncEngine implements SyncTrigger {
  SyncEngine({
    required this.cloud,
    required this.connectivity,
    this.debounce = const Duration(seconds: 3),
    this.retryBase = const Duration(seconds: 30),
    this.retryMax = const Duration(minutes: 15),
  });

  final CloudDataSource cloud;
  final ConnectivityService connectivity;

  /// Wait after the LAST write before uploading (protects against
  /// syncing on every keystroke — Task 05 autosave).
  final Duration debounce;

  /// First retry delay after a failure; doubles each time.
  final Duration retryBase;

  /// Upper bound for retry delays.
  final Duration retryMax;

  final ConflictStore _conflictStore = ConflictStore();

  /// Conflicts detected during pull (spec §75).
  ConflictStore get conflictStore => _conflictStore;

  String? _lastErrorMessage;
  String? get lastErrorMessage => _lastErrorMessage;

  final Map<Type, SyncPusher> _pushers = {};
  final Map<Type, SyncPuller> _pullers = {};
  final Map<Type, TablePuller> _tablePullers = {};
  final StreamController<SyncState> _states =
      StreamController<SyncState>.broadcast();

  Timer? _debounceTimer;
  Timer? _retryTimer;
  StreamSubscription<bool>? _availabilitySub;
  StreamSubscription<bool>? _connectivitySub;

  bool _running = false;
  bool _dirty = false;
  bool _started = false;
  int _failures = 0;

  SyncState _state = SyncState.offline;

  SyncState get state => _state;
  Stream<SyncState> get stateStream => _states.stream;

  void _log(String msg) => print('[SyncEngine] $msg');

  /// Registers a puller for conflict-aware pull phase (Task 25).
  void registerPuller(SyncPuller puller) =>
      _pullers[puller.runtimeType] = puller;

  /// Registers a repository's pusher and/or puller. Registration order =
  /// execution order (parent tables before children for FK integrity).
  void register(dynamic syncable) {
    if (syncable is SyncPusher) {
      _pushers[syncable.runtimeType] = syncable;
    }
    if (syncable is SyncPuller) {
      _pullers[syncable.runtimeType] = syncable;
    }
    if (syncable is TablePuller) {
      _tablePullers[syncable.runtimeType] = syncable;
    }
  }

  /// Starts listening to connectivity + auth changes (idempotent).
  void start() {
    if (_started) return;
    _started = true;

    _availabilitySub = cloud.syncAvailabilityStream.listen((available) {
      if (available) {
        syncNow();
      } else {
        _cancelRetry();
        _setState(SyncState.offline);
      }
    });

    _connectivitySub = connectivity.onlineChanges.listen((online) {
      if (online && cloud.canSync) {
        syncNow();
      } else if (!online) {
        _cancelRetry();
        _setState(SyncState.offline);
      }
    });
  }

  @override
  void scheduleSync() {
    _log('scheduleSync: dirty=$_dirty running=$_running reachable=${_isReachable()}');
    _dirty = true;
    if (_running) return;
    if (!_isReachable()) {
      _log('scheduleSync: NOT reachable, aborting');
      return;
    }
    _cancelRetry();
    _setState(SyncState.pending);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      _log('scheduleSync: debounce fired, calling syncNow');
      syncNow();
    });
  }

  Completer<void>? _syncCompleter;

  @override
  Future<void> syncNow() async {
    _log('syncNow: started started=$_started running=$_running reachable=${_isReachable()}');
    if (!_started) {
      _log('syncNow: not started, aborting');
      return;
    }
    if (_running) {
      _log('syncNow: already running, setting dirty=true');
      _dirty = true;
      return _syncCompleter?.future;
    }
    if (!_isReachable()) {
      _log('syncNow: NOT reachable, setting offline');
      _setState(SyncState.offline);
      return;
    }

    _running = true;
    _syncCompleter = Completer<void>();
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    try {
      _setState(SyncState.syncing);
      _log('syncNow: state=syncing');

      // ── Phase 1: PULL (cloud → local — Task 25) ─────────────
      final lastSync = await _getLastSyncAt();
      final since = lastSync ?? DateTime(2000, 1, 1);
      _log('syncNow: lastSync=$lastSync since=$since');

      for (final puller in _pullers.values) {
        _log('syncNow: pulling ${puller.runtimeType}');
        await puller.pull(since);
        _log('syncNow: pull done ${puller.runtimeType}');
      }

      // ── Phase 2: PUSH (batched pushers) ─────────────────────
      var guard = 0;
      while (guard++ < 5) {
        _dirty = false;
        for (final pusher in _pushers.values) {
          _log('syncNow: pushing ${pusher.runtimeType}');
          final count = await pusher.pushPending();
          _log('syncNow: push done ${pusher.runtimeType} (pushed $count rows)');
        }
        if (!_dirty) break;
      }

      // ── Phase 3: Save lastSyncAt ─────────────────────────────
      await _saveLastSyncAt(DateTime.now());
      _log('syncNow: lastSyncAt saved');

      _failures = 0;
      _lastErrorMessage = null;
      _setState(_conflictStore.hasConflicts
          ? SyncState.conflict
          : SyncState.synced);
      _log('syncNow: complete state=$_state');
    } catch (e, st) {
      _failures++;
      _log('syncNow: ERROR failureCount=$_failures error=$e stack=$st');
      final errStr = e.toString().toLowerCase();
      final isAuthError = errStr.contains('401') ||
          errStr.contains('403') ||
          errStr.contains('jwt') ||
          errStr.contains('token') ||
          errStr.contains('unauthorized') ||
          errStr.contains('authexception');
      if (isAuthError) {
        _log('syncNow: Auth token error, setting offline to avoid retry loop');
        _lastErrorMessage = 'Session expired. Please sign in again to sync.';
        _setState(SyncState.offline);
        _cancelRetry();
      } else {
        _lastErrorMessage = e.toString();
        _setState(SyncState.error);
        _scheduleRetry();
      }
    } finally {
      _running = false;
      final completer = _syncCompleter;
      _syncCompleter = null;
      completer?.complete();
    }
  }

  /// Runs a pull-only cycle to fetch all cloud records into local SQLite.
  Future<RestoreReport> pullNow() async {
    if (!_started || !_isReachable()) return const RestoreReport();
    _setState(SyncState.syncing);
    try {
      var entriesCount = 0;
      var lookupsCount = 0;
      var mediaCount = 0;
      var otherCount = 0;

      // Execute pullers in FK order: lookups → entries → blocks → media → others
      final pullerList = _tablePullers.values.toList();
      pullerList.sort((a, b) {
        int rank(TablePuller p) {
          final name = p.runtimeType.toString();
          if (name.contains('Lookup')) return 1;
          if (name.contains('Diary')) return 2;
          if (name.contains('Block')) return 3;
          if (name.contains('Media')) return 4;
          return 5;
        }
        return rank(a).compareTo(rank(b));
      });

      for (final puller in pullerList) {
        try {
          final count = await puller.pull();
          final name = puller.runtimeType.toString();
          if (name.contains('Diary')) {
            entriesCount += count;
          } else if (name.contains('Lookup')) {
            lookupsCount += count;
          } else if (name.contains('Media')) {
            mediaCount += count;
          } else {
            otherCount += count;
          }
        } catch (pullErr) {
          _log('pullNow: error pulling ${puller.runtimeType}: $pullErr');
        }
      }

      _failures = 0;
      _setState(_conflictStore.hasConflicts
          ? SyncState.conflict
          : SyncState.synced);

      return RestoreReport(
        entries: entriesCount,
        photos: mediaCount,
        categoriesAndMoods: lookupsCount,
        other: otherCount,
      );
    } catch (_) {
      _setState(SyncState.error);
      return const RestoreReport();
    }
  }

  // ── lastSyncAt persistence ────────────────────────────────────

  Future<DateTime?> _getLastSyncAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString('dear_diary.lastSyncAt');
      if (value == null) return null;
      return DateTime.tryParse(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveLastSyncAt(DateTime time) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('dear_diary.lastSyncAt', time.toIso8601String());
    } catch (_) {}
  }

  bool _isReachable() => connectivity.isOnline && cloud.canSync;

  void _scheduleRetry() {
    _retryTimer?.cancel();
    var delay = retryBase;
    final shift = _failures - 1;
    if (shift > 0) {
      delay *= 1 << (shift > 6 ? 6 : shift);
    }
    if (delay > retryMax) delay = retryMax;
    _retryTimer = Timer(delay, () => syncNow());
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _setState(SyncState next) {
    if (next == _state) return;
    _state = next;
    if (!_states.isClosed) {
      _states.add(next);
    }
  }

  Future<void> dispose() async {
    _started = false;
    _debounceTimer?.cancel();
    _cancelRetry();
    await _availabilitySub?.cancel();
    await _connectivitySub?.cancel();
    if (!_states.isClosed) {
      await _states.close();
    }
  }
}
