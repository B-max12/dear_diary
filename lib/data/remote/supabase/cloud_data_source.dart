import 'dart:typed_data';



/// Contract for cloud data access.
///
/// The whole app depends on this interface — never on Supabase directly
/// (spec Task 04: UI must not depend on Supabase).
abstract interface class CloudDataSource {
  /// True when cloud sync is currently possible
  /// (Supabase configured + user signed in).
  bool get canSync;

  /// Emits the current availability immediately, then on every change.
  Stream<bool> get syncAvailabilityStream;

  /// Upserts rows by primary key `id` (idempotent).
  Future<void> upsert(String table, List<Map<String, dynamic>> rows);

  /// Uploads a file to PRIVATE storage (Task 10). Path format:
  /// `{userId}/{mediaId}.jpg` or `{userId}/{mediaId}.m4a`. Idempotent (upsert) — safe to retry.
  Future<void> uploadFile({
    required String path,
    required Uint8List bytes,
    required String contentType,
  });

  /// Best-effort cloud file removal (missing files are ignored).
  Future<void> deleteFile(String path);

  /// Downloads a file from storage. Returns null if not found or offline.
  Future<Uint8List?> downloadFile(String path);

  /// Fetches rows from the given table for [userId] (used for pull-sync).
  Future<List<Map<String, dynamic>>> fetchRows(String table, {String? userId});

  /// Fetches rows from [table] for [userId] where `updated_at > [since]`.
  /// Returns up to [limit] rows ordered by updated_at ascending.
  /// Used by the PULL phase of sync (Task 25).
  Future<List<Map<String, dynamic>>> fetchUpdated(
    String table,
    String userId,
    DateTime since, {
    int limit = 200,
  });
}

/// No-op [CloudDataSource] used when Supabase DB/Storage sync is disabled
/// (Supabase is reserved for Authentication only; backups use Google Drive).
class DisabledCloudDataSource implements CloudDataSource {
  const DisabledCloudDataSource();

  @override
  bool get canSync => false;

  @override
  Stream<bool> get syncAvailabilityStream => Stream.value(false);

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {}

  @override
  Future<void> uploadFile({
    required String path,
    required Uint8List bytes,
    required String contentType,
  }) async {}

  @override
  Future<void> deleteFile(String path) async {}

  @override
  Future<Uint8List?> downloadFile(String path) async => null;

  @override
  Future<List<Map<String, dynamic>>> fetchRows(String table, {String? userId}) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> fetchUpdated(
    String table,
    String userId,
    DateTime since, {
    int limit = 200,
  }) async =>
      const [];
}
