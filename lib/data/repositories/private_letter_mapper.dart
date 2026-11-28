import '../local/database/app_database.dart' as local;

/// Drift row ↔ cloud JSON for private letters.
/// NOTE: content is ENCRYPTED in both — this mapper never decrypts.
/// Decryption happens only in the repository (domain boundary).
abstract final class PrivateLetterMapper {
  /// Cloud JSON — content stays encrypted (the server never sees
  /// plaintext letter content, spec §68).
  static Map<String, dynamic> toCloudJson(local.PrivateLetter row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'letter_date': row.letterDate,
        'title': row.title,
        'content': row.content, // encrypted
        'is_encrypted': row.isEncrypted,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };
}
