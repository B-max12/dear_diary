import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import '../../domain/entities/person_dossier.dart';

class RelationshipService {
  static RelationshipService? _instance;
  static RelationshipService get instance => _instance ??= RelationshipService();

  File? _metadataFile;
  Map<String, Map<String, dynamic>> _userOverrides = {};

  final RegExp _mentionRegex = RegExp(r'@([A-Za-z0-9_]{2,30})');

  Future<File> _getFile() async {
    if (_metadataFile != null) return _metadataFile!;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/relationship_metadata.json');
    if (!await file.exists()) {
      await file.writeAsString(jsonEncode({}));
    }
    _metadataFile = file;
    return file;
  }

  Future<void> _loadOverrides() async {
    try {
      final file = await _getFile();
      final content = await file.readAsString();
      if (content.isNotEmpty) {
        final raw = jsonDecode(content) as Map<String, dynamic>;
        _userOverrides = raw.map((k, v) => MapEntry(k, v as Map<String, dynamic>));
      }
    } catch (e) {
      debugPrint('Failed to load relationship overrides: $e');
    }
  }

  Future<void> savePersonOverride(String name, {String? category, String? notes}) async {
    await _loadOverrides();
    final current = _userOverrides[name.toLowerCase()] ?? {};
    if (category != null) current['category'] = category;
    if (notes != null) current['notes'] = notes;
    _userOverrides[name.toLowerCase()] = current;

    try {
      final file = await _getFile();
      await file.writeAsString(jsonEncode(_userOverrides));
    } catch (e) {
      debugPrint('Failed to save relationship override: $e');
    }
  }

  /// Scans entries and constructs dossiers for all mentioned individuals.
  Future<List<PersonDossier>> analyzeRelationships({
    required List<DiaryEntry> entries,
    Map<String, Mood> moodLookup = const {},
  }) async {
    await _loadOverrides();

    final map = <String, _MutableDossier>{};

    for (final entry in entries) {
      final text = '${entry.title ?? ''}\n${entry.content}';
      final matches = _mentionRegex.allMatches(text);
      if (matches.isEmpty) continue;

      final seenInThisEntry = <String>{};

      for (final match in matches) {
        final rawName = match.group(1);
        if (rawName == null) continue;
        final normalized = rawName.trim();
        final lower = normalized.toLowerCase();

        // Extract a 1-sentence quote context around mention
        final start = (match.start - 40).clamp(0, text.length);
        final end = (match.end + 60).clamp(0, text.length);
        final snippet = text.substring(start, end).replaceAll('\n', ' ').trim();

        if (!map.containsKey(lower)) {
          map[lower] = _MutableDossier(
            displayName: normalized,
            firstSeen: entry.entryDate,
            lastSeen: entry.entryDate,
          );
        }

        final dossier = map[lower]!;
        dossier.mentionCount++;
        if (entry.entryDate.isBefore(dossier.firstSeen)) {
          dossier.firstSeen = entry.entryDate;
        }
        if (entry.entryDate.isAfter(dossier.lastSeen)) {
          dossier.lastSeen = entry.entryDate;
        }

        if (!seenInThisEntry.contains(lower)) {
          seenInThisEntry.add(lower);
          dossier.entryIds.add(entry.id);
          if (snippet.isNotEmpty && dossier.quotes.length < 5) {
            dossier.quotes.add('"...$snippet..."');
          }

          // Factor sentiment from mood
          if (entry.moodId != null && moodLookup.containsKey(entry.moodId)) {
            final moodName = moodLookup[entry.moodId]!.name.toLowerCase();
            if (moodName.contains('happy') || moodName.contains('excited') || moodName.contains('grateful')) {
              dossier.sentimentSum += 0.90;
            } else if (moodName.contains('peace') || moodName.contains('calm') || moodName.contains('love')) {
              dossier.sentimentSum += 0.80;
            } else if (moodName.contains('sad') || moodName.contains('anxious') || moodName.contains('angry')) {
              dossier.sentimentSum += 0.35;
            } else {
              dossier.sentimentSum += 0.60;
            }
            dossier.sentimentEntryCount++;
          }
        }
      }
    }

    final result = <PersonDossier>[];
    for (final entry in map.entries) {
      final item = entry.value;
      final lower = entry.key;
      final overrides = _userOverrides[lower] ?? {};

      final score = item.sentimentEntryCount > 0
          ? (item.sentimentSum / item.sentimentEntryCount).clamp(0.1, 1.0)
          : 0.70;

      String category = (overrides['category'] as String?) ?? '';
      if (category.isEmpty) {
        const petTokens = {
          'cat', 'dog', 'pet', 'kitten', 'puppy', 'parrot', 'bird',
          'horse', 'hamster', 'rabbit', 'bunny', 'paws', 'goldfish',
          'milo', 'luna', 'charlie', 'bella', 'max', 'rocky', 'coco', 'buddy'
        };
        final isPetName = petTokens.contains(lower);
        final hasPetContext = item.quotes.any((q) {
          final lq = q.toLowerCase();
          return lq.contains('dog') ||
              lq.contains('cat') ||
              lq.contains('pet') ||
              lq.contains('vet') ||
              lq.contains('bark') ||
              lq.contains('purr') ||
              lq.contains('kitten') ||
              lq.contains('puppy') ||
              lq.contains('animal');
        });
        category = (isPetName || hasPetContext) ? 'Animals' : 'Inner Circle';
      }

      result.add(PersonDossier(
        name: item.displayName,
        mentionCount: item.mentionCount,
        firstSeen: item.firstSeen,
        lastSeen: item.lastSeen,
        entryIds: item.entryIds,
        sentimentScore: score,
        category: category,
        notes: (overrides['notes'] as String?) ?? '',
        keyQuotes: item.quotes,
      ));
    }

    // Sort by mention frequency descending
    result.sort((a, b) => b.mentionCount.compareTo(a.mentionCount));
    return result;
  }
}

class _MutableDossier {
  _MutableDossier({
    required this.displayName,
    required this.firstSeen,
    required this.lastSeen,
  });

  final String displayName;
  int mentionCount = 0;
  DateTime firstSeen;
  DateTime lastSeen;
  final List<String> entryIds = [];
  final List<String> quotes = [];
  double sentimentSum = 0.0;
  int sentimentEntryCount = 0;
}
