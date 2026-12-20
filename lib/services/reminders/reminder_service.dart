import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/reminder_item.dart';

class ReminderService {
  static ReminderService? _instance;
  static ReminderService get instance => _instance ??= ReminderService();

  static const String channelId = 'dear_diary_reminders_v3';
  static const String channelName = 'Dear Diary Reminders';
  static const String channelDescription = 'Offline Diary Reminders and Alerts';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  File? _file;
  Timer? _ticker;
  final Set<String> _notifiedIds = {};

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      tz.initializeTimeZones();

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      final linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open Reminder',
        defaultIcon: AssetsLinuxIcon('assets/images/app_icon.png'),
      );

      final initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
      );

      await _notifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) {
          debugPrint('Notification clicked: ${details.payload}');
        },
      );

      // Create Android Notification Channel and request runtime permissions
      final androidImplementation = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        const androidChannel = AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );
        await androidImplementation.createNotificationChannel(androidChannel);
        await androidImplementation.requestNotificationsPermission();
        try {
          await androidImplementation.requestExactAlarmsPermission();
        } catch (_) {}
      }

      _isInitialized = true;

      // Seed already-notified items so we don't spam on restart
      final existing = await loadReminders();
      for (final r in existing) {
        if (r.hasNotified || r.isCompleted) {
          _notifiedIds.add(r.id);
        }
      }

      // Start periodic monitor for due reminders
      _startPeriodicCheck();
    } catch (e) {
      debugPrint('Local notifications init fallback: $e');
      _isInitialized = true;
      _startPeriodicCheck();
    }
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      final androidImplementation = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        final enabled = await androidImplementation.areNotificationsEnabled();
        return enabled ?? true;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestPermissions() async {
    try {
      await init();
      final androidImplementation = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        final granted = await androidImplementation.requestNotificationsPermission();
        try {
          await androidImplementation.requestExactAlarmsPermission();
        } catch (_) {}
        return granted ?? false;
      }
      final darwinImplementation = _notifications
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (darwinImplementation != null) {
        final granted = await darwinImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Error requesting notification permissions: $e');
      return false;
    }
  }

  void _startPeriodicCheck() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      _checkPendingReminders();
    });
  }

  /// Stops the background reminder polling timer cleanly (used on dispose / tests).
  void stopPeriodicCheck() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> _checkPendingReminders() async {
    try {
      final now = DateTime.now();
      final reminders = await loadReminders();
      bool modified = false;

      for (int i = 0; i < reminders.length; i++) {
        final r = reminders[i];
        if (!r.isCompleted &&
            !r.hasNotified &&
            !_notifiedIds.contains(r.id) &&
            r.scheduledAt.isBefore(now)) {
          _notifiedIds.add(r.id);
          reminders[i] = r.copyWith(hasNotified: true);
          modified = true;
          await _fireNotificationNow(r);
        }
      }

      if (modified) {
        await saveReminders(reminders);
      }
    } catch (e) {
      debugPrint('Error in pending reminders check: $e');
    }
  }

  Future<void> _fireNotificationNow(ReminderItem item) async {
    final title = '⏰ ${item.title}';
    final body = item.notes.trim().isNotEmpty
        ? item.notes
        : 'Your Dear Diary Reminder is due now.';

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      enableVibration: true,
      visibility: NotificationVisibility.public,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
      fullScreenIntent: false,
      ticker: 'Dear Diary Reminder',
      category: AndroidNotificationCategory.reminder,
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    const linuxDetails = LinuxNotificationDetails();

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      linux: linuxDetails,
    );

    try {
      await _notifications.show(
        id: item.id.hashCode,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: item.id,
      );
    } catch (e) {
      debugPrint('FlutterLocalNotifications show error: $e');
    }

    // Unconditional Linux desktop notification bar fallback
    if (!kIsWeb && Platform.isLinux) {
      try {
        await Process.run('notify-send', [
          '-u',
          'critical',
          '-a',
          'Dear Diary',
          '-i',
          'appointment-soon',
          title,
          body,
        ]);
      } catch (_) {}
    }
  }

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/reminders.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  Future<List<ReminderItem>> loadReminders() async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      return list
          .map((e) => ReminderItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error loading reminders: $e');
      return [];
    }
  }

  Future<void> saveReminders(List<ReminderItem> list) async {
    final file = await _getFile();
    final jsonList = list.map((r) => r.toJson()).toList();
    await file.writeAsString(jsonEncode(jsonList));
  }

  Future<ReminderItem> addReminder({
    required String title,
    String notes = '',
    required DateTime scheduledAt,
  }) async {
    await init();
    await requestPermissions();
    final reminders = await loadReminders();
    final newReminder = ReminderItem(
      id: AppUuid.generate(),
      title: title,
      notes: notes,
      scheduledAt: scheduledAt,
      createdAt: DateTime.now(),
      hasNotified: false,
    );

    reminders.insert(0, newReminder);
    await saveReminders(reminders);

    final diff = scheduledAt.difference(DateTime.now());
    if (diff.inSeconds <= 5) {
      _notifiedIds.add(newReminder.id);
      await _fireNotificationNow(newReminder);
      // Mark as notified in file
      final idx = reminders.indexWhere((r) => r.id == newReminder.id);
      if (idx >= 0) {
        reminders[idx] = newReminder.copyWith(hasNotified: true);
        await saveReminders(reminders);
      }
    } else {
      await _scheduleNotification(newReminder);
    }

    return newReminder;
  }

  Future<void> snoozeReminder(String id) async {
    await requestPermissions();
    final reminders = await loadReminders();
    final idx = reminders.indexWhere((r) => r.id == id);
    if (idx >= 0) {
      final item = reminders[idx];
      final newScheduledAt = DateTime.now().add(const Duration(minutes: 10));
      final updated = item.copyWith(
        scheduledAt: newScheduledAt,
        snoozeCount: item.snoozeCount + 1,
        isCompleted: false,
        hasNotified: false,
      );
      reminders[idx] = updated;
      _notifiedIds.remove(id);
      await saveReminders(reminders);
      await _scheduleNotification(updated);
    }
  }

  Future<void> markDone(String id) async {
    final reminders = await loadReminders();
    final idx = reminders.indexWhere((r) => r.id == id);
    if (idx >= 0) {
      reminders[idx] = reminders[idx].copyWith(isCompleted: true);
      _notifiedIds.add(id);
      await saveReminders(reminders);
      try {
        await _notifications.cancel(id: id.hashCode);
      } catch (_) {}
    }
  }

  Future<void> deleteReminder(String id) async {
    final reminders = await loadReminders();
    reminders.removeWhere((r) => r.id == id);
    _notifiedIds.remove(id);
    await saveReminders(reminders);
    try {
      await _notifications.cancel(id: id.hashCode);
    } catch (_) {}
  }

  Future<void> _scheduleNotification(ReminderItem item) async {
    try {
      await init();
      final diff = item.scheduledAt.difference(DateTime.now());
      if (diff.isNegative) return;

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        showWhen: true,
        icon: '@mipmap/ic_launcher',
        category: AndroidNotificationCategory.reminder,
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      );

      const linuxDetails = LinuxNotificationDetails();

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
        linux: linuxDetails,
      );

      final tzScheduled = tz.TZDateTime.from(item.scheduledAt, tz.local);

      try {
        await _notifications.zonedSchedule(
          id: item.id.hashCode,
          title: '⏰ ${item.title}',
          body: item.notes.isNotEmpty
              ? item.notes
              : 'Your Dear Diary Reminder is due.',
          scheduledDate: tzScheduled,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: item.id,
        );
      } catch (exactErr) {
        debugPrint('Exact alarm failed, falling back to inexact alarm: $exactErr');
        await _notifications.zonedSchedule(
          id: item.id.hashCode,
          title: '⏰ ${item.title}',
          body: item.notes.isNotEmpty
              ? item.notes
              : 'Your Dear Diary Reminder is due.',
          scheduledDate: tzScheduled,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: item.id,
        );
      }
    } catch (e) {
      debugPrint('Could not schedule local notification: $e');
    }
  }

  static const int studyBuddyNotificationId = 907741;

  /// Schedules a privacy-safe Study Buddy completion alert containing ZERO
  /// personal diary content. Returns `true` ONLY when notification permission
  /// is enabled and the platform scheduler accepts the alert.
  Future<bool> scheduleStudyBuddyAlert({
    required DateTime fireAt,
    required String sessionId,
  }) async {
    try {
      await init();
      final permitted = await areNotificationsEnabled();
      if (!permitted) return false;
      final diff = fireAt.difference(DateTime.now());
      if (diff.isNegative) return false;

      const androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        icon: '@mipmap/ic_launcher',
        category: AndroidNotificationCategory.alarm,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
        linux: LinuxNotificationDetails(),
      );
      final tzFire = tz.TZDateTime.from(fireAt, tz.local);
      try {
        await _notifications.zonedSchedule(
          id: studyBuddyNotificationId,
          title: 'BunBun Focus Complete',
          body: 'Your study session finished. Come back to check in with BunBun!',
          scheduledDate: tzFire,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: 'study_buddy:$sessionId',
        );
        return true;
      } catch (_) {
        await _notifications.zonedSchedule(
          id: studyBuddyNotificationId,
          title: 'BunBun Focus Complete',
          body: 'Your study session finished. Come back to check in with BunBun!',
          scheduledDate: tzFire,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'study_buddy:$sessionId',
        );
        return true;
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelStudyBuddyAlert() async {
    try {
      await _notifications.cancel(id: studyBuddyNotificationId);
    } catch (_) {}
  }
}
