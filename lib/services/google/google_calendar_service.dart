import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:googleapis/calendar/v3.dart' as cal;
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/google_calendar_event.dart';
import 'google_auth_service.dart';

class GoogleCalendarService {
  GoogleCalendarService._();
  static final GoogleCalendarService instance = GoogleCalendarService._();

  static const String _eventMapKey = 'dear_diary.gcal.event_id_map';

  Future<Map<String, String>> _loadEventIdMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_eventMapKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveEventIdMap(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_eventMapKey, jsonEncode(map));
    } catch (_) {}
  }

  /// Looks up the stored `google_event_id` for a local diary/reminder record.
  Future<String?> getGoogleEventId(String localRecordId) async {
    final map = await _loadEventIdMap();
    return map[localRecordId];
  }

  /// Associates a local diary/reminder record with its `google_event_id`.
  Future<void> linkGoogleEventId(String localRecordId, String googleEventId) async {
    if (localRecordId.isEmpty || googleEventId.isEmpty) return;
    final map = await _loadEventIdMap();
    map[localRecordId] = googleEventId;
    await _saveEventIdMap(map);
  }

  Future<cal.CalendarApi?> _getApi() async {
    final client = await GoogleAuthService.instance.getAuthClient(
      scopes: GoogleAuthService.calendarScopes,
    );
    if (client == null) return null;
    return cal.CalendarApi(client);
  }

  /// Lists events between [start] and [end] from the user's primary calendar.
  Future<List<GoogleCalendarEvent>> getEvents({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      final api = await _getApi();
      if (api == null) return [];

      final eventsResult = await api.events.list(
        'primary',
        timeMin: start.toUtc(),
        timeMax: end.toUtc(),
        singleEvents: true,
        orderBy: 'startTime',
      );

      final items = eventsResult.items ?? [];
      final seenIds = <String>{};
      final deduplicated = <GoogleCalendarEvent>[];
      for (final item in items) {
        final id = item.id ?? '';
        if (id.isNotEmpty && !seenIds.add(id)) continue;
        final startDt = item.start?.dateTime ?? item.start?.date;
        final endDt = item.end?.dateTime ?? item.end?.date;
        final isAllDay = item.start?.dateTime == null && item.start?.date != null;

        deduplicated.add(GoogleCalendarEvent(
          id: id,
          title: item.summary ?? 'Untitled',
          description: item.description,
          location: item.location,
          startTime: startDt ?? DateTime.now(),
          endTime: endDt ?? DateTime.now().add(const Duration(hours: 1)),
          isAllDay: isAllDay,
          htmlLink: item.htmlLink,
        ));
      }
      return deduplicated;
    } catch (e) {
      debugPrint('[GoogleCalendarService] getEvents error: $e');
      return [];
    }
  }

  /// Creates a calendar event from a diary reflection or reminder.
  Future<GoogleCalendarEvent?> createDiaryEvent({
    required String title,
    String? description,
    String? location,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      final api = await _getApi();
      if (api == null) return null;

      final newEvent = cal.Event(
        summary: title,
        description: description,
        location: location,
        start: cal.EventDateTime(dateTime: startTime.toUtc()),
        end: cal.EventDateTime(dateTime: endTime.toUtc()),
      );

      final created = await api.events.insert(newEvent, 'primary');
      final s = created.start?.dateTime ?? created.start?.date ?? startTime;
      final e = created.end?.dateTime ?? created.end?.date ?? endTime;

      return GoogleCalendarEvent(
        id: created.id ?? '',
        title: created.summary ?? title,
        description: created.description,
        location: created.location,
        startTime: s,
        endTime: e,
        htmlLink: created.htmlLink,
      );
    } catch (e) {
      debugPrint('[GoogleCalendarService] createDiaryEvent error: $e');
      return null;
    }
  }

  /// Updates an existing event on the user's primary Google Calendar.
  Future<GoogleCalendarEvent?> updateEvent({
    required String eventId,
    required String title,
    String? description,
    String? location,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      final api = await _getApi();
      if (api == null) return null;

      final patchEvent = cal.Event(
        summary: title,
        description: description,
        location: location,
        start: cal.EventDateTime(dateTime: startTime.toUtc()),
        end: cal.EventDateTime(dateTime: endTime.toUtc()),
      );

      final updated = await api.events.patch(patchEvent, 'primary', eventId);
      final s = updated.start?.dateTime ?? updated.start?.date ?? startTime;
      final e = updated.end?.dateTime ?? updated.end?.date ?? endTime;

      return GoogleCalendarEvent(
        id: updated.id ?? eventId,
        title: updated.summary ?? title,
        description: updated.description,
        location: updated.location,
        startTime: s,
        endTime: e,
        htmlLink: updated.htmlLink,
      );
    } catch (e) {
      debugPrint('[GoogleCalendarService] updateEvent error: $e');
      return null;
    }
  }

  /// Creates or updates a Google Calendar event linked to [localRecordId],
  /// preventing duplicates by matching the stored `google_event_id`.
  Future<GoogleCalendarEvent?> syncDiaryReminder({
    required String localRecordId,
    required String title,
    String? description,
    String? location,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    final existingGoogleId = await getGoogleEventId(localRecordId);
    if (existingGoogleId != null && existingGoogleId.isNotEmpty) {
      final updated = await updateEvent(
        eventId: existingGoogleId,
        title: title,
        description: description,
        location: location,
        startTime: startTime,
        endTime: endTime,
      );
      if (updated != null) return updated;
    }

    final created = await createDiaryEvent(
      title: title,
      description: description,
      location: location,
      startTime: startTime,
      endTime: endTime,
    );
    if (created != null && created.id.isNotEmpty) {
      await linkGoogleEventId(localRecordId, created.id);
    }
    return created;
  }

  /// Deletes a calendar event by ID and cleans up any local record mapping.
  Future<bool> deleteEvent(String eventId) async {
    try {
      final api = await _getApi();
      if (api == null) return false;
      await api.events.delete('primary', eventId);
      final map = await _loadEventIdMap();
      map.removeWhere((_, v) => v == eventId);
      await _saveEventIdMap(map);
      return true;
    } catch (e) {
      debugPrint('[GoogleCalendarService] deleteEvent error: $e');
      return false;
    }
  }
}
