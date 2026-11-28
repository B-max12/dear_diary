import 'package:flutter/material.dart';

/// Representation of a curated text color for the rich text editor.
class RichTextColor {
  const RichTextColor({
    required this.name,
    required this.color,
    required this.hex,
  });

  final String name;
  final Color color;
  final String hex;
}

/// 20 curated colors readable in both light and dark themes (Task 30).
abstract final class RichTextColorPalette {
  static const List<RichTextColor> colors = [
    RichTextColor(name: 'Black', color: Color(0xFF1C1917), hex: '#1C1917'),
    RichTextColor(name: 'Dark Gray', color: Color(0xFF374151), hex: '#374151'),
    RichTextColor(name: 'Gray', color: Color(0xFF6B7280), hex: '#6B7280'),
    RichTextColor(name: 'White', color: Color(0xFFF9FAFB), hex: '#F9FAFB'),
    RichTextColor(name: 'Red', color: Color(0xFFDC2626), hex: '#DC2626'),
    RichTextColor(name: 'Dark Red', color: Color(0xFF991B1B), hex: '#991B1B'),
    RichTextColor(name: 'Orange', color: Color(0xFFEA580C), hex: '#EA580C'),
    RichTextColor(name: 'Amber', color: Color(0xFFD97706), hex: '#D97706'),
    RichTextColor(name: 'Yellow', color: Color(0xFFCA8A04), hex: '#CA8A04'),
    RichTextColor(name: 'Green', color: Color(0xFF16A34A), hex: '#16A34A'),
    RichTextColor(name: 'Dark Green', color: Color(0xFF15803D), hex: '#15803D'),
    RichTextColor(name: 'Teal', color: Color(0xFF0D9488), hex: '#0D9488'),
    RichTextColor(name: 'Cyan', color: Color(0xFF0891B2), hex: '#0891B2'),
    RichTextColor(name: 'Blue', color: Color(0xFF2563EB), hex: '#2563EB'),
    RichTextColor(name: 'Dark Blue', color: Color(0xFF1D4ED8), hex: '#1D4ED8'),
    RichTextColor(name: 'Purple', color: Color(0xFF9333EA), hex: '#9333EA'),
    RichTextColor(name: 'Deep Purple', color: Color(0xFF7E22CE), hex: '#7E22CE'),
    RichTextColor(name: 'Pink', color: Color(0xFFDB2777), hex: '#DB2777'),
    RichTextColor(name: 'Brown', color: Color(0xFF78350F), hex: '#78350F'),
    RichTextColor(name: 'Vintage Sepia', color: Color(0xFF704214), hex: '#704214'),
  ];

  /// Finds a palette color by its hex value (case-insensitive).
  static RichTextColor? findByHex(String? hex) {
    if (hex == null) return null;
    final normalized = hex.trim().toUpperCase();
    for (final c in colors) {
      if (c.hex.toUpperCase() == normalized) return c;
    }
    return null;
  }
}
