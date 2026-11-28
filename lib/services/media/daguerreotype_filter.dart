import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Daguerreotype & Vintage Cyanotype Photographic Filter Service.
/// Transforms digital camera photos into 19th-century daguerreotype plates,
/// sepia ambrotypes, and cyanotypes using pure Dart image processing.
class DaguerreotypeFilter {
  /// Applies an authentic 1850s Daguerreotype tint:
  /// silver-mercury monochrome with warm sepia undertones, edge vignette,
  /// and fine microscopic plate noise.
  static Future<Uint8List?> applyDaguerreotype(File sourceFile) async {
    try {
      final bytes = await sourceFile.readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) return null;

      // 1. Convert to grayscale base
      final gray = img.grayscale(image);

      // 2. Adjust contrast for vintage silver-plate dynamic range
      final contrasted = img.adjustColor(
        gray,
        contrast: 1.15,
        brightness: 0.98,
        gamma: 1.05,
      );

      // 3. Pixel-level Sepia / Silver Plate Patina + Vignette
      final width = contrasted.width;
      final height = contrasted.height;
      final centerX = width / 2.0;
      final centerY = height / 2.0;
      final maxDist = math.sqrt(centerX * centerX + centerY * centerY);

      final rnd = math.Random(42);

      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final pixel = contrasted.getPixel(x, y);
          final lum = pixel.r; // Since it's grayscale, r=g=b

          // Vignette falloff
          final dx = x - centerX;
          final dy = y - centerY;
          final dist = math.sqrt(dx * dx + dy * dy) / maxDist;
          final vignette = 1.0 - (dist * dist * 0.45);

          // Subtle antique plate grain
          final grain = (rnd.nextDouble() - 0.5) * 8.0;

          // Warm silver-sepia tone curves:
          // R: +18%, G: +6%, B: -14%
          final r = ((lum * 1.18 + grain) * vignette).clamp(0, 255).toInt();
          final g = ((lum * 1.06 + grain) * vignette).clamp(0, 255).toInt();
          final b = ((lum * 0.86 + grain) * vignette).clamp(0, 255).toInt();

          contrasted.setPixelRgb(x, y, r, g, b);
        }
      }

      return Uint8List.fromList(img.encodeJpg(contrasted, quality: 88));
    } catch (_) {
      return null;
    }
  }

  /// Applies Cyanotype (1842 Sir John Herschel Prussian Blue architectural print).
  static Future<Uint8List?> applyCyanotype(File sourceFile) async {
    try {
      final bytes = await sourceFile.readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) return null;

      final gray = img.grayscale(image);
      final width = gray.width;
      final height = gray.height;

      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final pixel = gray.getPixel(x, y);
          final lum = pixel.r / 255.0;

          // Prussian blue palette: deep shadow (0, 35, 75) to highlight (225, 240, 255)
          final r = (lum * 225).clamp(0, 255).toInt();
          final g = (35 + lum * 205).clamp(0, 255).toInt();
          final b = (75 + lum * 180).clamp(0, 255).toInt();

          gray.setPixelRgb(x, y, r, g, b);
        }
      }

      return Uint8List.fromList(img.encodeJpg(gray, quality: 88));
    } catch (_) {
      return null;
    }
  }
}
