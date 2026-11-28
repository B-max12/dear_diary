import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../providers/time_capsule_providers.dart';
import '../../widgets/wax_seal_badge.dart';

/// Screen allowing the user to write, configure lock date, and wax-seal a Time Capsule letter.
class TimeCapsuleEditorScreen extends ConsumerStatefulWidget {
  const TimeCapsuleEditorScreen({super.key});

  @override
  ConsumerState<TimeCapsuleEditorScreen> createState() =>
      _TimeCapsuleEditorScreenState();
}

class _TimeCapsuleEditorScreenState
    extends ConsumerState<TimeCapsuleEditorScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();

  DateTime _unlockDate = DateTime.now().add(const Duration(days: 180)); // 6 months default
  int _sealColor = 0xFF9C4A3C; // Vintage crimson
  String _sealInitial = '⏳';
  bool _isSealing = false;

  final _presets = [
    ('1 Month', const Duration(days: 30)),
    ('6 Months', const Duration(days: 180)),
    ('1 Year', const Duration(days: 365)),
    ('5 Years', const Duration(days: 365 * 5)),
  ];

  final _colors = [
    (0xFF9C4A3C, 'Crimson Wax'),
    (0xFFD97706, 'Royal Amber'),
    (0xFF1E3A8A, 'Midnight Blue'),
    (0xFF065F46, 'Forest Green'),
  ];

  final _emblems = ['⏳', 'D', '✨', '🕊️', '🌿', '❤️'];

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _unlockDate,
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365 * 25)),
    );
    if (picked != null) {
      setState(() => _unlockDate = picked);
    }
  }

  Future<void> _sealCapsule() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write your letter first.')),
      );
      return;
    }

    setState(() => _isSealing = true);

    await Future.delayed(const Duration(milliseconds: 600));

    await ref.read(timeCapsulesProvider.notifier).createCapsule(
          title: title.isEmpty ? 'Letter to Future Self' : title,
          content: content,
          unlockDate: _unlockDate,
          sealColor: _sealColor,
          sealInitial: _sealInitial,
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '🔒 Time Capsule sealed until ${DateFormatters.entryHeader(_unlockDate)}!',
          ),
          backgroundColor: Color(_sealColor),
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: RouteNames.letters),
        title: const Text(
          'Seal Time Capsule',
          style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Seal Capsule',
            onPressed: _isSealing ? null : _sealCapsule,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Envelope header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  WaxSealBadge(
                    color: Color(_sealColor),
                    initial: _sealInitial,
                    size: 52,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Locks until ${DateFormatters.entryHeader(_unlockDate)}',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'This letter cannot be opened until this date.',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Milestone Duration Picker
            Text(
              'Unlock Milestone',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._presets.map((preset) {
                  final target = DateTime.now().add(preset.$2);
                  final isSelected =
                      _unlockDate.difference(target).inDays.abs() <= 1;

                  return ChoiceChip(
                    label: Text(preset.$1),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() => _unlockDate = target);
                    },
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today, size: 14),
                  label: const Text('Custom Date'),
                  onPressed: _pickCustomDate,
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Wax Seal Customization
            Text(
              'Wax Seal Customization',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ..._colors.map((c) {
                  final isSelected = c.$1 == _sealColor;
                  return GestureDetector(
                    onTap: () => setState(() => _sealColor = c.$1),
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(c.$1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(c.$1).withValues(alpha: 0.4),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: isSelected
                          ? const Icon(Icons.check, size: 16, color: Colors.white)
                          : null,
                    ),
                  );
                }),
                const Spacer(),
                // Emblem chips
                ..._emblems.map((e) {
                  final isSelected = e == _sealInitial;
                  return GestureDetector(
                    onTap: () => setState(() => _sealInitial = e),
                    child: Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 14)),
                    ),
                  );
                }),
              ],
            ),

            const SizedBox(height: 24),

            // Letter Inputs
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'Capsule Title (e.g. A letter to my future self)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Letter Content
            TextField(
              controller: _contentController,
              maxLines: 12,
              decoration: InputDecoration(
                hintText:
                    'Dear Future Me,\n\nHow is your world today? Right now, my greatest dream is... Remember that whatever hardships you survived to read this, you are stronger than you know...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.lock_clock),
                label: Text(
                  _isSealing
                      ? 'Melting Wax & Sealing...'
                      : 'Stamp & Seal Capsule',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(_sealColor),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isSealing ? null : _sealCapsule,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
