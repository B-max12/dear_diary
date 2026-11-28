import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/google_calendar_event.dart';
import '../../providers/google_providers.dart';
import '../../widgets/google_sign_in_button.dart';
import '../../../services/google/google_auth_service.dart';


class GoogleCalendarSyncScreen extends ConsumerStatefulWidget {
  const GoogleCalendarSyncScreen({super.key});

  @override
  ConsumerState<GoogleCalendarSyncScreen> createState() =>
      _GoogleCalendarSyncScreenState();
}

class _GoogleCalendarSyncScreenState
    extends ConsumerState<GoogleCalendarSyncScreen> {
  bool _isLoading = false;
  String? _statusMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSignedInAsync = ref.watch(isGoogleSignedInProvider);
    final isSignedIn = isSignedInAsync.value ?? false;

    final now = DateTime.now();
    final monthRange = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
    );
    final eventsAsync = isSignedIn
        ? ref.watch(googleCalendarEventsProvider(monthRange))
        : null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Google Calendar Sync'),
        actions: [
          if (isSignedIn)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh events',
              onPressed: () {
                ref.invalidate(googleCalendarEventsProvider(monthRange));
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E2230), const Color(0xFF151922)]
                    : [const Color(0xFFE8F0FE), const Color(0xFFD2E3FC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF4285F4).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4285F4).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFF4285F4),
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Google Calendar Integration',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isSignedIn
                            ? 'Connected to Google Account'
                            : 'Sign in to sync diary events & reminders',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (!isSignedIn) ...[
            Center(
              child: GoogleSignInButton(
                label: 'Connect Google Calendar',
                isLoading: _isLoading,
                onPressed: () async {
                  setState(() => _isLoading = true);
                  try {
                    await ref.read(googleAuthServiceProvider).signIn(
                          scopes: GoogleAuthService.calendarScopes,
                        );
                    if (mounted) {
                      setState(() {
                        _isLoading = false;
                        _statusMessage = 'Connected successfully!';
                      });
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _isLoading = false;
                        _statusMessage = 'Sign-in failed: $e';
                      });
                    }
                  }
                },
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _statusMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _statusMessage!.contains('failed')
                      ? Colors.red
                      : Colors.green,
                ),
              ),
            ],
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Upcoming Events This Month',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Test Event'),
                  onPressed: _createSampleReminder,
                ),
              ],
            ),
            const SizedBox(height: 12),
            eventsAsync?.when(
                  data: (events) {
                    if (events.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(28),
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            Icon(Icons.event_available,
                                size: 48,
                                color: theme.colorScheme.outline.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text(
                              'No calendar events scheduled for this month.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      children: events.map((event) => _EventTile(event: event)).toList(),
                    );
                  },
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Error loading events: $err',
                        style: const TextStyle(color: Colors.red)),
                  ),
                ) ??
                const SizedBox.shrink(),
          ],
        ],
      ),
    );
  }

  Future<void> _createSampleReminder() async {
    final calendarService = ref.read(googleCalendarServiceProvider);
    final now = DateTime.now();
    final event = await calendarService.createDiaryEvent(
      title: '📔 Dear Diary Reflection Reminder',
      description: 'Time to record your thoughts, reflections and gratitude.',
      startTime: now.add(const Duration(hours: 1)),
      endTime: now.add(const Duration(hours: 2)),
    );

    if (!mounted) return;
    if (event != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diary reminder added to Google Calendar!')),
      );
      final monthRange = DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      );
      ref.invalidate(googleCalendarEventsProvider(monthRange));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create Google Calendar event.')),
      );
    }
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});
  final GoogleCalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F28) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2DDD5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF4285F4).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Text(
                  '${event.startTime.day}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF4285F4),
                  ),
                ),
                Text(
                  DiaryDateFormat.monthOnly(event.startTime).toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4285F4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  event.isAllDay
                      ? 'All day'
                      : '${DiaryDateFormat.time(event.startTime)} - ${DiaryDateFormat.time(event.endTime)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (event.location != null && event.location!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          event.location!,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
