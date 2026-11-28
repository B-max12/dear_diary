import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/streak_and_score.dart';
import 'package:dear_diary/services/security/bip39_service.dart';
import 'package:dear_diary/services/security/e2ee_backup_service.dart';
import 'package:dear_diary/services/widgets/home_widget_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 4: BIP-39 Recovery Phrase Service', () {
    test('Generates valid 12-word recovery phrase', () {
      final phrase = Bip39Service.generateMnemonic();
      final words = phrase.split(' ');

      expect(words.length, equals(12));
      expect(Bip39Service.validateMnemonic(phrase), isTrue);

      // Verify each word is from standard wordlist
      for (final word in words) {
        expect(Bip39Service.wordlist.contains(word), isTrue);
      }

      // Invalid phrases
      expect(Bip39Service.validateMnemonic('not twelve words'), isFalse);
      expect(Bip39Service.validateMnemonic('word1 word2 word3 word4 word5 word6 word7 word8 word9 word10 word11 invalidwordxyz'), isFalse);
    });

    test('Derives consistent 256-bit key from phrase and salt', () {
      final phrase = Bip39Service.generateMnemonic();
      final key1 = Bip39Service.deriveKey(mnemonic: phrase, salt: 'test_salt');
      final key2 = Bip39Service.deriveKey(mnemonic: phrase, salt: 'test_salt');

      expect(key1.length, equals(32)); // 256-bit
      expect(key1, equals(key2)); // Deterministic
    });
  });

  group('Phase 4: E2EE Backup & Vault Encryption', () {
    test('Encrypts payload into authenticated DDVAULT2 package and decrypts accurately', () {
      final mnemonic = Bip39Service.generateMnemonic();
      final rawData = jsonEncode({
        'diary': 'My most secret memories',
        'entries': [
          {'id': 'e1', 'content': 'Walked in the rain'},
          {'id': 'e2', 'content': 'Deep thoughts at midnight'},
        ],
      });

      final vault = E2EEBackupService.encryptVault(
        rawJsonPayload: rawData,
        mnemonic: mnemonic,
        entryCount: 2,
      );

      expect(vault.header.version, equals(2));
      expect(vault.header.entryCount, equals(2));
      expect(vault.ciphertext, isNotEmpty);
      expect(vault.authTag, isNotEmpty);

      final serialized = vault.serialize();
      expect(serialized, contains('DDVAULT2'));

      // Test Successful Decryption
      final restoredPackage = EncryptedVaultPackage.deserialize(serialized);
      final decryptedJson = E2EEBackupService.decryptVault(
        package: restoredPackage,
        mnemonic: mnemonic,
      );

      expect(decryptedJson, equals(rawData));
      final decoded = jsonDecode(decryptedJson) as Map<String, dynamic>;
      expect(decoded['diary'], equals('My most secret memories'));
    });

    test('Fails decryption when incorrect mnemonic phrase is used', () {
      final correctMnemonic = Bip39Service.generateMnemonic();
      final wrongMnemonic = Bip39Service.generateMnemonic();

      final rawData = '{"secret": "classified"}';
      final vault = E2EEBackupService.encryptVault(
        rawJsonPayload: rawData,
        mnemonic: correctMnemonic,
        entryCount: 1,
      );

      expect(
        () => E2EEBackupService.decryptVault(
          package: vault,
          mnemonic: wrongMnemonic,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Fails decryption when vault ciphertext has been tampered with', () {
      final mnemonic = Bip39Service.generateMnemonic();
      final rawData = '{"secret": "classified"}';

      final vault = E2EEBackupService.encryptVault(
        rawJsonPayload: rawData,
        mnemonic: mnemonic,
        entryCount: 1,
      );

      // Tamper with 1 character in ciphertext
      final tamperedCiphertext = "${vault.ciphertext.startsWith('A') ? 'B' : 'A'}${vault.ciphertext.substring(1)}";
      final tamperedPackage = EncryptedVaultPackage(
        header: vault.header,
        ciphertext: tamperedCiphertext,
        authTag: vault.authTag,
      );

      expect(
        () => E2EEBackupService.decryptVault(
          package: tamperedPackage,
          mnemonic: mnemonic,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Phase 4: Home Widget Bridge', () {
    test('HomeWidgetBridge stores and retrieves widget snapshot data', () async {
      SharedPreferences.setMockInitialValues({});

      await HomeWidgetBridge.updateWidgetData(
        streakDays: 21,
        flameTier: StreakTier.blaze,
        lifeScore: 92,
        dailyPrompt: 'What made you smile today?',
        lastEntryTitle: 'Sunset at the lake',
      );

      final data = await HomeWidgetBridge.getWidgetData();
      expect(data.streakDays, equals(21));
      expect(data.flameTier, equals('blaze'));
      expect(data.lifeScore, equals(92));
      expect(data.dailyPrompt, equals('What made you smile today?'));
      expect(data.lastEntryTitle, equals('Sunset at the lake'));
    });

  });
}
