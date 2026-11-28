import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Contract for network reachability information.
abstract interface class ConnectivityService {
  /// Best-known online state (cached; updated by [onlineChanges]).
  bool get isOnline;

  /// Emits whenever connectivity changes.
  Stream<bool> get onlineChanges;

  void dispose();
}

/// connectivity_plus implementation.
///
/// NOTE: "online" here means a network interface is up — it does NOT
/// guarantee internet. The SyncEngine verifies real reachability by
/// attempting the upload and retrying on failure.
class ConnectivityPlusService implements ConnectivityService {
  ConnectivityPlusService() {
    _resultsSub = _connectivity.onConnectivityChanged.listen(
      _applyResults,
      onError: (Object _) {}, // never crash on platform errors
    );
    _connectivity.checkConnectivity().then(_applyResults).catchError((_) {});
  }

  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _resultsSub;

  bool _online = true; // optimistic until the first check completes

  @override
  bool get isOnline => _online;

  @override
  Stream<bool> get onlineChanges => _changes.stream;

  void _applyResults(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (online != _online) {
      _online = online;
      _changes.add(online);
    }
  }

  @override
  void dispose() {
    _resultsSub?.cancel();
    _changes.close();
  }
}
