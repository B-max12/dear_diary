import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/calendar_day.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/google_calendar_event.dart';
import '../../services/google/google_calendar_service.dart';
import 'diary_providers.dart';
import 'google_providers.dart';
import 'session_provider.dart';

/// The month currently displayed (normalized to day 1).
final calendarMonthProvider =
    NotifierProvider.autoDispose<CalendarMonthNotifier, DateTime>(
        CalendarMonthNotifier.new);

class CalendarMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void setMonth(DateTime month) => state = month;
  void addMonths(int delta) => state = DateTime(state.year, state.month + delta);
}

/// The selected date (null = nothing selected).
final calendarSelectedDateProvider =
    NotifierProvider.autoDispose<CalendarSelectedDateNotifier, DateTime?>(
        CalendarSelectedDateNotifier.new);

class CalendarSelectedDateNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void select(DateTime? date) => state = date;
}

/// Lightweight day aggregates for the displayed month (spec §103).
final calendarDaysProvider =
    StreamProvider.autoDispose<List<CalendarDay>>((ref) {
  ref.watch(sessionProvider); // re-subscribe on login/logout
  final month = ref.watch(calendarMonthProvider);
  return ref
      .watch(diaryRepositoryProvider)
      .watchCalendarMonth(month.year, month.month);
});

/// Entries of the selected date (live — updates when entries change).
final selectedDayEntriesProvider =
    StreamProvider.autoDispose<List<DiaryEntry>>((ref) {
  ref.watch(sessionProvider);
  final date = ref.watch(calendarSelectedDateProvider);
  if (date == null) return const Stream.empty();
  return ref.watch(diaryRepositoryProvider).watchByDate(date);
});

/// Two-way Google Calendar events for the currently displayed month.
/// Automatically fetches whenever the Calendar opens, month changes, or refreshes.
final calendarMonthGoogleEventsProvider =
    FutureProvider.autoDispose<List<GoogleCalendarEvent>>((ref) async {
  final isSignedIn = await ref.watch(isGoogleSignedInProvider.future);
  if (!isSignedIn) return const [];
  final month = ref.watch(calendarMonthProvider);
  final start = DateTime(month.year, month.month, 1);
  final end = DateTime(month.year, month.month + 1, 0, 23, 59, 59);
  return GoogleCalendarService.instance.getEvents(start: start, end: end);
});
