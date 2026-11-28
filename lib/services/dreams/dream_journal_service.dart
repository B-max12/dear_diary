import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/dream_entry.dart';

class DreamSymbol {
  const DreamSymbol({
    required this.emoji,
    required this.name,
    required this.archetype,
    required this.reflectionHint,
  });

  final String emoji;
  final String name;
  final String archetype;
  final String reflectionHint;
}

class DreamJournalService {
  static DreamJournalService? _instance;
  static DreamJournalService get instance =>
      _instance ??= DreamJournalService();

  File? _file;

  static const List<DreamSymbol> defaultSymbols = [
    DreamSymbol(
      emoji: '🌊',
      name: 'Ocean & Water',
      archetype: 'Subconscious Emotion',
      reflectionHint:
          'Water often reflects the depth and calm of your emotional ocean.',
    ),
    DreamSymbol(
      emoji: '🦅',
      name: 'Flying',
      archetype: 'Liberation & Perspective',
      reflectionHint:
          'Flight represents desire to rise above constraints or view life from a higher lens.',
    ),
    DreamSymbol(
      emoji: '🧗',
      name: 'Falling',
      archetype: 'Surrender of Control',
      reflectionHint:
          'Falling signifies letting go of false grip and learning to trust your landing.',
    ),
    DreamSymbol(
      emoji: '🚪',
      name: 'Secret Room',
      archetype: 'Hidden Potential',
      reflectionHint:
          'Discovering new rooms in an old house mirrors discovering unlived parts of yourself.',
    ),
    DreamSymbol(
      emoji: '⏰',
      name: 'Running Late',
      archetype: 'Time & Pressure',
      reflectionHint:
          'Rushing symbolizes anxieties around societal clocks and personal expectations.',
    ),
    DreamSymbol(
      emoji: '🏚️',
      name: 'Old House',
      archetype: 'The Psyche Architecture',
      reflectionHint:
          'Houses in dreams represent the self; basements are memories, attics are ideals.',
    ),
    DreamSymbol(
      emoji: '🐺',
      name: 'Wild Animals',
      archetype: 'Primal Instincts',
      reflectionHint:
          'Creatures often personify untamed passions, intuition, or unacknowledged fears.',
    ),
    DreamSymbol(
      emoji: '🌪️',
      name: 'Storms & Rain',
      archetype: 'Emotional Release',
      reflectionHint:
          'Tempests indicate pressure needing release to clear the atmosphere for growth.',
    ),
    DreamSymbol(
      emoji: '🚗',
      name: 'Vehicle & Driving',
      archetype: 'Life Trajectory',
      reflectionHint:
          'Whether you were the driver or passenger reflects who controls your current journey.',
    ),
  ];

  Future<File> _getFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/dream_entries.json');
    if (!file.existsSync()) {
      file.writeAsStringSync(jsonEncode([]));
    }
    _file = file;
    return file;
  }

  Future<List<DreamEntry>> loadDreams(String userId) async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      final dreams = list
          .map((e) => DreamEntry.fromJson(e as Map<String, dynamic>))
          .where((e) =>
              userId.isEmpty ||
              e.userId.isEmpty ||
              e.userId == userId ||
              userId == 'local_user' ||
              e.userId == 'local_user')
          .toList();
      dreams.sort((a, b) => b.date.compareTo(a.date));
      return dreams;
    } catch (e) {
      debugPrint('Error loading dreams: $e');
      return [];
    }
  }

  Future<void> saveDreams(List<DreamEntry> dreams) async {
    try {
      final file = await _getFile();
      final content = jsonEncode(dreams.map((e) => e.toJson()).toList());
      await file.writeAsString(content);
    } catch (e) {
      debugPrint('Error saving dreams: $e');
    }
  }

  Future<DreamEntry> saveDream({
    String? id,
    required String userId,
    required DateTime date,
    required String title,
    required String content,
    bool isLucid = false,
    int sleepQuality = 3,
    int clarityRating = 3,
    List<String> symbols = const [],
    String? aiInterpretation,
  }) async {
    final dreams = await loadDreams(userId);

    if (id != null) {
      final idx = dreams.indexWhere((d) => d.id == id);
      if (idx != -1) {
        final updated = dreams[idx].copyWith(
          title: title,
          content: content,
          isLucid: isLucid,
          sleepQuality: sleepQuality,
          clarityRating: clarityRating,
          symbols: symbols,
          aiInterpretation: aiInterpretation,
        );
        dreams[idx] = updated;
        await saveDreams(dreams);
        return updated;
      }
    }

    final newDream = DreamEntry(
      id: id ?? AppUuid.generate(),
      userId: userId,
      date: date,
      title: title.trim().isEmpty ? 'Midnight Dream' : title.trim(),
      content: content.trim(),
      isLucid: isLucid,
      sleepQuality: sleepQuality,
      clarityRating: clarityRating,
      symbols: symbols,
      aiInterpretation: aiInterpretation,
      createdAt: DateTime.now(),
    );

    dreams.insert(0, newDream);
    await saveDreams(dreams);
    return newDream;
  }

  Future<void> deleteDream(String id, String userId) async {
    final dreams = await loadDreams(userId);
    dreams.removeWhere((d) => d.id == id);
    await saveDreams(dreams);
  }
}
