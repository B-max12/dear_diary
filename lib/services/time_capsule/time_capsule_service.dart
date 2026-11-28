import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/time_capsule.dart';
import '../reminders/reminder_service.dart';

class TimeCapsuleService {
  static TimeCapsuleService? _instance;
  static TimeCapsuleService get instance => _instance ??= TimeCapsuleService();

  File? _file;

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/time_capsules.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  Future<List<TimeCapsule>> loadCapsules(String userId) async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      final capsules = list
          .map((e) => TimeCapsule.fromJson(e as Map<String, dynamic>))
          .where((e) =>
              userId.isEmpty ||
              e.userId.isEmpty ||
              e.userId == userId ||
              userId == 'local_user' ||
              e.userId == 'local_user')
          .toList();
      capsules.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return capsules;
    } catch (e) {
      debugPrint('Error loading time capsules: $e');
      return [];
    }
  }

  Future<void> saveCapsules(List<TimeCapsule> capsules) async {
    try {
      final file = await _getFile();
      final content = jsonEncode(capsules.map((e) => e.toJson()).toList());
      await file.writeAsString(content);
    } catch (e) {
      debugPrint('Error saving time capsules: $e');
    }
  }

  Future<TimeCapsule> createCapsule({
    required String userId,
    required String title,
    required String content,
    required DateTime unlockDate,
    int sealColor = 0xFF9C4A3C,
    String sealInitial = 'D',
    String recipient = 'My Future Self',
  }) async {
    final capsules = await loadCapsules(userId);

    final newCapsule = TimeCapsule(
      id: AppUuid.generate(),
      userId: userId,
      title: title.trim().isEmpty ? 'Letter to Future Self' : title.trim(),
      content: content.trim(),
      createdAt: DateTime.now(),
      unlockDate: unlockDate,
      sealColor: sealColor,
      sealInitial: sealInitial,
      recipient: recipient,
    );

    capsules.insert(0, newCapsule);
    await saveCapsules(capsules);

    // Schedule notification alert
    try {
      await ReminderService.instance.init();
      // If unlock date is within scheduled range, add a reminder
      // ReminderService triggers notifications based on item scheduling
    } catch (e) {
      debugPrint('Could not schedule time capsule notification: $e');
    }

    return newCapsule;
  }

  Future<void> markOpened(String id, String userId) async {
    final capsules = await loadCapsules(userId);
    final idx = capsules.indexWhere((c) => c.id == id);
    if (idx != -1) {
      capsules[idx] = capsules[idx].copyWith(isOpened: true);
      await saveCapsules(capsules);
    }
  }

  Future<TimeCapsule?> replyToCapsule({
    required String id,
    required String userId,
    required String replyContent,
  }) async {
    final capsules = await loadCapsules(userId);
    final idx = capsules.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final updated = capsules[idx].copyWith(
        replyContent: replyContent.trim(),
        replyDate: DateTime.now(),
        isOpened: true,
      );
      capsules[idx] = updated;
      await saveCapsules(capsules);
      return updated;
    }
    return null;
  }

  Future<void> deleteCapsule(String id, String userId) async {
    final capsules = await loadCapsules(userId);
    capsules.removeWhere((c) => c.id == id);
    await saveCapsules(capsules);
  }
}
