import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/google_calendar_event.dart';
import 'package:dear_diary/services/google/google_auth_service.dart';

void main() {
  group('Google Configuration', () {
    test('GoogleAuthService has required OAuth scopes', () {
      expect(
        GoogleAuthService.driveScopes,
        contains('https://www.googleapis.com/auth/drive.appdata'),
      );
      expect(
        GoogleAuthService.calendarScopes,
        contains('https://www.googleapis.com/auth/calendar.events'),
      );
      expect(
        GoogleAuthService.calendarScopes,
        contains('https://www.googleapis.com/auth/calendar'),
      );
      expect(
        GoogleAuthService.gmailScopes,
        contains('https://www.googleapis.com/auth/gmail.send'),
      );
      expect(
        GoogleAuthService.gmailScopes,
        contains('https://www.googleapis.com/auth/gmail.readonly'),
      );
      expect(
        GoogleAuthService.peopleScopes,
        contains('https://www.googleapis.com/auth/contacts.readonly'),
      );
    });
  });

  group('GoogleCalendarEvent', () {
    test('serializes and deserializes event correctly', () {
      final now = DateTime(2026, 10, 20, 10, 0);
      final event = GoogleCalendarEvent(
        id: 'event-123',
        title: 'Diary Reflection Reminder',
        description: 'Time to journal today\'s thoughts',
        location: 'Lahore, Pakistan',
        startTime: now,
        endTime: now.add(const Duration(hours: 1)),
      );

      final map = event.toMap();
      final restored = GoogleCalendarEvent.fromMap(map);

      expect(restored.id, 'event-123');
      expect(restored.title, 'Diary Reflection Reminder');
      expect(restored.description, 'Time to journal today\'s thoughts');
      expect(restored.location, 'Lahore, Pakistan');
      expect(restored.startTime, now);
      expect(restored.isAllDay, false);
    });
  });
}
