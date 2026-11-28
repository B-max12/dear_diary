import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/google_calendar_event.dart';
import '../../services/google/google_auth_service.dart';
import '../../services/google/google_calendar_service.dart';
import '../../services/google/google_gmail_service.dart';
import '../../services/google/google_people_service.dart';

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return GoogleAuthService.instance;
});

final googleCalendarServiceProvider = Provider<GoogleCalendarService>((ref) {
  return GoogleCalendarService.instance;
});

final gmailServiceProvider = Provider<GmailService>((ref) {
  return GmailService.instance;
});

final googlePeopleServiceProvider = Provider<GooglePeopleService>((ref) {
  return GooglePeopleService.instance;
});

final isGoogleSignedInProvider = StreamProvider<bool>((ref) async* {
  final authService = ref.watch(googleAuthServiceProvider);
  yield authService.isSignedIn;
  await for (final account in authService.userStream) {
    yield account != null;
  }
});

final googleCalendarEventsProvider = FutureProvider.family<List<GoogleCalendarEvent>, DateTimeRange>((ref, range) async {
  final calendarService = ref.watch(googleCalendarServiceProvider);
  return calendarService.getEvents(start: range.start, end: range.end);
});

final googleContactsProvider = FutureProvider<List<GoogleContact>>((ref) async {
  final peopleService = ref.watch(googlePeopleServiceProvider);
  return peopleService.getContacts();
});

