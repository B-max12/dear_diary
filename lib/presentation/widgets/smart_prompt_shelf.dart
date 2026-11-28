import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../services/ai/prompts/writing_coach_service.dart';
import 'freewrite_timer_dialog.dart';

/// A horizontal carousel of context-aware writing prompts displayed above the editor.
class SmartPromptShelf extends StatelessWidget {
  const SmartPromptShelf({
    super.key,
    required this.prompts,
    required this.onSelectPrompt,
    this.onSprintCompleted,
  });

  final List<SmartPrompt> prompts;
  final ValueChanged<String> onSelectPrompt;
  final ValueChanged<String>? onSprintCompleted;

  @override
  Widget build(BuildContext context) {
    if (prompts.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Text('💡 ', style: TextStyle(fontSize: 14)),
                      Flexible(
                        child: Text(
                          'Smart Prompts & Writing Coach',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _openFreewriteSprint(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5A93C).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Text('⏱️ ', style: TextStyle(fontSize: 11)),
                        Text(
                          '5-Min Sprint',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // Horizontal Prompts List
          SizedBox(
            height: 42,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: prompts.length,
              itemBuilder: (context, index) {
                final p = prompts[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    avatar: Text(p.icon, style: const TextStyle(fontSize: 13)),
                    label: Text(
                      p.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFF3ECE0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                      ),
                    ),
                    onPressed: () => onSelectPrompt(p.text),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openFreewriteSprint(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => FreewriteTimerDialog(
        onFinished: (text) {
          if (onSprintCompleted != null && text.trim().isNotEmpty) {
            onSprintCompleted!(text.trim());
          }
        },
      ),
    );
  }
}
