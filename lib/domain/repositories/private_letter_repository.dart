import '../entities/private_letter.dart';

/// Contract for the private letter vault (spec Task 17).
/// LOCAL-FIRST, ISOLATED from all diary features, ENCRYPTED at rest.
abstract interface class PrivateLetterRepository {
  /// Creates a letter (content encrypted before storage).
  Future<PrivateLetter> create({
    String? title,
    required String content,
  });

  Future<PrivateLetter?> getById(String id);

  /// All non-archived letters, newest first.
  Future<List<PrivateLetter>> getAll();

  Stream<List<PrivateLetter>> watchAll();

  /// Updates title/content (re-encrypts).
  Future<PrivateLetter> update(
    String id, {
    String? title,
    required String content,
  });

  /// Soft-delete (archive/hide — letter disappears, data preserved).
  Future<void> delete(String id);

  /// HARD delete — permanently removes the row. Only call after
  /// explicit double confirmation (spec requirement).
  Future<void> permanentlyDelete(String id);

  Future<void> sync();
}
