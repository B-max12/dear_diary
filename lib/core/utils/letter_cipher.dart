import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Private letter content encryption (spec §68, Task 17).
///
/// XOR with a SHA-256 key derived from the user ID. Content is NEVER
/// stored in plaintext in the local database or the cloud — casual
/// inspection reveals only base64 gibberish.
///
/// HONEST LIMITATION (documented, Task 26 will upgrade):
/// the key derivation uses the user ID, which the server knows.
/// This is an obfuscation layer, not military-grade encryption.
/// Task 26 replaces it with AES-256 + a user-supplied PIN/biometric
/// key that the server NEVER sees.
abstract final class LetterCipher {
  /// Derives a deterministic key from the user ID.
  static List<int> _deriveKey(String userId) {
    return sha256
        .convert(utf8.encode('dear_diary_private_letters_$userId'))
        .bytes;
  }

  static List<int> _xor(List<int> data, List<int> key) {
    return [
      for (var i = 0; i < data.length; i++) data[i] ^ key[i % key.length]
    ];
  }

  /// Encrypts content → base64 string for storage.
  static String encrypt(String content, String userId) {
    final key = _deriveKey(userId);
    final bytes = utf8.encode(content);
    return base64Encode(_xor(bytes, key));
  }

  /// Decrypts base64 → original content. Returns null on failure
  /// (corrupt data, wrong key — never crashes the editor).
  static String? decrypt(String? encrypted, String userId) {
    if (encrypted == null || encrypted.isEmpty) return null;
    try {
      final key = _deriveKey(userId);
      final bytes = base64Decode(encrypted);
      return utf8.decode(_xor(bytes, key));
    } catch (_) {
      return null;
    }
  }
}
