import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/route_names.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_format.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import '../../domain/entities/voice_entry_extra.dart';

/// A vintage Polaroid-inspired memory showcase card for "On This Day",
/// featuring quick reflection prompts and side-by-side comparison.
class OnThisDayCard extends StatefulWidget {
  const OnThisDayCard({
    super.key,
    required this.memories,
    required this.moodLookup,
  });

  final List<DiaryEntry> memories;
  final Map<String, Mood> moodLookup;

  @override
  State<OnThisDayCard> createState() => _OnThisDayCardState();
}

class _OnThisDayCardState extends State<OnThisDayCard> {
  int _currentIndex = 0;
  bool _showQuickReflection = false;
  final TextEditingController _quickReflectController = TextEditingController();

  @override
  void dispose() {
    _quickReflectController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.memories.isEmpty) {
      return const SizedBox.shrink();
    }

    final entry = widget.memories[_currentIndex];
    final now = DateTime.now();
    final yearsAgo = now.year - entry.entryDate.year;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mood = entry.moodId != null ? widget.moodLookup[entry.moodId] : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF2B2520).withValues(alpha: 0.85)
                  : const Color(0xFFFFFDF9).withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.85),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Polaroid Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF7F1E5),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(
                bottom: BorderSide(
                  color: isDark ? const Color(0xFF3D3228) : const Color(0xFFEADBCE),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Text('🕰️ ', style: TextStyle(fontSize: 16)),
                      Flexible(
                        child: Text(
                          'ON THIS DAY',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                            color: isDark
                                ? const Color(0xFFD6C2A7)
                                : const Color(0xFF8B5E3C),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5A93C).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$yearsAgo ${yearsAgo == 1 ? "year" : "years"} ago',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.memories.length > 1)
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: _currentIndex > 0
                            ? () => setState(() {
                                  _currentIndex--;
                                  _showQuickReflection = false;
                                })
                            : null,
                      ),
                      Text(
                        '${_currentIndex + 1}/${widget.memories.length}',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: _currentIndex < widget.memories.length - 1
                            ? () => setState(() {
                                  _currentIndex++;
                                  _showQuickReflection = false;
                                })
                            : null,
                      ),
                    ],
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date & Mood
                Row(
                  children: [
                    Text(
                      DateFormatters.entryHeader(entry.entryDate),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                    if (mood != null) ...[
                      const SizedBox(width: 8),
                      Text(mood.icon, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 4),
                      Text(
                        mood.name,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),

                // Title
                if (entry.title != null && entry.title!.isNotEmpty)
                  Text(
                    entry.title!,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),

                const SizedBox(height: 6),
                // Excerpt snippet
                Text(
                  entry.content.isEmpty
                      ? 'Empty reflection logged on this day.'
                      : (entry.content.length > 160
                          ? '${entry.content.substring(0, 160)}...'
                          : entry.content),
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark
                        ? AppColors.darkTextPrimary.withValues(alpha: 0.9)
                        : AppColors.textPrimary.withValues(alpha: 0.9),
                  ),
                ),

                const SizedBox(height: 14),

                // Quick Reflection Inline Panel
                if (_showQuickReflection) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF221F1B) : const Color(0xFFF9F5EC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? const Color(0xFF3E362C) : const Color(0xFFE2D6C0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('💭 ', style: TextStyle(fontSize: 14)),
                            Expanded(
                              child: Text(
                                'Looking back, how did that situation turn out?',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.amber[200] : const Color(0xFF8B5E3C),
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => setState(() => _showQuickReflection = false),
                              child: const Icon(Icons.close, size: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _quickReflectController,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Write a quick takeaway or insight...',
                            isDense: true,
                            contentPadding: const EdgeInsets.all(10),
                            fillColor: isDark ? const Color(0xFF2B2620) : Colors.white,
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFD6C8B5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.check, size: 14),
                            label: const Text('Save Reflection', style: TextStyle(fontSize: 11.5)),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              final text = _quickReflectController.text.trim();
                              if (text.isEmpty) return;
                              final fullContent =
                                  'Revisiting my memory from ${DateFormatters.entryHeader(entry.entryDate)} ($yearsAgo years ago):\n\n> "${entry.content}"\n\nLooking back today:\n$text';
                              context.push(
                                RouteNames.diaryNew,
                                extra: VoiceEntryExtra(
                                  title: 'Reflection: ${entry.title ?? DateFormatters.entryHeader(entry.entryDate)}',
                                  content: fullContent,
                                  moodId: mood?.id,
                                  moodNameHint: mood?.name ?? 'Thoughtful',
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.auto_stories_outlined, size: 15),
                        label: const Text('Read', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => context.push(RouteNames.diaryEntryPath(entry.id)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.compare_arrows, size: 15),
                        label: const Text('Compare', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => _openSideBySideModal(context, entry, yearsAgo, mood, isDark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.edit_note, size: 15),
                        label: const Text('Reflect', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _showQuickReflection = !_showQuickReflection;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
          ),
        ),
      ),
    );
  }

  void _openSideBySideModal(
    BuildContext context,
    DiaryEntry entry,
    int yearsAgo,
    Mood? mood,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E1A17) : const Color(0xFFFBF8F2),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (sheetCtx, scrollController) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('🕰️ ', style: TextStyle(fontSize: 20)),
                          Text(
                            'Then vs. Now ($yearsAgo Years Ago)',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Side by Side / Split Cards
                  LayoutBuilder(
                    builder: (layoutCtx, constraints) {
                      final isWide = constraints.maxWidth > 580;
                      final leftCard = Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF28231E) : const Color(0xFFFFFDF9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? const Color(0xFF43372C) : const Color(0xFFE2D6C5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.history, size: 16, color: Color(0xFFD97706)),
                                const SizedBox(width: 6),
                                Text(
                                  'THEN (${DateFormatters.entryHeader(entry.entryDate)})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                                if (mood != null) ...[
                                  const Spacer(),
                                  Text('${mood.icon} ${mood.name}', style: const TextStyle(fontSize: 12)),
                                ],
                              ],
                            ),
                            const Divider(height: 18),
                            if (entry.title != null && entry.title!.isNotEmpty)
                              Text(
                                entry.title!,
                                style: const TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              entry.content,
                              style: const TextStyle(fontFamily: 'serif', fontSize: 14.5, height: 1.55),
                            ),
                          ],
                        ),
                      );

                      final rightCard = Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E2622) : const Color(0xFFF2F8F4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? const Color(0xFF2E4238) : const Color(0xFFC3DEC8),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.today, size: 16, color: Color(0xFF2E7D32)),
                                const SizedBox(width: 6),
                                Text(
                                  'NOW (${DateFormatters.entryHeader(DateTime.now())})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF2E7D32),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            const Text(
                              'How have you grown since then?',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'What seemed immense then may feel distant now. Or perhaps that day was a turning point. Capture today\'s view side-by-side with your past self.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: isDark ? Colors.grey[400] : Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.edit_note),
                                label: const Text('Open in Diary & Reflect'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2E7D32),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  context.push(
                                    RouteNames.diaryNew,
                                    extra: VoiceEntryExtra(
                                      title: 'On This Day Reflection: $yearsAgo Years Ago',
                                      content:
                                          '### Then (${DateFormatters.entryHeader(entry.entryDate)})\n> "${entry.content}"\n\n### Now (${DateFormatters.entryHeader(DateTime.now())})\n',
                                      moodNameHint: 'Thoughtful',
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );

                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: leftCard),
                            const SizedBox(width: 16),
                            Expanded(child: rightCard),
                          ],
                        );
                      } else {
                        return Column(
                          children: [
                            leftCard,
                            const SizedBox(height: 16),
                            rightCard,
                          ],
                        );
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
