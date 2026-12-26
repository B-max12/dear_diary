/// App-wide constants.
abstract final class AppConstants {
  static const String appName = 'Dear Diary';
  static const String appVersionName = '7.0.0';
  static const int appVersionCode = 16;

  /// Layout breakpoints (logical pixels).
  /// >= [desktopBreakpoint] -> full sidebar layout
  /// >= [tabletBreakpoint]  -> compact navigation rail
  static const double desktopBreakpoint = 1000;
  static const double tabletBreakpoint = 640;

  /// Sync status values - used by the sync engine in Task 04+.
  static const String syncStatusLocal = 'local';
  static const String syncStatusPending = 'pending';
  static const String syncStatusSynced = 'synced';
  static const String syncStatusConflict = 'conflict';
}

