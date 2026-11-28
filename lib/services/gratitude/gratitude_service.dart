import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/gratitude_jar.dart';
import '../../domain/entities/gratitude_note.dart';

class GratitudeService {
  static GratitudeService? _instance;
  static GratitudeService get instance => _instance ??= GratitudeService();

  File? _file;
  File? _jarsFile;
  final Random _random = Random();

  Future<File> _getJarsFile() async {
    if (_jarsFile != null) return _jarsFile!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/gratitude_jars.json');
    if (!file.existsSync()) {
      final initialJar = GratitudeJar(
        id: 'jar_1',
        name: 'Jar #1',
        startDate: DateTime.now(),
      );
      file.writeAsStringSync(jsonEncode([initialJar.toJson()]));
    }
    _jarsFile = file;
    return file;
  }

  Future<List<GratitudeJar>> loadJars() async {
    try {
      final file = await _getJarsFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) {
        return [
          GratitudeJar(id: 'jar_1', name: 'Jar #1', startDate: DateTime.now()),
        ];
      }
      final list = jsonDecode(content) as List<dynamic>;
      final jars = list
          .whereType<Map<String, dynamic>>()
          .map(GratitudeJar.fromJson)
          .toList();
      if (jars.isEmpty) {
        return [
          GratitudeJar(id: 'jar_1', name: 'Jar #1', startDate: DateTime.now()),
        ];
      }
      return jars;
    } catch (e) {
      debugPrint('Error loading gratitude jars: $e');
      return [
        GratitudeJar(id: 'jar_1', name: 'Jar #1', startDate: DateTime.now()),
      ];
    }
  }

  Future<void> saveJars(List<GratitudeJar> jars) async {
    try {
      final file = await _getJarsFile();
      await file.writeAsString(jsonEncode(jars.map((j) => j.toJson()).toList()));
    } catch (e) {
      debugPrint('Error saving gratitude jars: $e');
    }
  }

  Future<void> renameJar(String jarId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final jars = await loadJars();
    final idx = jars.indexWhere((j) => j.id == jarId);
    if (idx != -1) {
      jars[idx] = jars[idx].copyWith(name: trimmed);
      await saveJars(jars);
    }
  }

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/gratitude_notes.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  Future<List<GratitudeNote>> loadNotes(String userId) async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      final notes = list
          .map((e) => GratitudeNote.fromJson(e as Map<String, dynamic>))
          .where((e) =>
              userId.isEmpty ||
              e.userId.isEmpty ||
              e.userId == userId ||
              userId == 'local_user' ||
              e.userId == 'local_user')
          .toList();
      // Sort newest first
      notes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notes;
    } catch (e) {
      debugPrint('Error loading gratitude notes: $e');
      return [];
    }
  }

  Future<void> saveNotes(List<GratitudeNote> notes) async {
    try {
      final file = await _getFile();
      final content = jsonEncode(notes.map((e) => e.toJson()).toList());
      await file.writeAsString(content);
    } catch (e) {
      debugPrint('Error saving gratitude notes: $e');
    }
  }

  Future<GratitudeNote> addNote({
    required String userId,
    required String text,
    int colorCode = 0xFFE5A93C,
  }) async {
    final existing = await loadNotes(userId);
    final jars = await loadJars();
    var activeJar = jars.firstWhere(
      (j) => !j.isCompleted,
      orElse: () => jars.last,
    );

    final notesInActive = existing.where((n) => n.jarId == activeJar.id).length;
    if (notesInActive >= activeJar.maxNotes) {
      // Seal full jar and create a new empty jar
      final idx = jars.indexWhere((j) => j.id == activeJar.id);
      if (idx != -1) {
        jars[idx] = activeJar.copyWith(
          isCompleted: true,
          endDate: DateTime.now(),
        );
      }
      final nextNum = jars.length + 1;
      activeJar = GratitudeJar(
        id: 'jar_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Jar #$nextNum',
        startDate: DateTime.now(),
      );
      jars.add(activeJar);
      await saveJars(jars);
    }

    // Randomize slight tilt and scatter inside jar
    final rotation = (_random.nextDouble() * 0.4) - 0.2; // -0.2 to +0.2 rad
    final relX = 0.25 + (_random.nextDouble() * 0.5); // 0.25 to 0.75
    final relY = 0.35 + (_random.nextDouble() * 0.45); // 0.35 to 0.80

    final newNote = GratitudeNote(
      id: AppUuid.generate(),
      userId: userId,
      jarId: activeJar.id,
      note: text.trim(),
      colorCode: colorCode,
      createdAt: DateTime.now(),
      rotation: rotation,
      relativeX: relX,
      relativeY: relY,
    );

    existing.insert(0, newNote);
    await saveNotes(existing);

    // Check if adding this note just filled the jar to 200
    final newCount = existing.where((n) => n.jarId == activeJar.id).length;
    if (newCount >= activeJar.maxNotes) {
      final idx = jars.indexWhere((j) => j.id == activeJar.id);
      if (idx != -1) {
        jars[idx] = activeJar.copyWith(
          isCompleted: true,
          endDate: DateTime.now(),
        );
      }
      final nextNum = jars.length + 1;
      jars.add(GratitudeJar(
        id: 'jar_${DateTime.now().millisecondsSinceEpoch}_next',
        name: 'Jar #$nextNum',
        startDate: DateTime.now(),
      ));
      await saveJars(jars);
    }

    return newNote;
  }

  Future<void> deleteNote(String id, String userId) async {
    final existing = await loadNotes(userId);
    existing.removeWhere((e) => e.id == id);
    await saveNotes(existing);
  }

  Future<void> markOpened(String id, String userId, bool isOpened) async {
    final existing = await loadNotes(userId);
    final index = existing.indexWhere((e) => e.id == id);
    if (index != -1) {
      existing[index] = existing[index].copyWith(isOpened: isOpened);
      await saveNotes(existing);
    }
  }
}
