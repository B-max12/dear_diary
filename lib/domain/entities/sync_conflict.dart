/// One detected sync conflict (spec §75).
/// The same record changed on two devices — both versions preserved until user resolves.
class SyncConflict {
  const SyncConflict({
    required this.tableName,
    required this.recordId,
    required this.localVersion,
    required this.cloudVersion,
  });

  final String tableName;
  final String recordId;

  /// The LOCAL version (`Map<String, dynamic>` — cloud JSON format).
  final Map<String, dynamic> localVersion;

  /// The CLOUD version (`Map<String, dynamic>`).
  final Map<String, dynamic> cloudVersion;

  /// Convenience: display-friendly title from either version.
  String get displayTitle {
    final local = (localVersion['title'] as String?) ?? '';
    final cloud = (cloudVersion['title'] as String?) ?? '';
    return cloud.isNotEmpty ? cloud : local;
  }

  /// Convenience: entry date (ISO string).
  String get displayDate =>
      (cloudVersion['entry_date'] as String?) ??
      (localVersion['entry_date'] as String?) ??
      '';

  /// Convenience: content preview.
  String get localPreview => _preview(localVersion);
  String get cloudPreview => _preview(cloudVersion);

  static String _preview(Map<String, dynamic> version) {
    final content = (version['content'] as String?) ?? '';
    if (content.isEmpty) return '(empty)';
    return content.length > 80
        ? '${content.substring(0, 80)}…'
        : content;
  }
}
