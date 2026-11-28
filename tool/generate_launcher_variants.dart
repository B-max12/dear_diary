import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  const densities = [
    'mipmap-mdpi',
    'mipmap-hdpi',
    'mipmap-xhdpi',
    'mipmap-xxhdpi',
    'mipmap-xxxhdpi',
  ];
  for (final d in densities) {
    final srcPath = 'android/app/src/main/res/$d/ic_launcher.png';
    final file = File(srcPath);
    if (!file.existsSync()) continue;
    final src = img.decodePng(file.readAsBytesSync());
    if (src == null) continue;

    void writeVariant(String name, List<int> dark, List<int> light) {
      final out = img.Image.from(src);
      for (final p in out) {
        final l = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b) / 255.0;
        p.r = (dark[0] + (light[0] - dark[0]) * l).round();
        p.g = (dark[1] + (light[1] - dark[1]) * l).round();
        p.b = (dark[2] + (light[2] - dark[2]) * l).round();
      }
      File('android/app/src/main/res/$d/$name.png')
          .writeAsBytesSync(img.encodePng(out));
    }

    writeVariant('ic_launcher_botanical', [22, 48, 32], [167, 215, 184]);
    writeVariant('ic_launcher_midnight', [16, 24, 56], [180, 198, 252]);
    writeVariant('ic_launcher_golden', [74, 44, 0], [255, 224, 130]);
  }
  stdout.writeln('Generated Android launcher icon variants successfully.');
}

