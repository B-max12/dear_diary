import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unified status for both summary row and detail backup view (Section 08).
enum DriveBackupPhase {
  disconnected,
  waiting,
  syncing,
  upToDate,
  pendingChanges,
  error,
}

class DriveBackupState {
  const DriveBackupState({
    this.connectedEmail,
    this.phase = DriveBackupPhase.disconnected,
    this.lastVerifiedBackupAt,
    this.localRevision = 0,
    this.lastBackedUpRevision = 0,
    this.autoBackupEnabled = false,
    this.progress,
    this.errorMessage,
    this.pendingAccountSwitchEmail,
  });

  final String? connectedEmail;
  final DriveBackupPhase phase;
  final DateTime? lastVerifiedBackupAt;
  final int localRevision;
  final int lastBackedUpRevision;
  final bool autoBackupEnabled;

  /// Null means indeterminate progress; 0.0..1.0 means measured upload progress.
  final double? progress;
  final String? errorMessage;

  /// Set when a user signs into a DIFFERENT account while unbacked local
  /// changes exist — requires explicit consent before uploading to new account.
  final String? pendingAccountSwitchEmail;

  bool get isConnected =>
      connectedEmail != null && connectedEmail!.trim().isNotEmpty;

  int get pendingChangesCount =>
      (localRevision - lastBackedUpRevision).clamp(0, 999999);

  bool get hasPendingChanges => pendingChangesCount > 0;

  bool get isUpToDate =>
      isConnected &&
      phase == DriveBackupPhase.upToDate &&
      !hasPendingChanges &&
      lastVerifiedBackupAt != null;

  DriveBackupState copyWith({
    String? connectedEmail,
    bool clearConnectedEmail = false,
    DriveBackupPhase? phase,
    DateTime? lastVerifiedBackupAt,
    int? localRevision,
    int? lastBackedUpRevision,
    bool? autoBackupEnabled,
    double? progress,
    bool clearProgress = false,
    String? errorMessage,
    bool clearError = false,
    String? pendingAccountSwitchEmail,
    bool clearPendingAccountSwitch = false,
  }) {
    return DriveBackupState(
      connectedEmail:
          clearConnectedEmail ? null : (connectedEmail ?? this.connectedEmail),
      phase: phase ?? this.phase,
      lastVerifiedBackupAt: lastVerifiedBackupAt ?? this.lastVerifiedBackupAt,
      localRevision: localRevision ?? this.localRevision,
      lastBackedUpRevision: lastBackedUpRevision ?? this.lastBackedUpRevision,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      progress: clearProgress ? null : (progress ?? this.progress),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingAccountSwitchEmail: clearPendingAccountSwitch
          ? null
          : (pendingAccountSwitchEmail ?? this.pendingAccountSwitchEmail),
    );
  }
}

/// Deterministic, per-account Google Drive Backup state machine (Section 08).
///
/// Guarantees:
/// - Backup is strictly separate from two-way sync.
/// - Local edits are saved locally first and batched before auto-upload.
/// - Edits made mid-upload increment [localRevision] above the in-flight
///   revision so completion NEVER falsely marks Up to Date!
/// - Failures preserve [lastVerifiedBackupAt] and expose Retry.
/// - Opt-out or disconnect immediately cancels pending auto-backup timers.
/// - Switching accounts while pending changes exist requires explicit consent.
class DriveBackupCoordinator extends Notifier<DriveBackupState> {
  static const String _kAutoBackupKey = 'dear_diary.auto_drive_backup';
  static const String _kLastBackupAccountKey = 'dear_diary.drive_account_email';

  Timer? _batchTimer;
  bool _uploadInFlight = false;

  @override
  DriveBackupState build() {
    ref.onDispose(() => _batchTimer?.cancel());
    _restorePrefs();
    return const DriveBackupState();
  }

  Future<void> _restorePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final auto = prefs.getBool(_kAutoBackupKey) ?? false;
      final iso = prefs.getString('dear_diary.last_drive_backup_iso');
      final lastAt = iso != null ? DateTime.tryParse(iso) : null;
      final savedAccount = prefs.getString(_kLastBackupAccountKey);
      state = state.copyWith(
        autoBackupEnabled: auto,
        lastVerifiedBackupAt: lastAt,
        connectedEmail: savedAccount,
        phase: savedAccount != null
            ? (lastAt != null
                ? DriveBackupPhase.upToDate
                : DriveBackupPhase.pendingChanges)
            : DriveBackupPhase.disconnected,
      );
    } catch (_) {}
  }

  /// Connects [email]. If a DIFFERENT account was previously active and there
  /// are pending changes, pauses automatic upload until explicit consent.
  Future<bool> connectAccount(
    String email, {
    bool consentToTransferPending = false,
  }) async {
    final prev = state.connectedEmail;
    final switchedAccount = prev != null && prev != email;
    if (switchedAccount && state.hasPendingChanges && !consentToTransferPending) {
      _batchTimer?.cancel();
      state = state.copyWith(
        pendingAccountSwitchEmail: email,
        phase: DriveBackupPhase.waiting,
      );
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastBackupAccountKey, email);
    state = state.copyWith(
      connectedEmail: email,
      clearPendingAccountSwitch: true,
      clearError: true,
      phase: state.hasPendingChanges
          ? DriveBackupPhase.pendingChanges
          : (state.lastVerifiedBackupAt != null
              ? DriveBackupPhase.upToDate
              : DriveBackupPhase.waiting),
    );
    return true;
  }

  /// Immediately stops scheduled auto-uploads and clears account connection.
  Future<void> disconnectAccount() async {
    _batchTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLastBackupAccountKey);
    await prefs.setBool(_kAutoBackupKey, false);
    state = state.copyWith(
      clearConnectedEmail: true,
      autoBackupEnabled: false,
      clearProgress: true,
      clearError: true,
      clearPendingAccountSwitch: true,
      phase: DriveBackupPhase.disconnected,
    );
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    if (!enabled) _batchTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoBackupKey, enabled);
    state = state.copyWith(autoBackupEnabled: enabled);
  }

  /// Records a durable local edit. If an upload is currently in flight, this
  /// bumps [localRevision] past the in-flight snapshot so the app NEVER marks
  /// "Up to date" until a follow-up backup covers this edit too!
  void recordLocalChange({
    Future<DateTime> Function()? autoBackupRunner,
    Duration batchWindow = const Duration(seconds: 12),
  }) {
    final nextRev = state.localRevision + 1;
    state = state.copyWith(
      localRevision: nextRev,
      phase: _uploadInFlight
          ? DriveBackupPhase.syncing
          : (state.isConnected
              ? DriveBackupPhase.pendingChanges
              : DriveBackupPhase.disconnected),
    );

    if (state.isConnected &&
        state.autoBackupEnabled &&
        state.pendingAccountSwitchEmail == null &&
        autoBackupRunner != null) {
      _batchTimer?.cancel();
      _batchTimer = Timer(batchWindow, () {
        if (state.isConnected && state.autoBackupEnabled && !_uploadInFlight) {
          unawaited(runBackup(autoBackupRunner));
        }
      });
    }
  }

  void updateProgress(double? fraction) {
    if (!_uploadInFlight) return;
    state = state.copyWith(
      phase: DriveBackupPhase.syncing,
      progress: fraction?.clamp(0.0, 1.0),
      clearProgress: fraction == null,
    );
  }

  /// Runs a single-flight backup covering the snapshot at [capturedRevision].
  /// Prevents overlapping retries, retains edits made mid-upload, and preserves
  /// previous [lastVerifiedBackupAt] on failure.
  Future<bool> runBackup(Future<DateTime> Function() uploader) async {
    if (_uploadInFlight) return false;
    if (!state.isConnected) {
      state = state.copyWith(
        phase: DriveBackupPhase.error,
        errorMessage: 'Connect a Google Drive account before backing up.',
      );
      return false;
    }

    _uploadInFlight = true;
    final capturedRevision = state.localRevision;
    state = state.copyWith(
      phase: DriveBackupPhase.syncing,
      clearProgress: true,
      clearError: true,
    );

    try {
      final verifiedAt = await uploader();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'dear_diary.last_drive_backup_iso',
        verifiedAt.toUtc().toIso8601String(),
      );

      // Check if user edited locally WHILE upload was in flight!
      final editsHappenedMidUpload = state.localRevision > capturedRevision;
      state = state.copyWith(
        lastVerifiedBackupAt: verifiedAt,
        lastBackedUpRevision: capturedRevision,
        clearProgress: true,
        clearError: true,
        phase: editsHappenedMidUpload
            ? DriveBackupPhase.pendingChanges
            : DriveBackupPhase.upToDate,
      );
      return true;
    } catch (e) {
      // Preserve lastVerifiedBackupAt untouched on failure!
      state = state.copyWith(
        phase: DriveBackupPhase.error,
        clearProgress: true,
        errorMessage: _friendlyError(e),
      );
      return false;
    } finally {
      _uploadInFlight = false;
    }
  }

  String _friendlyError(Object error) {
    final msg = error.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('socket') || lower.contains('network') || lower.contains('offline')) {
      return 'Offline — your journal is safely saved on this device. Tap Retry when back online.';
    }
    if (lower.contains('401') || lower.contains('reauth') || lower.contains('expired') || lower.contains('revoked')) {
      return 'Google Drive access expired. Reconnect your account and tap Retry.';
    }
    if (lower.contains('space') || lower.contains('quota') || lower.contains('storage')) {
      return 'Insufficient Drive or device storage space. Free space and tap Retry.';
    }
    return msg.replaceFirst('Bad state: ', '');
  }
}

final driveBackupCoordinatorProvider =
    NotifierProvider<DriveBackupCoordinator, DriveBackupState>(
  DriveBackupCoordinator.new,
);
