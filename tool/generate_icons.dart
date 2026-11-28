// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

void main() {
  const sourcePath =
      '/home/awab/.gemini/antigravity-ide/brain/047d651f-baba-4e9b-ad10-3a659fbabb3d/.user_uploaded/media_1789156465640.jpg';

  final sourceFile = File(sourcePath);
  if (!sourceFile.existsSync()) {
    stderr.writeln('Source image not found: $sourcePath');
    exit(1);
  }

  final bytes = sourceFile.readAsBytesSync();
  final sourceImage = img.decodeImage(bytes);
  if (sourceImage == null) {
    stderr.writeln('Could not decode source image');
    exit(1);
  }

  print('Loaded source image: ${sourceImage.width}x${sourceImage.height}');

  // 1. Flutter Assets
  final asset512 = img.copyResize(sourceImage, width: 512, height: 512);
  final assetDir = Directory('assets/images');
  if (!assetDir.existsSync()) assetDir.createSync(recursive: true);
  File('assets/images/app_icon.png').writeAsBytesSync(img.encodePng(asset512));
  print('Generated assets/images/app_icon.png (512x512)');

  // 2. Android Mipmaps
  final androidSizes = {
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };

  for (final entry in androidSizes.entries) {
    final dir = Directory('android/app/src/main/res/${entry.key}');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final resized =
        img.copyResize(sourceImage, width: entry.value, height: entry.value);
    File('${dir.path}/ic_launcher.png')
        .writeAsBytesSync(img.encodePng(resized));
    print('Generated ${dir.path}/ic_launcher.png (${entry.value}x${entry.value})');
  }

  // 3. Web Icons & Favicon
  final webDir = Directory('web');
  if (webDir.existsSync()) {
    final fav16 = img.copyResize(sourceImage, width: 32, height: 32);
    File('web/favicon.png').writeAsBytesSync(img.encodePng(fav16));
    print('Generated web/favicon.png (32x32)');

    final iconsDir = Directory('web/icons');
    if (!iconsDir.existsSync()) iconsDir.createSync(recursive: true);

    final icon192 = img.copyResize(sourceImage, width: 192, height: 192);
    final icon512 = img.copyResize(sourceImage, width: 512, height: 512);

    File('web/icons/Icon-192.png').writeAsBytesSync(img.encodePng(icon192));
    File('web/icons/Icon-512.png').writeAsBytesSync(img.encodePng(icon512));
    File('web/icons/Icon-maskable-192.png')
        .writeAsBytesSync(img.encodePng(icon192));
    File('web/icons/Icon-maskable-512.png')
        .writeAsBytesSync(img.encodePng(icon512));
    print('Generated web PWA icons (192, 512)');
  }

  // 4. Linux Desktop Icon
  final linuxResDir = Directory('linux/runner/resources');
  if (!linuxResDir.existsSync()) linuxResDir.createSync(recursive: true);
  final linuxIcon256 = img.copyResize(sourceImage, width: 256, height: 256);
  File('linux/runner/resources/app_icon.png')
      .writeAsBytesSync(img.encodePng(linuxIcon256));
  print('Generated linux/runner/resources/app_icon.png (256x256)');

  // 5. Windows Multi-Resolution ICO
  final winResDir = Directory('windows/runner/resources');
  if (!winResDir.existsSync()) winResDir.createSync(recursive: true);

  final icoResolutions = [16, 24, 32, 48, 64, 128, 256];
  final icoImages = <img.Image>[];
  for (final res in icoResolutions) {
    icoImages.add(img.copyResize(sourceImage, width: res, height: res));
  }

  // Build standard multi-resolution ICO with embedded PNG payloads
  final icoBytes = createIco(icoImages);
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(icoBytes);
  print('Generated windows/runner/resources/app_icon.ico with resolutions: $icoResolutions');

  print('ALL PLATFORM ICONS GENERATED SUCCESSFULLY FROM SOURCE OF TRUTH!');
}

/// Creates a standard Windows .ico file containing multiple resolution PNG images.
Uint8List createIco(List<img.Image> images) {
  final pngList = images.map((im) => Uint8List.fromList(img.encodePng(im))).toList();

  final headerSize = 6;
  final dirEntrySize = 16;
  final totalHeaderSize = headerSize + (dirEntrySize * images.length);

  int currentOffset = totalHeaderSize;
  final byteData = BytesBuilder();

  // ICONDIR header
  final header = ByteData(6);
  header.setUint16(0, 0, Endian.little); // Reserved. Must always be 0.
  header.setUint16(2, 1, Endian.little); // Specifies image type: 1 for icon (.ICO)
  header.setUint16(4, images.length, Endian.little); // Number of images
  byteData.add(header.buffer.asUint8List());

  // ICONDIRENTRY for each image
  for (var i = 0; i < images.length; i++) {
    final image = images[i];
    final png = pngList[i];
    final entry = ByteData(16);

    entry.setUint8(0, image.width >= 256 ? 0 : image.width); // Width
    entry.setUint8(1, image.height >= 256 ? 0 : image.height); // Height
    entry.setUint8(2, 0); // Color count
    entry.setUint8(3, 0); // Reserved
    entry.setUint16(4, 1, Endian.little); // Color planes
    entry.setUint16(6, 32, Endian.little); // Bits per pixel
    entry.setUint32(8, png.length, Endian.little); // Image size in bytes
    entry.setUint32(12, currentOffset, Endian.little); // Offset of image data

    byteData.add(entry.buffer.asUint8List());
    currentOffset += png.length;
  }

  // Append PNG data for each image
  for (final png in pngList) {
    byteData.add(png);
  }

  return byteData.toBytes();
}
