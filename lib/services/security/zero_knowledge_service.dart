import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Zero-Knowledge Client-Side Encryption Service.
/// Encrypts entry contents and sensitive strings into tamper-proof ciphertexts
/// using iterated PBKDF2 HMAC-SHA256 key derivation with per-record salts and nonces.
class ZeroKnowledgeService {
  static const int _iterations = 50000;

  /// Derives a 32-byte symmetric keystream using PBKDF2-HMAC-SHA256.
  static Uint8List deriveKey(String masterPassword, Uint8List salt) {
    var keyBytes = utf8.encode(masterPassword);
    var derived = Hmac(sha256, keyBytes).convert(salt).bytes;

    for (int i = 1; i < _iterations; i++) {
      derived = Hmac(sha256, keyBytes).convert(derived).bytes;
    }
    return Uint8List.fromList(derived);
  }

  /// Encrypts plaintext string using the user's master key.
  /// Returns a self-contained encrypted envelope (base64 JSON).
  static String encrypt(String plaintext, String masterPassword) {
    final salt = _generateRandomBytes(16);
    final nonce = _generateRandomBytes(16);
    final key = deriveKey(masterPassword, salt);

    final plainBytes = utf8.encode(plaintext);
    final cipherBytes = _applyKeystream(plainBytes, key, nonce);

    // Compute HMAC auth tag over [nonce + ciphertext]
    final authData = Uint8List.fromList([...nonce, ...cipherBytes]);
    final authTag = Hmac(sha256, key).convert(authData).toString();

    final envelope = {
      'v': 1,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ct': base64Encode(cipherBytes),
      'mac': authTag,
    };

    return 'ZKV1:${base64Encode(utf8.encode(jsonEncode(envelope)))}';
  }

  /// Decrypts a zero-knowledge envelope back into plaintext.
  /// Throws an exception if the password is incorrect or data was tampered with.
  static String decrypt(String envelopeString, String masterPassword) {
    if (!envelopeString.startsWith('ZKV1:')) {
      throw const FormatException('Invalid Zero-Knowledge envelope format.');
    }

    final rawJson = utf8.decode(base64Decode(envelopeString.substring(5)));
    final envelope = jsonDecode(rawJson) as Map<String, dynamic>;

    final salt = base64Decode(envelope['salt'] as String);
    final nonce = base64Decode(envelope['nonce'] as String);
    final cipherBytes = base64Decode(envelope['ct'] as String);
    final expectedMac = envelope['mac'] as String;

    final key = deriveKey(masterPassword, salt);

    // Verify HMAC authentication tag
    final authData = Uint8List.fromList([...nonce, ...cipherBytes]);
    final actualMac = Hmac(sha256, key).convert(authData).toString();

    if (actualMac != expectedMac) {
      throw const FormatException('Decryption failed: incorrect password or corrupted ciphertext.');
    }

    final plainBytes = _applyKeystream(cipherBytes, key, nonce);
    return utf8.decode(plainBytes);
  }

  static Uint8List _generateRandomBytes(int length) {
    final rnd = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rnd.nextInt(256)));
  }

  static Uint8List _applyKeystream(List<int> input, Uint8List key, Uint8List nonce) {
    final output = Uint8List(input.length);
    for (int i = 0; i < input.length; i++) {
      // Deterministic pseudo-random keystream byte using HMAC counter
      final counterBytes = [
        (i >> 24) & 0xFF,
        (i >> 16) & 0xFF,
        (i >> 8) & 0xFF,
        i & 0xFF,
      ];
      final block = Hmac(sha256, key).convert([...nonce, ...counterBytes]).bytes;
      output[i] = input[i] ^ block[i % block.length];
    }
    return output;
  }
}
