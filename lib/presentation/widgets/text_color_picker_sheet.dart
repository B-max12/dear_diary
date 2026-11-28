import 'dart:ui';

import 'package:flutter/material.dart';

class _ColorFamily {
  const _ColorFamily({
    required this.name,
    required this.primary,
    required this.shades,
  });

  final String name;
  final Color primary;
  final List<Color> shades;
}

/// StoryPad-inspired 2-tier text color picker: pick a base color family,
/// then choose from 10 curated shades of that color.
class TextColorPickerSheet extends StatefulWidget {
  const TextColorPickerSheet({
    super.key,
    required this.currentColorHex,
    required this.onColorSelected,
    this.title = 'Text Color',
  });

  final String? currentColorHex;
  final ValueChanged<String?> onColorSelected;
  final String title;

  static Future<void> show({
    required BuildContext context,
    required String? currentColorHex,
    required ValueChanged<String?> onColorSelected,
    String title = 'Text Color',
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (_) => TextColorPickerSheet(
        currentColorHex: currentColorHex,
        onColorSelected: onColorSelected,
        title: title,
      ),
    );
  }

  @override
  State<TextColorPickerSheet> createState() => _TextColorPickerSheetState();
}

class _TextColorPickerSheetState extends State<TextColorPickerSheet> {
  static const List<_ColorFamily> _families = [
    _ColorFamily(
      name: 'Black & Gray',
      primary: Color(0xFF1C1917),
      shades: [
        Color(0xFFFFFFFF),
        Color(0xFFF3F4F6),
        Color(0xFFE5E7EB),
        Color(0xFFD1D5DB),
        Color(0xFF9CA3AF),
        Color(0xFF6B7280),
        Color(0xFF4B5563),
        Color(0xFF374151),
        Color(0xFF1F2937),
        Color(0xFF0A0A0A),
      ],
    ),
    _ColorFamily(
      name: 'Red',
      primary: Color(0xFFDC2626),
      shades: [
        Color(0xFFFEF2F2),
        Color(0xFFFEE2E2),
        Color(0xFFFECACA),
        Color(0xFFFCA5A5),
        Color(0xFFF87171),
        Color(0xFFEF4444),
        Color(0xFFDC2626),
        Color(0xFFB91C1C),
        Color(0xFF991B1B),
        Color(0xFF7F1D1D),
      ],
    ),
    _ColorFamily(
      name: 'Orange',
      primary: Color(0xFFEA580C),
      shades: [
        Color(0xFFFFF7ED),
        Color(0xFFFFEDD5),
        Color(0xFFFED7AA),
        Color(0xFFFDBA74),
        Color(0xFFFB923C),
        Color(0xFFF97316),
        Color(0xFFEA580C),
        Color(0xFFC2410C),
        Color(0xFF9A3412),
        Color(0xFF7C2D12),
      ],
    ),
    _ColorFamily(
      name: 'Amber',
      primary: Color(0xFFD97706),
      shades: [
        Color(0xFFFFFBEB),
        Color(0xFFFEF3C7),
        Color(0xFFFDE68A),
        Color(0xFFFCD34D),
        Color(0xFFFBBF24),
        Color(0xFFF59E0B),
        Color(0xFFD97706),
        Color(0xFFB45309),
        Color(0xFF92400E),
        Color(0xFF78350F),
      ],
    ),
    _ColorFamily(
      name: 'Green',
      primary: Color(0xFF16A34A),
      shades: [
        Color(0xFFF0FDF4),
        Color(0xFFDCFCE7),
        Color(0xFFBBF7D0),
        Color(0xFF86EFAC),
        Color(0xFF4ADE80),
        Color(0xFF22C55E),
        Color(0xFF16A34A),
        Color(0xFF15803D),
        Color(0xFF166534),
        Color(0xFF14532D),
      ],
    ),
    _ColorFamily(
      name: 'Teal',
      primary: Color(0xFF0D9488),
      shades: [
        Color(0xFFF0FDFA),
        Color(0xFFCCFBF1),
        Color(0xFF99F6E4),
        Color(0xFF5EEAD4),
        Color(0xFF2DD4BF),
        Color(0xFF14B8A6),
        Color(0xFF0D9488),
        Color(0xFF0F766E),
        Color(0xFF115E59),
        Color(0xFF134E4A),
      ],
    ),
    _ColorFamily(
      name: 'Blue',
      primary: Color(0xFF2563EB),
      shades: [
        Color(0xFFEFF6FF),
        Color(0xFFDBEAFE),
        Color(0xFFBFDBFE),
        Color(0xFF93C5FD),
        Color(0xFF60A5FA),
        Color(0xFF3B82F6),
        Color(0xFF2563EB),
        Color(0xFF1D4ED8),
        Color(0xFF1E40AF),
        Color(0xFF1E3A8A),
      ],
    ),
    _ColorFamily(
      name: 'Purple',
      primary: Color(0xFF9333EA),
      shades: [
        Color(0xFFFAF5FF),
        Color(0xFFF3E8FF),
        Color(0xFFE9D5FF),
        Color(0xFFD8B4FE),
        Color(0xFFC084FC),
        Color(0xFFA855F7),
        Color(0xFF9333EA),
        Color(0xFF7E22CE),
        Color(0xFF6B21A8),
        Color(0xFF581C87),
      ],
    ),
    _ColorFamily(
      name: 'Pink',
      primary: Color(0xFFDB2777),
      shades: [
        Color(0xFFFDF2F8),
        Color(0xFFFCE7F3),
        Color(0xFFFBCFE8),
        Color(0xFFF9A8D4),
        Color(0xFFF472B6),
        Color(0xFFEC4899),
        Color(0xFFDB2777),
        Color(0xFFBE185D),
        Color(0xFF9D174D),
        Color(0xFF831843),
      ],
    ),
    _ColorFamily(
      name: 'Sepia & Brown',
      primary: Color(0xFF704214),
      shades: [
        Color(0xFFFAF3E8),
        Color(0xFFF3E3C9),
        Color(0xFFE5C9A0),
        Color(0xFFD4AC75),
        Color(0xFFBC8A52),
        Color(0xFFA16B39),
        Color(0xFF855226),
        Color(0xFF704214),
        Color(0xFF54300E),
        Color(0xFF3A1F08),
      ],
    ),
  ];

  int _selectedFamilyIndex = 0;

  @override
  void initState() {
    super.initState();
    final active = widget.currentColorHex?.trim().toUpperCase();
    if (active != null && active.isNotEmpty) {
      for (var i = 0; i < _families.length; i++) {
        if (_families[i].shades.any((c) => _toHex(c) == active)) {
          _selectedFamilyIndex = i;
          break;
        }
      }
    }
  }

  static String _toHex(Color c) {
    final argb = c.toARGB32();
    final rgb = (argb & 0x00FFFFFF).toRadixString(16).padLeft(6, '0');
    return '#${rgb.toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeHex = widget.currentColorHex?.trim().toUpperCase();
    final family = _families[_selectedFamilyIndex];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF221D18).withValues(alpha: 0.90)
                : const Color(0xFFFAF7F0).withValues(alpha: 0.93),
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.85),
              width: 1.2,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.22)
                            : Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          widget.onColorSelected(null);
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.format_color_reset, size: 18),
                        label: const Text('Default'),
                      ),
                    ],
                  ),
            const SizedBox(height: 10),
            Text(
              'Choose Color Family',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _families.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final fam = _families[idx];
                  final selected = idx == _selectedFamilyIndex;
                  return Tooltip(
                    message: fam.name,
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedFamilyIndex = idx),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: fam.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? theme.colorScheme.primary
                                : theme.dividerColor.withValues(alpha: 0.4),
                            width: selected ? 3 : 1.5,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.expand_more_rounded,
                                size: 20,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${family.name} Shades (10 tones)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: family.shades.map((shade) {
                final hex = _toHex(shade);
                final isSelected = activeHex == hex;
                final isLight = shade.computeLuminance() > 0.55;
                return InkWell(
                  onTap: () {
                    widget.onColorSelected(hex);
                    Navigator.of(context).pop();
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: shade,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : theme.dividerColor.withValues(alpha: 0.45),
                        width: isSelected ? 3 : 1.2,
                      ),
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            size: 20,
                            color: isLight ? Colors.black87 : Colors.white,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    ),
  ),
),
);
  }
}
