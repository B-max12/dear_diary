import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../domain/entities/reminder_item.dart';
import '../../../services/reminders/reminder_service.dart';
import '../../../services/study_buddy/study_buddy_controller.dart';
import '../../widgets/bunbun_theme_icon.dart';
import '../study_buddy/study_buddy_view.dart';

class _SmartReminderConfig {
  const _SmartReminderConfig({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.enabled,
    required this.hour,
    required this.minute,
    required this.weekdays,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool enabled;
  final int hour;
  final int minute;
  final Set<int> weekdays;

  _SmartReminderConfig copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    Set<int>? weekdays,
  }) {
    return _SmartReminderConfig(
      id: id,
      title: title,
      subtitle: subtitle,
      icon: icon,
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
        'weekdays': weekdays.toList()..sort(),
      };
}

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key, this.initialShowStudyBuddy = false});

  final bool initialShowStudyBuddy;

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen>
    with SingleTickerProviderStateMixin {
  static const _smartPrefsKey = 'dear_diary_smart_reminders_v1';

  late final TabController _tabController;
  late bool _showStudyBuddy;
  List<ReminderItem> _reminders = [];
  List<_SmartReminderConfig> _smartReminders = _defaultSmartReminders();
  bool _isLoading = true;
  bool _notificationsEnabled = true;

  static List<_SmartReminderConfig> _defaultSmartReminders() => [
        const _SmartReminderConfig(
          id: 'daily_writing',
          title: 'Daily Writing Reminder',
          subtitle: 'Gentle nudge to capture your thoughts before bed',
          icon: Icons.edit_note_rounded,
          enabled: false,
          hour: 20,
          minute: 30,
          weekdays: {1, 2, 3, 4, 5, 6, 7},
        ),
        const _SmartReminderConfig(
          id: 'on_this_day',
          title: 'On This Day Memories',
          subtitle: 'Revisit entries you wrote on this date in past years',
          icon: Icons.auto_awesome_outlined,
          enabled: false,
          hour: 9,
          minute: 0,
          weekdays: {1, 2, 3, 4, 5, 6, 7},
        ),
        const _SmartReminderConfig(
          id: 'gratitude_jar',
          title: 'Gratitude Jar Check-In',
          subtitle: 'Drop one small grateful note into your jar',
          icon: Icons.favorite_border_rounded,
          enabled: false,
          hour: 21,
          minute: 15,
          weekdays: {1, 3, 5, 7},
        ),
      ];

  @override
  void initState() {
    super.initState();
    _showStudyBuddy = widget.initialShowStudyBuddy;
    _tabController = TabController(length: 3, vsync: this);
    ReminderService.instance.init().then((_) {
      ReminderService.instance.requestPermissions().then((_) => _load());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await ReminderService.instance.loadReminders();
    final enabled = await ReminderService.instance.areNotificationsEnabled();
    final smart = await _loadSmartReminders();
    if (mounted) {
      setState(() {
        _reminders = list;
        _smartReminders = smart;
        _isLoading = false;
        _notificationsEnabled = enabled;
      });
    }
  }

  Future<List<_SmartReminderConfig>> _loadSmartReminders() async {
    final defaults = _defaultSmartReminders();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_smartPrefsKey);
      if (raw == null || raw.isEmpty) return defaults;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return defaults.map((item) {
        final cfg = decoded[item.id] as Map<String, dynamic>?;
        if (cfg == null) return item;
        final days = (cfg['weekdays'] as List<dynamic>?)
                ?.map((e) => (e as num).toInt())
                .toSet() ??
            item.weekdays;
        return item.copyWith(
          enabled: cfg['enabled'] as bool? ?? item.enabled,
          hour: cfg['hour'] as int? ?? item.hour,
          minute: cfg['minute'] as int? ?? item.minute,
          weekdays: days.isEmpty ? item.weekdays : days,
        );
      }).toList();
    } catch (_) {
      return defaults;
    }
  }

  Future<void> _saveSmartReminder(_SmartReminderConfig updated) async {
    final nextList = [
      for (final item in _smartReminders)
        item.id == updated.id ? updated : item,
    ];
    setState(() => _smartReminders = nextList);
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        for (final item in nextList) item.id: item.toJson(),
      };
      await prefs.setString(_smartPrefsKey, jsonEncode(payload));
    } catch (_) {}

    if (updated.enabled && updated.weekdays.isNotEmpty) {
      final nextDate = _nextScheduledDate(updated);
      await ReminderService.instance.addReminder(
        title: updated.title,
        notes: updated.subtitle,
        scheduledAt: nextDate,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${updated.title} scheduled for ${_formatDateTime(nextDate)}',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      await _load();
    }
  }

  DateTime _nextScheduledDate(_SmartReminderConfig cfg) {
    final now = DateTime.now();
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        cfg.hour,
        cfg.minute,
      );
      if (cfg.weekdays.contains(candidate.weekday) && candidate.isAfter(now)) {
        return candidate;
      }
    }
    return now.add(const Duration(days: 1));
  }

  Future<void> _markDone(ReminderItem item) async {
    await ReminderService.instance.markDone(item.id);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Marked "${item.title}" as complete!'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _snooze(ReminderItem item) async {
    await ReminderService.instance.snoozeReminder(item.id);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Snoozed for 10 minutes. We will remind you again!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _delete(ReminderItem item) async {
    await ReminderService.instance.deleteReminder(item.id);
    _load();
  }

  void _showAddDialog() {
    final titleController = TextEditingController();
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(hours: 1));
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(selectedDate);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'New Offline Reminder',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'What would you like to remember? *',
                    hintText: 'e.g. Wish sister a Happy Birthday 🎂',
                    prefixIcon: Icon(Icons.alarm),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Additional Notes (Optional)',
                    prefixIcon: Icon(Icons.notes),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Date & Time:'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 3650)),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(selectedTime.format(context)),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setSheetState(() => selectedTime = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () async {
                      final title = titleController.text.trim();
                      if (title.isEmpty) return;

                      final scheduledAt = DateTime(
                        selectedDate.year,
                        selectedDate.month,
                        selectedDate.day,
                        selectedTime.hour,
                        selectedTime.minute,
                      );

                      await ReminderService.instance.addReminder(
                        title: title,
                        notes: notesController.text.trim(),
                        scheduledAt: scheduledAt,
                      );
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                      _load();
                    },
                    child: const Text('Schedule Reminder'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$minute $ampm';

    if (isToday) return 'Today at $timeStr';
    return '${dt.day}/${dt.month}/${dt.year} at $timeStr';
  }

  Widget _buildCard(ReminderItem item) {
    final theme = Theme.of(context);
    final isPast = item.scheduledAt.isBefore(DateTime.now());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.isCompleted
              ? Colors.green.withValues(alpha: 0.3)
              : (isPast
                  ? Colors.red.withValues(alpha: 0.3)
                  : theme.dividerColor.withValues(alpha: 0.4)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: item.isCompleted
                      ? Colors.green.withValues(alpha: 0.15)
                      : (isPast
                          ? Colors.red.withValues(alpha: 0.15)
                          : theme.colorScheme.primary.withValues(alpha: 0.15)),
                  child: Icon(
                    item.isCompleted
                        ? Icons.check
                        : (isPast ? Icons.priority_high : Icons.alarm),
                    size: 18,
                    color: item.isCompleted
                        ? Colors.green
                        : (isPast ? Colors.red : theme.colorScheme.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 14, color: theme.hintColor),
                          const SizedBox(width: 4),
                          Text(
                            _formatDateTime(item.scheduledAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: isPast && !item.isCompleted ? Colors.red : theme.hintColor,
                              fontWeight: isPast && !item.isCompleted ? FontWeight.bold : null,
                            ),
                          ),
                        ],
                      ),
                      if (item.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item.notes,
                          style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color),
                        ),
                      ],
                      if (item.snoozeCount > 0) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Snoozed ${item.snoozeCount} time${item.snoozeCount > 1 ? 's' : ''}',
                            style: const TextStyle(fontSize: 10, color: Colors.amber, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => _delete(item),
                ),
              ],
            ),
            if (!item.isCompleted) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _snooze(item),
                    icon: const Icon(Icons.snooze, size: 16),
                    label: const Text('Remind in 10 Min'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _markDone(item),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Done'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSmartRitualsTab(BuildContext context) {
    final theme = Theme.of(context);
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        Text(
          'Daily & Weekly Rituals',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Choose recurring times and days for your writing habit, On This Day flashbacks, and Gratitude Jar.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        for (final item in _smartReminders) ...[
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: theme.colorScheme.primary.withValues(
                          alpha: 0.14,
                        ),
                        child: Icon(
                          item.icon,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              item.subtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: item.enabled,
                        onChanged: (val) =>
                            _saveSmartReminder(item.copyWith(enabled: val)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.access_time_rounded, size: 16),
                        label: Text(
                          TimeOfDay(
                            hour: item.hour,
                            minute: item.minute,
                          ).format(context),
                        ),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: item.hour,
                              minute: item.minute,
                            ),
                          );
                          if (picked != null) {
                            await _saveSmartReminder(
                              item.copyWith(
                                hour: picked.hour,
                                minute: picked.minute,
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          alignment: WrapAlignment.end,
                          children: [
                            for (var d = 1; d <= 7; d++)
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  final nextDays = Set<int>.from(item.weekdays);
                                  if (nextDays.contains(d)) {
                                    if (nextDays.length > 1) {
                                      nextDays.remove(d);
                                    }
                                  } else {
                                    nextDays.add(d);
                                  }
                                  _saveSmartReminder(
                                    item.copyWith(weekdays: nextDays),
                                  );
                                },
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: item.weekdays.contains(d)
                                        ? theme.colorScheme.primary
                                        : theme
                                            .colorScheme
                                            .surfaceContainerHighest,
                                  ),
                                  child: Text(
                                    dayLabels[d - 1],
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: item.weekdays.contains(d)
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final upcoming = _reminders.where((r) => !r.isCompleted).toList();
    final completed = _reminders.where((r) => r.isCompleted).toList();
    final studySession = ref.watch(studyBuddyProvider);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;

    if (_showStudyBuddy) {
      final topPad = MediaQuery.paddingOf(context).top;
      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const StudyBuddyView(topOverlayInset: 58),
            Positioned(
              top: topPad + 8,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  if (Navigator.of(context).canPop()) ...[
                    Material(
                      color: const Color(0xF0FFF8E5),
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).maybePop(),
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: Color(0xFF463622),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0x99513D24),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0x92FFF7E7),
                          width: 1.15,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ModePillButton(
                              key: const Key('reminders_mode_alarm'),
                              label: 'Alarm',
                              icon: Icons.alarm_rounded,
                              selected: false,
                              accent: const Color(0xFFFFF9E4),
                              unselectedColor: const Color(0xFFFFF9E4),
                              onTap: () =>
                                  setState(() => _showStudyBuddy = false),
                            ),
                          ),
                          Expanded(
                            child: _ModePillButton(
                              key: const Key('reminders_mode_study_buddy'),
                              label: studySession.isActiveSession
                                  ? 'Study Buddy · ${studySession.formattedRemaining}'
                                  : 'Study Buddy',
                              icon: Icons.auto_stories_rounded,
                              leading: BunBunThemeIcon(
                                size: 20,
                                themeId: sanctuaryDef.id,
                              ),
                              selected: true,
                              accent: const Color(0xFFFFF9E4),
                              onTap: () =>
                                  setState(() => _showStudyBuddy = true),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        title: Text(
          _showStudyBuddy ? 'Study Buddy' : 'Alarm & Reminders',
          style: useSanctuary
              ? TextStyle(
                  fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                  fontWeight: FontWeight.w700,
                )
              : null,
        ),
        actions: [
          if (!_showStudyBuddy)
            IconButton(
              icon: const Icon(Icons.notifications_active_outlined),
              tooltip: 'Test Phone Notification',
              onPressed: () async {
                await ReminderService.instance.requestPermissions();
                await ReminderService.instance.addReminder(
                  title: 'Test Notification 🔔',
                  notes: 'Phone reminders and alerts are active!',
                  scheduledAt: DateTime.now(),
                );
                _load();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Test notification sent to your notification bar!'),
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
              },
            ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(_showStudyBuddy ? 54 : 102),
          child: Column(
            children: [
              // Alarm | Study Buddy top switcher matching BunBun reference Screen 1
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: (useSanctuary
                            ? tokens.background
                            : theme.colorScheme.surfaceContainerHighest)
                        .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: useSanctuary
                          ? tokens.border
                          : theme.dividerColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModePillButton(
                          key: const Key('reminders_mode_alarm'),
                          label: 'Alarm',
                          icon: Icons.alarm_rounded,
                          selected: !_showStudyBuddy,
                          accent: accent,
                          onTap: () => setState(() => _showStudyBuddy = false),
                        ),
                      ),
                      Expanded(
                        child: _ModePillButton(
                          key: const Key('reminders_mode_study_buddy'),
                          label: studySession.isActiveSession
                              ? 'Study Buddy · ${studySession.formattedRemaining}'
                              : 'Study Buddy',
                          icon: Icons.auto_stories_rounded,
                          leading: BunBunThemeIcon(
                            size: 20,
                            themeId: sanctuaryDef.id,
                          ),
                          selected: _showStudyBuddy,
                          accent: accent,
                          onTap: () => setState(() => _showStudyBuddy = true),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!_showStudyBuddy)
                TabBar(
                  controller: _tabController,
                  labelColor: accent,
                  indicatorColor: accent,
                  tabs: [
                    const Tab(text: 'Smart Rituals'),
                    Tab(text: 'Upcoming (${upcoming.length})'),
                    Tab(text: 'Completed (${completed.length})'),
                  ],
                ),
            ],
          ),
        ),
      ),
      body: _showStudyBuddy
          ? const StudyBuddyView()
          : (_isLoading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildSmartRitualsTab(context),
                    Column(
                      children: [
                        if (!_notificationsEnabled)
                          Container(
                            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.amber.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.notifications_off_outlined,
                                    color: Colors.amber),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Notifications are blocked on your device. Tap Allow to get alerts.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await ReminderService.instance
                                        .requestPermissions();
                                    _load();
                                  },
                                  child: const Text('Allow'),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: upcoming.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.alarm_off,
                                          size: 64,
                                          color:
                                              Theme.of(context).dividerColor),
                                      const SizedBox(height: 12),
                                      const Text('No upcoming reminders.'),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _showAddDialog,
                                        icon: const Icon(Icons.add),
                                        label: const Text('Add Reminder'),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: upcoming.length,
                                  itemBuilder: (ctx, idx) =>
                                      _buildCard(upcoming[idx]),
                                ),
                        ),
                      ],
                    ),
                    completed.isEmpty
                        ? const Center(
                            child: Text('No completed reminders yet.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: completed.length,
                            itemBuilder: (ctx, idx) =>
                                _buildCard(completed[idx]),
                          ),
                  ],
                )),
      floatingActionButton: _showStudyBuddy
          ? null
          : FloatingActionButton.extended(
              onPressed: _showAddDialog,
              icon: const Icon(Icons.add_alarm),
              label: const Text('Add Reminder'),
            ),
    );
  }
}

class _ModePillButton extends StatelessWidget {
  const _ModePillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.unselectedColor,
    this.leading,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final Color? unselectedColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? (accent.computeLuminance() > 0.55 ? Colors.black87 : Colors.white)
        : (unselectedColor ?? Theme.of(context).colorScheme.onSurfaceVariant);
    return Material(
      color: selected ? accent : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              leading ?? Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
