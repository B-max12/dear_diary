import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Task 48: Application Icon & Brand Asset Integration', () {
    test('Flutter core asset app_icon.png exists and is valid', () {
      final file = File('assets/images/app_icon.png');
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(10000));
    });

    test('Android mipmap launcher icons exist across all densities', () {
      final densities = [
        'mipmap-mdpi',
        'mipmap-hdpi',
        'mipmap-xhdpi',
        'mipmap-xxhdpi',
        'mipmap-xxxhdpi',
      ];

      for (final density in densities) {
        final icon = File('android/app/src/main/res/$density/ic_launcher.png');
        expect(icon.existsSync(), isTrue, reason: '$density ic_launcher.png missing');
        expect(icon.lengthSync(), greaterThan(1000));
      }
    });

    test('Web favicon and PWA manifest icons exist', () {
      final favicon = File('web/favicon.png');
      expect(favicon.existsSync(), isTrue);
      expect(favicon.lengthSync(), greaterThan(500));

      final icon192 = File('web/icons/Icon-192.png');
      final icon512 = File('web/icons/Icon-512.png');
      expect(icon192.existsSync(), isTrue);
      expect(icon512.existsSync(), isTrue);

      final manifest = File('web/manifest.json');
      expect(manifest.existsSync(), isTrue);
      final content = manifest.readAsStringSync();
      expect(content, contains('Dear Diary'));
      expect(content, contains('#2C1810'));
    });

    test('Windows multi-resolution app_icon.ico exists', () {
      final ico = File('windows/runner/resources/app_icon.ico');
      expect(ico.existsSync(), isTrue);
      // Multi-res ICO containing 7 resolutions is > 50KB
      expect(ico.lengthSync(), greaterThan(50000));
    });

    test('Linux runner app_icon.png exists', () {
      final linuxIcon = File('linux/runner/resources/app_icon.png');
      expect(linuxIcon.existsSync(), isTrue);
      expect(linuxIcon.lengthSync(), greaterThan(10000));
    });
  });
}
