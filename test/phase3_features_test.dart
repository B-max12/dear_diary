import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/core/theme/app_theme.dart';
import 'package:dear_diary/core/theme/vintage_theme.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/mood.dart';
import 'package:dear_diary/domain/entities/person_dossier.dart';
import 'package:dear_diary/services/relationships/relationship_service.dart';
import 'package:dear_diary/services/ai/analysis/sunday_summary_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 3: Vintage Themes & Journal Covers', () {
    test('All 5 collectible vintage themes are configured with distinct palettes', () {
      expect(VintageThemeType.values.length, equals(5));

      for (final type in VintageThemeType.values) {
        expect(VintagePalette.palettes.containsKey(type), isTrue);
        final palette = VintagePalette.palettes[type]!;
        expect(palette.lightScaffold, isNotNull);
        expect(palette.darkScaffold, isNotNull);
        expect(type.primaryAccent, isNotNull);
        expect(type.foilColor, isNotNull);

        // Verify ThemeData builds smoothly without crashing
        final lightTheme = AppTheme.light(type);
        final darkTheme = AppTheme.dark(type);

        expect(lightTheme.brightness, equals(Brightness.light));
        expect(darkTheme.brightness, equals(Brightness.dark));
      }
    });
  });

  group('Phase 3: Relationship Tracker & @Mentions', () {
    test('Extracts @mentions and builds dossiers with frequency and quotes', () async {
      final service = RelationshipService();
      final now = DateTime.now();

      final entries = [
        DiaryEntry(
          id: 'e1',
          userId: 'user-1',
          title: 'Coffee with @Sarah',
          content: 'Had a wonderful morning conversation with @Sarah about our goals. Then called @Mom.',
          entryDate: now.subtract(const Duration(days: 2)),
          createdAt: now.subtract(const Duration(days: 2)),
          updatedAt: now.subtract(const Duration(days: 2)),
          moodId: 'mood-joy',
        ),
        DiaryEntry(
          id: 'e2',
          userId: 'user-1',
          title: 'Sunday Dinner',
          content: 'Cooked pasta with @Sarah at home.',
          entryDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      const joyMood = Mood(
        id: 'mood-joy',
        userId: 'user-1',
        name: 'Joyful & Happy',
        icon: '✨',
      );

      final dossiers = await service.analyzeRelationships(
        entries: entries,
        moodLookup: {'mood-joy': joyMood},
      );

      expect(dossiers, isNotEmpty);
      expect(dossiers.length, equals(2)); // Sarah and Mom

      final sarah = dossiers.firstWhere((d) => d.name.toLowerCase() == 'sarah');
      expect(sarah.mentionCount, equals(3));
      expect(sarah.entryIds.length, equals(2));
      expect(sarah.keyQuotes, isNotEmpty);
      expect(sarah.sentimentScore, greaterThan(0.70));

      final mom = dossiers.firstWhere((d) => d.name.toLowerCase() == 'mom');
      expect(mom.mentionCount, equals(1));
    });

    test('PersonDossier JSON roundtrip', () {
      final now = DateTime.now();
      final dossier = PersonDossier(
        name: 'Alex',
        mentionCount: 7,
        firstSeen: now.subtract(const Duration(days: 30)),
        lastSeen: now,
        entryIds: ['e1', 'e2'],
        sentimentScore: 0.88,
        category: 'Inner Circle',
        notes: 'Co-founder and mentor',
        keyQuotes: ['"...working with @Alex on the new launch..."'],
      );

      final json = dossier.toJson();
      final revived = PersonDossier.fromJson(json);

      expect(revived.name, equals(dossier.name));
      expect(revived.mentionCount, equals(dossier.mentionCount));
      expect(revived.category, equals(dossier.category));
      expect(revived.notes, equals(dossier.notes));
      expect(revived.sentimentScore, equals(dossier.sentimentScore));
    });
  });

  group('Phase 3: The Sunday Summary', () {
    test('Heuristic fallback produces broadsheet digest for active week', () async {
      const generator = SundaySummaryGenerator(null);
      final now = DateTime.now();

      final weekEntries = [
        DiaryEntry(
          id: 'we1',
          userId: 'user-1',
          title: 'Shipped Feature',
          content: 'We finished the implementation ahead of schedule. Feeling deeply fulfilled.',
          entryDate: now.subtract(const Duration(days: 1)),
          createdAt: now.subtract(const Duration(days: 1)),
          updatedAt: now.subtract(const Duration(days: 1)),
          wordCount: 150,
        ),
        DiaryEntry(
          id: 'we2',
          userId: 'user-1',
          title: 'Walk in the Rain',
          content: 'A quiet afternoon walk through the park.',
          entryDate: now.subtract(const Duration(days: 3)),
          createdAt: now.subtract(const Duration(days: 3)),
          updatedAt: now.subtract(const Duration(days: 3)),
          wordCount: 100,
        ),
      ];

      final report = await generator.generateReport(weekEntries: weekEntries);

      expect(report.headline, isNotEmpty);
      expect(report.editorialOverview, isNotEmpty);
      expect(report.totalEntriesWritten, equals(2));
      expect(report.totalWordsWritten, equals(250));
      expect(report.weeklyMilestones, isNotEmpty);
      expect(report.quoteOfTheWeek, isNotEmpty);
    });

    test('SundaySummaryReport handles quiet week when no entries exist', () async {
      const generator = SundaySummaryGenerator(null);
      final report = await generator.generateReport(weekEntries: []);

      expect(report.totalEntriesWritten, equals(0));
      expect(report.headline, contains('Quiet Page'));
      expect(report.editorialOverview, isNotEmpty);
    });
  });
}
