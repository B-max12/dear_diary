import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/time_capsule.dart';
import '../../../domain/entities/voice_entry_extra.dart';
import '../../providers/time_capsule_providers.dart';
import '../../widgets/wax_seal_badge.dart';

/// Screen for inspecting, unlocking, or reading a sealed Time Capsule,
/// with the ability to "Reply to Your Past Self" in a threaded dialogue.
class TimeCapsuleRevealScreen extends ConsumerStatefulWidget {
  const TimeCapsuleRevealScreen({
    super.key,
    required this.capsule,
  });

  final TimeCapsule capsule;

  @override
  ConsumerState<TimeCapsuleRevealScreen> createState() =>
      _TimeCapsuleRevealScreenState();
}

class _TimeCapsuleRevealScreenState
    extends ConsumerState<TimeCapsuleRevealScreen> {
  late TimeCapsule _capsule;

  @override
  void initState() {
    super.initState();
    _capsule = widget.capsule;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUnlocked = _capsule.isUnlockable;
    final remaining = _capsule.timeRemaining;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: RouteNames.letters),
        title: Text(
          _capsule.title,
          style: const TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete Capsule',
            onPressed: () async {
              final nav = Navigator.of(context);
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete Time Capsule?'),
                  content: const Text(
                    'Are you sure you want to delete this sealed letter? This cannot be undone.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await ref
                    .read(timeCapsulesProvider.notifier)
                    .deleteCapsule(_capsule.id);
                if (mounted) {
                  nav.pop();
                }
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: isUnlocked
            ? _buildUnlockedView(context, isDark)
            : _buildLockedView(context, remaining, isDark),
      ),
    );
  }

  Widget _buildLockedView(
    BuildContext context,
    Duration remaining,
    bool isDark,
  ) {
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            WaxSealBadge(
              color: Color(_capsule.sealColor),
              initial: _capsule.sealInitial,
              size: 80,
            ),
            const SizedBox(height: 24),
            Text(
              '🔒 Sealed with Wax',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Unlocks on ${DateFormatters.longDate(_capsule.unlockDate)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),

            // Countdown box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: Color(_capsule.sealColor).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Color(_capsule.sealColor).withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                '$days days, $hours hours remaining',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(_capsule.sealColor),
                ),
              ),
            ),

            const SizedBox(height: 24),
            Text(
              'Patience is the soul of this capsule.\nYour past self sealed these thoughts to be revealed only when the time is right.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                fontStyle: FontStyle.italic,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnlockedView(BuildContext context, bool isDark) {
    final hasReply = _capsule.replyContent != null && _capsule.replyContent!.trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
      children: [
        Center(
          child: WaxSealBadge(
            color: Color(_capsule.sealColor),
            initial: _capsule.sealInitial,
            isBroken: true,
            size: 64,
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            '✨ A Gift From Your Past Self',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(_capsule.sealColor),
            ),
          ),
        ),
        Center(
          child: Text(
            'Sealed on ${DateFormatters.longDate(_capsule.createdAt)} • Unlocked for today',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 20),

        // Past Self Letter Card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B2520) : const Color(0xFFFFFDF9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                blurRadius: 12,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.history_edu, size: 20, color: Color(_capsule.sealColor)),
                  const SizedBox(width: 8),
                  Text(
                    'LETTER FROM PAST SELF',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: Color(_capsule.sealColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _capsule.title,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const Divider(height: 22),
              Text(
                _capsule.content,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 16,
                  height: 1.6,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Present Self Reply (Threaded Dialogue)
        if (hasReply) ...[
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2824) : const Color(0xFFF3F9F5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF2E463A) : const Color(0xFFC4E0D1),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.mark_email_read, size: 20, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'YOUR PRESENT SELF\'S REPLY',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                    if (_capsule.replyDate != null)
                      Text(
                        DateFormatters.shortDate(_capsule.replyDate!),
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 18),
                      tooltip: 'Edit Reply',
                      onPressed: () => _openReplySheet(context, isDark),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Text(
                  _capsule.replyContent!,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 15.5,
                    height: 1.6,
                    fontStyle: FontStyle.italic,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ] else ...[
          // Prompt to Reply
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF22201D) : const Color(0xFFF9F6F0),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF3B362E) : const Color(0xFFE5DDD0),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Color(_capsule.sealColor).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.reply_all, color: Color(_capsule.sealColor)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Reply to Your Past Self',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Share with your younger self how life turned out.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => _openReplySheet(context, isDark),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(_capsule.sealColor),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Reply'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Action Buttons Row
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.edit_note),
                label: const Text('Reflect in Diary'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  final snippet = _capsule.content.length > 150
                      ? '${_capsule.content.substring(0, 150)}...'
                      : _capsule.content;
                  context.push(
                    RouteNames.diaryNew,
                    extra: VoiceEntryExtra(
                      title: 'Reflection: ${_capsule.title}',
                      content:
                          'Looking back on my time capsule letter from ${DateFormatters.longDate(_capsule.createdAt)}:\n\n> "$snippet"\n\nHere is how I feel today:',
                      moodNameHint: 'Thoughtful',
                    ),
                  );
                },
              ),
            ),
            if (hasReply) ...[
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit),
                label: const Text('Edit Reply'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _openReplySheet(context, isDark),
              ),
            ],
          ],
        ),
      ],
    );
  }

  void _openReplySheet(BuildContext context, bool isDark) {
    final replyController =
        TextEditingController(text: _capsule.replyContent ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF221F1B) : const Color(0xFFFCFAF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.reply_all, color: Color(_capsule.sealColor)),
                      const SizedBox(width: 8),
                      Text(
                        'Reply to Your Past Self',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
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
              const SizedBox(height: 6),
              Text(
                'Speaking across time from ${DateTime.now().year} back to ${_capsule.createdAt.year}. Tell yourself what you learned and what matters now.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: replyController,
                maxLines: 7,
                style: const TextStyle(fontFamily: 'serif', fontSize: 15.5, height: 1.5),
                decoration: InputDecoration(
                  hintText: 'Dear younger self,\n\nYou were worried about so many things that turned out okay...',
                  filled: true,
                  fillColor: isDark ? const Color(0xFF2B2620) : const Color(0xFFF3ECE0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFD8CCBA),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Seal & Save Reply'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(_capsule.sealColor),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    final text = replyController.text.trim();
                    if (text.isEmpty) return;
                    Navigator.pop(ctx);
                    final messenger = ScaffoldMessenger.of(context);
                    final updated = await ref
                        .read(timeCapsulesProvider.notifier)
                        .replyToCapsule(_capsule.id, text);
                    if (updated != null && mounted) {
                      setState(() {
                        _capsule = updated;
                      });
                      messenger.showSnackBar(
                        const SnackBar(content: Text('💌 Reply sealed and saved across time!')),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
