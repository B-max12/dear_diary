import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Deterministic (name-based, RFC 4122 v3-style) UUIDs.
///
/// Used for records that must be identical on EVERY device without
/// communication — e.g. default categories/moods per user. Device A and
/// Device B derive the SAME id for "user-1 : Personal", so cloud upserts
/// converge instead of colliding on the (user_id, name) unique index.
abstract final class DeterministicUuid {
  static String v3(String namespace, String name) {
    final bytes =
        List<int>.of(md5.convert(utf8.encode('$namespace:$name')).bytes);
    bytes[6] = (bytes[6] & 0x3f) | 0x30; // version 3
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}
