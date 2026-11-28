import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/vintage_theme.dart';
import '../providers/theme_providers.dart';

/// A tactile bookshelf carousel showcasing 5 collectible vintage journal covers and themes.
class VintageThemeSelector extends ConsumerWidget {
  const VintageThemeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.watch(vintageThemeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('📖 ', style: TextStyle(fontSize: 18)),
                Text(
                  'Vintage Journal Binding',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: currentTheme.primaryAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${currentTheme.iconEmoji} ${currentTheme.displayName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: currentTheme.primaryAccent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Select your binding style, cover texture, and signature ink palette.',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
        const SizedBox(height: 16),

        SizedBox(
          height: 192,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            clipBehavior: Clip.hardEdge,
            itemCount: VintageThemeType.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final themeType = VintageThemeType.values[index];
              final isSelected = currentTheme == themeType;

              return _JournalCoverCard(
                themeType: themeType,
                isSelected: isSelected,
                onTap: () {
                  ref.read(vintageThemeProvider.notifier).setTheme(themeType);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _JournalCoverCard extends StatelessWidget {
  const _JournalCoverCard({
    required this.themeType,
    required this.isSelected,
    required this.onTap,
  });

  final VintageThemeType themeType;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = VintagePalette.palettes[themeType]!;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        width: 115,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            topRight: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              themeType.primaryAccent,
              Color.lerp(themeType.primaryAccent, Colors.black, 0.35)!,
            ],
          ),
          border: Border.all(
            color: isSelected ? themeType.foilColor : Colors.black26,
            width: isSelected ? 2.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? themeType.foilColor.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.25),
              blurRadius: isSelected ? 12 : 6,
              offset: const Offset(3, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Spine crease highlight
            Positioned(
              left: 10,
              top: 0,
              bottom: 0,
              child: Container(
                width: 1.5,
                color: Colors.white.withValues(alpha: 0.2),
              ),
            ),

            // Gold/Silver foil debossed border
            Positioned(
              left: 16,
              right: 8,
              top: 10,
              bottom: 10,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: themeType.foilColor.withValues(alpha: 0.65),
                    width: 1.0,
                  ),
                ),
              ),
            ),

            // Cover Center Details
            Padding(
              padding: const EdgeInsets.only(left: 20, right: 12, top: 20, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    themeType.iconEmoji,
                    style: const TextStyle(fontSize: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    themeType.displayName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                      color: themeType.foilColor,
                    ),
                  ),
                  const Spacer(),

                  // Mini color swatches
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: palette.lightScaffold,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white54, width: 0.5),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: palette.lightAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: themeType.foilColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Active Checkmark Badge
            if (isSelected)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: themeType.foilColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 11,
                    color: Colors.black87,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
