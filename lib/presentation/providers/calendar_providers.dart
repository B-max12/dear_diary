import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_iso.dart';
import '../../domain/entities/calendar_day.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/google_calendar_event.dart';
import '../../services/google/google_calendar_service.dart';
import 'diary_providers.dart';
import 'google_providers.dart';
import 'session_provider.dart';

/// Normalized local midnight date helper.
DateTime _localDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// The month currently displayed (normalized to day 1).
/// Kept alive across push/pop so Back from an entry restores exact month & day.
final calendarMonthProvider =
    NotifierProvider<CalendarMonthNotifier, DateTime>(
  CalendarMonthNotifier.new,
);

class CalendarMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void setMonth(DateTime month) => state = DateTime(month.year, month.month);
  void addMonths(int delta) => state = DateTime(state.year, state.month + delta);
}

/// The selected local calendar date (defaults to today so Stories render
/// immediately below the month grid on open, and survives Back navigation).
final calendarSelectedDateProvider =
    NotifierProvider<CalendarSelectedDateNotifier, DateTime?>(
  CalendarSelectedDateNotifier.new,
);

class CalendarSelectedDateNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => _localDay(DateTime.now());

  void select(DateTime? date) =>
      state = date == null ? null : _localDay(date);
}

/// Lightweight day aggregates for the displayed month (spec §103).
final calendarDaysProvider =
    StreamProvider.autoDispose<List<CalendarDay>>((ref) {
  ref.watch(sessionProvider);
  final month = ref.watch(calendarMonthProvider);
  return ref
      .watch(diaryRepositoryProvider)
      .watchCalendarMonth(month.year, month.month);
});

/// Keyed per normalized local date so rapid date changes NEVER surface stale
/// results from a previous day's stream. Always returns entries sorted in
/// chronological time order matching that exact local date.
final entriesForDateProvider = StreamProvider.autoDispose
    .family<List<DiaryEntry>, DateTime>((ref, rawDate) {
  ref.watch(sessionProvider);
  final day = _localDay(rawDate);
  final targetIso = DateIso.format(day);
  return ref.watch(diaryRepositoryProvider).watchByDate(day).map((entries) {
    final filtered = entries
        .where((e) => DateIso.format(e.entryDate) == targetIso)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return filtered;
  });
});

/// Entries of the currently selected date (filtered strictly to the selected
/// date so rapid selection changes never surface stale results).
final selectedDayEntriesProvider =
    StreamProvider.autoDispose<List<DiaryEntry>>((ref) {
  ref.watch(sessionProvider);
  final rawDate = ref.watch(calendarSelectedDateProvider);
  if (rawDate == null) return Stream.value(const <DiaryEntry>[]);
  final day = _localDay(rawDate);
  final targetIso = DateIso.format(day);
  return ref.watch(diaryRepositoryProvider).watchByDate(day).map((entries) {
    final filtered = entries
        .where((e) => DateIso.format(e.entryDate) == targetIso)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return filtered;
  });
});

/// Two-way Google Calendar events for the currently displayed month.
final calendarMonthGoogleEventsProvider =
    FutureProvider.autoDispose<List<GoogleCalendarEvent>>((ref) async {
  final isSignedIn = await ref.watch(isGoogleSignedInProvider.future);
  if (!isSignedIn) return const [];
  final month = ref.watch(calendarMonthProvider);
  final start = DateTime(month.year, month.month, 1);
  final end = DateTime(month.year, month.month + 1, 0, 23, 59, 59);
  return GoogleCalendarService.instance.getEvents(start: start, end: end);
});
