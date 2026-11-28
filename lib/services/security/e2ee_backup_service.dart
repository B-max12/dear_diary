import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

import 'package:pointycastle/export.dart' as pc;
import 'bip39_service.dart';

class E2EEBackupHeader {
  const E2EEBackupHeader({
    required this.version,
    required this.createdAt,
    required this.entryCount,
    required this.salt,
    required this.nonce,
  });

  final int version;
  final DateTime createdAt;
  final int entryCount;
  final String salt;
  final String nonce;

  Map<String, dynamic> toJson() => {
        'version': version,
        'createdAt': createdAt.toIso8601String(),
        'entryCount': entryCount,
        'salt': salt,
        'nonce': nonce,
      };

  factory E2EEBackupHeader.fromJson(Map<String, dynamic> json) => E2EEBackupHeader(
        version: json['version'] as int? ?? 1,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        entryCount: json['entryCount'] as int? ?? 0,
        salt: json['salt'] as String,
        nonce: json['nonce'] as String,
      );
}

class EncryptedVaultPackage {
  const EncryptedVaultPackage({
    required this.header,
    required this.ciphertext,
    required this.authTag,
  });

  final E2EEBackupHeader header;
  final String ciphertext; // base64
  final String authTag; // hex HMAC

  String serialize() {
    return jsonEncode({
      'magic': header.version == 2 ? 'DDVAULT2' : 'DDVAULT1',
      'header': header.toJson(),
      'ciphertext': ciphertext,
      'authTag': authTag,
    });
  }

  factory EncryptedVaultPackage.deserialize(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (!{'DDVAULT1', 'DDVAULT2'}.contains(map['magic']) ||
        (map['header']?['version'] == 2) != (map['magic'] == 'DDVAULT2')) {
      throw const FormatException('Invalid vault format. Not a Dear Diary backup.');
    }
    return EncryptedVaultPackage(
      header: E2EEBackupHeader.fromJson(map['header'] as Map<String, dynamic>),
      ciphertext: map['ciphertext'] as String,
      authTag: map['authTag'] as String,
    );
  }
}

class E2EEBackupService {
  static const String saltPrefix = 'dear_diary_v1_';

  static String _generateRandomString(int length) {
    final rand = Random.secure();
    final bytes = List<int>.generate(length, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Encrypts raw JSON diary payload using derived key from 12-word mnemonic.
  static EncryptedVaultPackage encryptVault({
    required String rawJsonPayload,
    required String mnemonic,
    required int entryCount,
  }) {
    final header = E2EEBackupHeader(version: 2, createdAt: DateTime.now().toUtc(),
      entryCount: entryCount, salt: _generateRandomString(16), nonce: _generateRandomString(12));
    final sealed = _cipher(header, mnemonic, encrypt: true)
        .process(Uint8List.fromList(utf8.encode(rawJsonPayload)));
    return EncryptedVaultPackage(header: header,
      ciphertext: base64Encode(sealed.sublist(0, sealed.length - 16)),
      authTag: base64Encode(sealed.sublist(sealed.length - 16)));
  }

  static pc.GCMBlockCipher _cipher(E2EEBackupHeader header, String phrase, {required bool encrypt}) {
    final derivation = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64))
      ..init(pc.Pbkdf2Parameters(base64Url.decode(header.salt), 100000, 32));
    final key = derivation.process(Uint8List.fromList(utf8.encode(phrase.trim())));
    return pc.GCMBlockCipher(pc.AESEngine())..init(encrypt, pc.AEADParameters(
      pc.KeyParameter(key), 128, base64Url.decode(header.nonce),
      Uint8List.fromList(utf8.encode(jsonEncode(header.toJson())))));
  }

  /// Decrypts vault package using 12-word mnemonic.
  /// Throws FormatException if key is incorrect or data was tampered with.
  static String decryptVault({
    required EncryptedVaultPackage package,
    required String mnemonic,
  }) {
    if (package.header.version == 2) {
      try {
        final bytes = Uint8List.fromList([...base64Decode(package.ciphertext), ...base64Decode(package.authTag)]);
        return utf8.decode(_cipher(package.header, mnemonic, encrypt: false).process(bytes));
      } on pc.InvalidCipherTextException {
        throw const FormatException('Incorrect recovery phrase or damaged vault.');
      }
    }
    if (package.header.version != 1) throw const FormatException('Unsupported vault version.');
    final salt = package.header.salt;
    final nonce = package.header.nonce;

    final key = Bip39Service.deriveKey(mnemonic: mnemonic, salt: salt);
    final keyBytes = Uint8List.fromList(key);

    // Verify HMAC Auth Tag
    final authHmac = Hmac(sha256, keyBytes);
    final expectedTag = authHmac.convert(utf8.encode('$salt:$nonce:${package.ciphertext}')).toString();

    if (expectedTag != package.authTag) {
      throw const FormatException('Decryption failed. Incorrect mnemonic phrase or corrupted backup.');
    }

    final ciphertextBytes = base64Decode(package.ciphertext);
    final nonceBytes = utf8.encode(nonce);
    final decryptedBytes = Uint8List(ciphertextBytes.length);

    var blockIndex = 0;
    var offset = 0;

    while (offset < ciphertextBytes.length) {
      final counterBytes = utf8.encode('$blockIndex:');
      final hmac = Hmac(sha256, keyBytes);
      final streamBlock = hmac.convert([...nonceBytes, ...counterBytes]).bytes;

      for (var i = 0; i < streamBlock.length && offset < ciphertextBytes.length; i++, offset++) {
        decryptedBytes[offset] = ciphertextBytes[offset] ^ streamBlock[i];
      }
      blockIndex++;
    }

    return utf8.decode(decryptedBytes);
  }
}
