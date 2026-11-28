import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/core/utils/letter_cipher.dart';
import 'package:dear_diary/presentation/widgets/lock_embed.dart';

void main() {
  group('InlineLockChip session lock tests', () {
    setUp(() {
      InlineLockChip.clearSession();
    });

    test('unlocking adds to session map and clearSession locks it again', () {
      const plainText = 'My secret diary note';
      final encrypted = LetterCipher.encrypt(plainText, 'user');

      expect(InlineLockChip.sessionDecryptedMap.containsKey(encrypted), isFalse);

      // Simulate unlock
      final decrypted = LetterCipher.decrypt(encrypted, 'user');
      expect(decrypted, equals(plainText));
      InlineLockChip.sessionDecryptedMap[encrypted] = decrypted!;

      expect(InlineLockChip.sessionDecryptedMap.containsKey(encrypted), isTrue);
      expect(InlineLockChip.sessionDecryptedMap[encrypted], equals(plainText));

      // Re-lock / Close entry:
      InlineLockChip.clearSession();

      // Must be locked again!
      expect(InlineLockChip.sessionDecryptedMap.containsKey(encrypted), isFalse);
    });
  });
}
