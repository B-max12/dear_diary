import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Deterministic decorative images for widget tests that assert layout,
/// navigation or draft persistence rather than animation playback.
/// All other assets (including manifests and actual content) remain unchanged.
class StaticDecorativeGifBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    final isDecorativeGif = key.toLowerCase().endsWith('.gif') &&
        (key.startsWith('icons/') || key.startsWith('assets/themed_icons/'));
    // This existing PNG is a valid single-frame image. Substituting it only
    // within these fixtures prevents the GIF decoder scheduling extra frames.
    return rootBundle.load(isDecorativeGif
        ? 'assets/bunbun/icons/bunbun_classic.png'
        : key);
  }
}
