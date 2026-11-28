import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import '../../domain/entities/person_dossier.dart';
import '../../services/relationships/relationship_service.dart';
import 'diary_screen_providers.dart';

final relationshipServiceProvider = Provider<RelationshipService>((ref) {
  return RelationshipService.instance;
});

final relationshipDossiersProvider =
    FutureProvider<List<PersonDossier>>((ref) async {
  final entriesAsync = ref.watch(allEntriesProvider);
  final moodsAsync = ref.watch(displayMoodsProvider);
  final service = ref.watch(relationshipServiceProvider);

  final entries = entriesAsync.value ?? <DiaryEntry>[];
  final moods = moodsAsync.value ?? <Mood>[];
  final Map<String, Mood> moodLookup = {for (final m in moods) m.id: m};

  return service.analyzeRelationships(
    entries: entries,
    moodLookup: moodLookup,
  );
});
