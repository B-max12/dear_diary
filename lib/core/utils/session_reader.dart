/// Reads the current user's id AT CALL TIME (not at wiring time).
///
/// Repository instances must stay stable across login/logout, so they
/// receive this reader instead of a captured user id.
class SessionReader {
  SessionReader(String? Function() readUserId) : _readUserId = readUserId;

  final String? Function() _readUserId;

  /// Current signed-in user id, or null when signed out.
  String? get currentUserId => _readUserId();
}
