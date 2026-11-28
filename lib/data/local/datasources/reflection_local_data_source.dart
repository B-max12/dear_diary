import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;
import 'quran_verses_bank.dart';
import 'urdu_literature_bank.dart';

/// Drift data source for daily reflections, Quran reflections, and static content.
class ReflectionLocalDataSource {
  ReflectionLocalDataSource(this._db);

  final local.AppDatabase _db;

  // ── History (Task 16): all reflections, newest first ───────────

  Stream<List<local.DailyReflection>> watchAllDaily(String userId) =>
      (_db.select(_db.dailyReflections)
            ..where((t) =>
                t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.desc(t.reflectionDate),
              (t) => OrderingTerm.desc(t.updatedAt),
            ]))
          .watch();

  Stream<List<local.QuranReflection>> watchAllQuran(String userId) =>
      (_db.select(_db.quranReflections)
            ..where((t) =>
                t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.desc(t.reflectionDate),
              (t) => OrderingTerm.desc(t.updatedAt),
            ]))
          .watch();

  // ── Static content queries ─────────────────────────────────────

  Future<List<local.PhilosopherQuote>> allQuotes() =>
      _db.select(_db.philosopherQuotes).get();

  Future<List<local.DailyPuzzle>> allPuzzles() =>
      _db.select(_db.dailyPuzzles).get();

  Future<List<local.QuranVerse>> allVerses() =>
      _db.select(_db.quranVerses).get();

  // ── Single row lookups ─────────────────────────────────────────

  Future<local.DailyReflection?> getDaily(
    String userId,
    String date,
    String type,
  ) =>
      (_db.select(_db.dailyReflections)
            ..where((t) =>
                t.userId.equals(userId) &
                t.reflectionDate.equals(date) &
                t.reflectionType.equals(type) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  Future<local.QuranReflection?> getQuran(
    String userId,
    String date,
  ) =>
      (_db.select(_db.quranReflections)
            ..where((t) =>
                t.userId.equals(userId) &
                t.reflectionDate.equals(date) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  // ── Insert / Update (upsert) ───────────────────────────────────

  Future<void> upsertDaily(local.DailyReflectionsCompanion row) async {
    final existing = await (_db.select(_db.dailyReflections)
          ..where((t) =>
              t.userId.equals(row.userId.value) &
              t.reflectionDate.equals(row.reflectionDate.value) &
              t.reflectionType.equals(row.reflectionType.value)))
        .getSingleOrNull();

    if (existing != null) {
      await (_db.update(_db.dailyReflections)
            ..where((t) => t.id.equals(existing.id)))
          .write(local.DailyReflectionsCompanion(
        contentId: row.contentId,
        response: row.response,
        updatedAt: row.updatedAt,
        syncStatus: const Value(AppConstants.syncStatusPending),
        deletedAt: const Value(null),
      ));
    } else {
      await _db.into(_db.dailyReflections).insert(row);
    }
  }

  Future<void> upsertQuran(local.QuranReflectionsCompanion row) async {
    final existing = await (_db.select(_db.quranReflections)
          ..where((t) =>
              t.userId.equals(row.userId.value) &
              t.reflectionDate.equals(row.reflectionDate.value)))
        .getSingleOrNull();

    if (existing != null) {
      await (_db.update(_db.quranReflections)
            ..where((t) => t.id.equals(existing.id)))
          .write(local.QuranReflectionsCompanion(
        verseId: row.verseId,
        response: row.response,
        updatedAt: row.updatedAt,
        syncStatus: const Value(AppConstants.syncStatusPending),
        deletedAt: const Value(null),
      ));
    } else {
      await _db.into(_db.quranReflections).insert(row);
    }
  }

  // ── Sync helpers ───────────────────────────────────────────────

  Future<List<local.DailyReflection>> pendingDaily(String userId) =>
      (_db.select(_db.dailyReflections)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<List<local.QuranReflection>> pendingQuran(String userId) =>
      (_db.select(_db.quranReflections)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<void> markDailySynced(List<String> ids) =>
      (_db.update(_db.dailyReflections)..where((t) => t.id.isIn(ids))).write(
        const local.DailyReflectionsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  Future<void> markQuranSynced(List<String> ids) =>
      (_db.update(_db.quranReflections)..where((t) => t.id.isIn(ids))).write(
        const local.QuranReflectionsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  // ── Seed static content if empty ───────────────────────────────

  Future<void> ensureContentSeeded() async {
    try {
      final quoteCount = await _db.philosopherQuotes.all().get();
      if (quoteCount.length < 25) {
        await _db.batch((batch) {
          batch.insertAll(
            _db.philosopherQuotes,
            [
              local.PhilosopherQuotesCompanion.insert(
                id: 'q1',
                quote: 'You have power over your mind - not outside events. Realize this, and you will find strength.',
                author: 'Marcus Aurelius',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q2',
                quote: 'Between stimulus and response there is a space. In that space is our power to choose our response.',
                author: 'Viktor Frankl',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q3',
                quote: 'We suffer more often in imagination than in reality.',
                author: 'Seneca',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q4',
                quote: 'Yesterday I was clever, so I wanted to change the world. Today I am wise, so I am changing myself.',
                author: 'Rumi',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q5',
                quote: 'Knowing yourself is the beginning of all wisdom.',
                author: 'Aristotle',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p1',
                quote: 'Two roads diverged in a wood, and I—\nI took the one less traveled by,\nAnd that has made all the difference.',
                author: 'Robert Frost',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p2',
                quote: 'Hope is the thing with feathers\nThat perches in the soul,\nAnd sings the tune without the words,\nAnd never stops at all.',
                author: 'Emily Dickinson',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p3',
                quote: 'Tell me, what is it you plan to do\nWith your one wild and precious life?',
                author: 'Mary Oliver',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p4',
                quote: 'I am the master of my fate,\nI am the captain of my soul.',
                author: 'William Ernest Henley',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p5',
                quote: 'Hold fast to dreams\nFor if dreams die\nLife is a broken-winged bird\nThat cannot fly.',
                author: 'Langston Hughes',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p6',
                quote: 'The wound is the place where the Light enters you.',
                author: 'Jalaluddin Rumi',
              ),
              local.PhilosopherQuotesCompanion.insert(
                id: 'q_p7',
                quote: 'You may write me down in history\nWith your bitter, twisted lies,\nYou may trod me in the very dirt\nBut still, like dust, I\'ll rise.',
                author: 'Maya Angelou',
              ),
              for (final lit in urduLiteratureBank)
                local.PhilosopherQuotesCompanion.insert(
                  id: lit.id,
                  quote: '${lit.urduText}\n\n"${lit.englishMeaning}"',
                  author: '${lit.author} (${lit.authorUrdu})',
                ),
            ],
            mode: InsertMode.insertOrReplace,
          );
        });
      }

      final puzzleCount = await _db.dailyPuzzles.all().get();
      if (puzzleCount.length < 30) {
        await _db.batch((batch) {
          batch.insertAll(
            _db.dailyPuzzles,
            [
              local.DailyPuzzlesCompanion.insert(
                id: 'p1',
                puzzle: 'I speak without a mouth and hear without ears. I have no body, but I come alive with wind. What am I?',
                answer: 'An echo',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p2',
                puzzle: 'The more you take, the more you leave behind. What are they?',
                answer: 'Footsteps',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p3',
                puzzle: 'What has keys but no locks, space but no room, and you can enter but not go in?',
                answer: 'A keyboard',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p4',
                puzzle: 'I am not alive, but I grow; I do not have lungs, but I need air; I do not have a mouth, but water kills me. What am I?',
                answer: 'Fire',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p5',
                puzzle: 'What comes once in a minute, twice in a moment, but never in a thousand years?',
                answer: 'The letter M',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p6',
                puzzle: 'I have branches, but no fruit, trunk or leaves. What am I?',
                answer: 'A bank',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p7',
                puzzle: 'What can travel around the world while staying in a corner?',
                answer: 'A stamp',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p8',
                puzzle: 'I have cities, but no houses. I have mountains, but no trees. I have water, but no fish. What am I?',
                answer: 'A map',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p9',
                puzzle: 'What begins with T, finishes with T, and has T in it?',
                answer: 'A teapot',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p10',
                puzzle: 'What gets wetter the more it dries?',
                answer: 'A towel',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p11',
                puzzle: 'What can you catch, but not throw?',
                answer: 'A cold',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p12',
                puzzle: 'What has a neck but no head?',
                answer: 'A bottle',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p13',
                puzzle: 'Forward I am heavy, but backward I am not. What am I?',
                answer: 'The word Ton',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p14',
                puzzle: 'What belongs to you, but other people use it more than you do?',
                answer: 'Your name',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p15',
                puzzle: 'What has to be broken before you can use it?',
                answer: 'An egg',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p16',
                puzzle: 'I am tall when I am young, and I am short when I am old. What am I?',
                answer: 'A candle',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p17',
                puzzle: 'What has hands, but cannot clap?',
                answer: 'A clock',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p18',
                puzzle: 'What has an eye, but cannot see?',
                answer: 'A needle',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p19',
                puzzle: 'What can you hold in your right hand, but never in your left hand?',
                answer: 'Your left hand',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p20',
                puzzle: 'What can fill a room but takes up no space?',
                answer: 'Light',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p21',
                puzzle: 'The person who makes it has no need of it; the person who buys it has no use for it. What is it?',
                answer: 'A coffin',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p22',
                puzzle: 'What disappears as soon as you say its name?',
                answer: 'Silence',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p23',
                puzzle: 'I have no life, but I can die. What am I?',
                answer: 'A battery',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p24',
                puzzle: 'What begins with an E, ends with an E, but only contains one letter?',
                answer: 'An envelope',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p25',
                puzzle: 'What flies without wings, cries without eyes, and wherever it flies, darkness flies with it?',
                answer: 'A storm cloud',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p26',
                puzzle: 'I have a spine, but no bones. I have leaves, but no branches. What am I?',
                answer: 'A book',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p27',
                puzzle: 'What runs, but never walks, often murmurs, but never talks, has a bed, but never sleeps?',
                answer: 'A river',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p28',
                puzzle: 'What loses its head in the morning and gets it back at night?',
                answer: 'A pillow',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p29',
                puzzle: 'The more there is, the less you see. What is it?',
                answer: 'Darkness',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p30',
                puzzle: 'If you drop me I’m sure to crack, but give me a smile and I’ll always smile back. What am I?',
                answer: 'A mirror',
              ),
              local.DailyPuzzlesCompanion.insert(
                id: 'p31',
                puzzle: 'What question can you never answer yes to?',
                answer: 'Are you asleep yet?',
              ),
            ],
            mode: InsertMode.insertOrReplace,
          );
        });
      }

      final verseCount = await _db.quranVerses.all().get();
      if (verseCount.length < 50) {
        await _db.batch((batch) {
          batch.insertAll(
            _db.quranVerses,
            quranVersesBank.map((v) => local.QuranVersesCompanion.insert(
                  id: v.id,
                  surahNumber: v.surahNumber,
                  surahName: v.surahName,
                  ayahNumber: v.ayahNumber,
                  arabicText: v.arabicText,
                  translation: '${v.englishTranslation}\n\n${v.urduTranslation}',
                  translator: v.translator,
                  source: v.urduTranslation,
                )),
            mode: InsertMode.insertOrReplace,
          );
        });
      }
    } catch (_) {}
  }
}
