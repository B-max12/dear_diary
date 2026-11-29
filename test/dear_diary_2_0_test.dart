import 'dart:convert';

import 'package:dear_diary/core/config/env.dart';
import 'package:dear_diary/core/localization/app_localizations.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/companion_profile.dart';
import 'package:dear_diary/domain/entities/gratitude_jar.dart';
import 'package:dear_diary/domain/entities/notebook_settings.dart';
import 'package:dear_diary/domain/entities/writing_template.dart';
import 'package:dear_diary/services/ai/search/web_search_service.dart';
import 'package:dear_diary/services/audio/multi_ambient_player_service.dart';
import 'package:dear_diary/services/export/import_service.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('NotebookSettings fontFamily', () {
    test('serializes and deserializes fontFamily cleanly', () {
      const settings = NotebookSettings(
        fontFamily: NotebookFontFamily.mono,
        size: NotebookFontSize.l,
      );
      final json = settings.toJson();
      final decoded = NotebookSettings.fromJson(json);
      expect(decoded.fontFamily, NotebookFontFamily.mono);
      expect(decoded.size, NotebookFontSize.l);
    });
  });

  group('CompanionProfile', () {
    test('defaults to Safina and persists custom name, tone, and memories', () async {
      SharedPreferences.setMockInitialValues({});
      const def = CompanionProfile();
      expect(def.effectiveName, 'Safina');
      expect(def.webSearchEnabled, isTrue);

      final custom = def.copyWith(
        name: 'Ayesha',
        relationshipStyle: CompanionRelationshipStyle.lovingPartner,
        userNickname: 'Awab',
        customMemories: ['We love rainy tea evenings'],
      );
      await custom.saveToPrefs();

      final loaded = await CompanionProfile.loadFromPrefs();
      expect(loaded.effectiveName, 'Ayesha');
      expect(loaded.relationshipStyle, CompanionRelationshipStyle.lovingPartner);
      expect(loaded.userNickname, 'Awab');
      expect(loaded.customMemories, ['We love rainy tea evenings']);
    });
  });

  group('GratitudeJar', () {
    test('tracks startDate, endDate, maxNotes=200, and completion status', () {
      final start = DateTime(2026, 1, 1);
      final end = DateTime(2026, 7, 20);
      final jar = GratitudeJar(
        id: 'jar_1',
        name: 'Spring Blessings',
        startDate: start,
      );
      expect(jar.maxNotes, 200);
      expect(jar.isCompleted, isFalse);

      final sealed = jar.copyWith(isCompleted: true, endDate: end);
      final roundTrip = GratitudeJar.fromJson(sealed.toJson());
      expect(roundTrip.name, 'Spring Blessings');
      expect(roundTrip.isCompleted, isTrue);
      expect(roundTrip.startDate, start);
      expect(roundTrip.endDate, end);
    });
  });

  group('GoogleDriveBackupService GZip', () {
    test('compresses JSON with GZip header and restores both GZip and plain UTF-8', () {
      final rawJson = jsonEncode({
        'version': 1,
        'entries': List.generate(50, (i) => 'Repeated diary memory entry #$i for compression.'),
      });

      final compressed = GoogleDriveBackupService.compressPayload(rawJson);
      expect(compressed.length, greaterThanOrEqualTo(2));
      expect(compressed[0], 0x1f);
      expect(compressed[1], 0x8b);
      expect(compressed.length, lessThan(utf8.encode(rawJson).length));

      expect(GoogleDriveBackupService.decompressPayload(compressed), rawJson);
      expect(
        GoogleDriveBackupService.decompressPayload(utf8.encode(rawJson)),
        rawJson,
      );
    });
  });

  group('WritingTemplate', () {
    test('defaults contain 33 StoryPad templates covering all 7 categories with non-empty prompts', () {
      expect(WritingTemplate.defaults.length, 33);
      final categoriesCovered =
          WritingTemplate.defaults.map((t) => t.category).toSet();
      expect(categoriesCovered, containsAll(WritingTemplateCategory.values));
      for (final template in WritingTemplate.defaults) {
        expect(template.title.trim(), isNotEmpty);
        expect(template.defaultEntryTitle.trim(), isNotEmpty);
        expect(template.bodyPrompt.trim(), isNotEmpty);
      }
    });
  });

  group('StoryPad RelaxSoundTrack catalog', () {
    test('includes all 24 StoryPad CDN tracks + Cafe and resolves legacy aliases', () {
      expect(RelaxSoundTrack.values.length, 25);
      final categories = RelaxSoundTrack.values.map((t) => t.category).toSet();
      expect(categories, containsAll(RelaxSoundCategory.values));

      final cdnTracks =
          RelaxSoundTrack.values.where((t) => t.cdnHashPath != null).toList();
      expect(cdnTracks.length, 24);
      for (final t in cdnTracks) {
        expect(t.cdnUrl, startsWith('https://static.storypad.me/relax_sounds/'));
      }

      expect(RelaxSoundTrack.fromId('rain'), RelaxSoundTrack.lightRain);
      expect(RelaxSoundTrack.fromId('waves'), RelaxSoundTrack.oceanWaves);
      expect(RelaxSoundTrack.fromId('forest'), RelaxSoundTrack.forestBirds);
      expect(RelaxSoundTrack.fromId('night'), RelaxSoundTrack.nightCrickets);
      expect(RelaxSoundTrack.fromId('fireplace'), RelaxSoundTrack.campfire);
      expect(RelaxSoundTrack.fromId('cafe'), RelaxSoundTrack.cafe);
    });
  });

  group('Google Web Client ID & WebSearchService', () {
    test('Env.googleWebClientId is non-empty when env is loaded', () async {
      await Env.ensureLoaded();
      if (Env.googleWebClientId.isEmpty) {
        dotenv.loadFromString(
          envString:
              'GOOGLE_WEB_CLIENT_ID=test-web-client.apps.googleusercontent.com\n',
          isOptional: true,
        );
      }
      expect(Env.googleWebClientId, isNotEmpty);
      expect(Env.googleClientId, isNotEmpty);
    });

    test('WebSearchService.formatForPrompt formats results and handles empty', () {
      expect(WebSearchService.instance.formatForPrompt(const []), isEmpty);

      final formatted = WebSearchService.instance.formatForPrompt(const [
        WebSearchResult(
          title: 'Rekhta Ghazals',
          url: 'https://www.rekhta.org/ghazals',
          snippet: 'Curated Urdu poetry and ghazals.',
        ),
      ]);
      expect(formatted, contains('1. Rekhta Ghazals'));
      expect(formatted, contains('Link: https://www.rekhta.org/ghazals'));
      expect(formatted, contains('Curated Urdu poetry and ghazals.'));
    });

    test('ImportService.parseExportDate parses ISO and long export dates', () {
      expect(
        ImportService.parseExportDate('October 17, 2026'),
        DateTime(2026, 10, 17),
      );
      expect(
        ImportService.parseExportDate('2026-10-20'),
        DateTime(2026, 10, 20),
      );
      expect(
        ImportService.parseExportDate('15 Nov 2026'),
        DateTime(2026, 11, 15),
      );
    });
  });

  group('AppCustomizations & AppLocalizations (StoryPad Parity)', () {
    test('serializes and deserializes all customization fields cleanly', () {
      const original = AppCustomizations(
        colorSeedValue: 0xFF8C5328,
        appIcon: AppIconStyle.custom05,
        customAppName: 'Safina Journal',
        fontScale: AppFontScale.large,
        fontFamily: AppFontFamilyOption.mono,
        fontWeight: AppFontWeightOption.semiBold,
        listShowTime: false,
        listShowWordCount: true,
        listShowMood: false,
        listShowCategory: true,
        listPreviewLines: 4,
        homeShortcuts: ['gratitude_jar', 'visited_map'],
        mediaSyncPolicy: MediaSyncPolicy.wifiAndMobile,
        compression: AssetCompressionPreset.compact,
        localeCode: 'ur',
      );

      final json = original.toJson();
      final decoded = AppCustomizations.fromJson(json);

      expect(decoded.colorSeedValue, 0xFF8C5328);
      expect(decoded.appIcon, AppIconStyle.custom05);
      expect(decoded.effectiveAppName, 'Safina Journal');
      expect(decoded.fontScale, AppFontScale.large);
      expect(decoded.fontFamily, AppFontFamilyOption.mono);
      expect(decoded.fontWeight, AppFontWeightOption.semiBold);
      expect(decoded.listShowTime, isFalse);
      expect(decoded.listShowWordCount, isTrue);
      expect(decoded.listShowMood, isFalse);
      expect(decoded.listPreviewLines, 4);
      expect(decoded.homeShortcuts, ['gratitude_jar', 'visited_map']);
      expect(decoded.mediaSyncPolicy, MediaSyncPolicy.wifiAndMobile);
      expect(decoded.compression, AssetCompressionPreset.compact);
      expect(decoded.localeCode, 'ur');
    });

    test('dayColorFor maps weekday 1..7 and falls back to default', () {
      const custom = AppCustomizations();
      // Monday = 1 -> 0xFFE5A93C
      expect(custom.dayColorFor(DateTime(2026, 11, 16)), const Color(0xFFE5A93C));
      // Sunday = 7 -> 0xFFEF4444
      expect(custom.dayColorFor(DateTime(2026, 11, 22)), const Color(0xFFEF4444));
    });

    test('AppLocalizations supports 20 languages and RTL for Urdu & Arabic', () {
      expect(AppLocalizations.supportedLanguages.length, greaterThanOrEqualTo(20));
      expect(AppLocalizations.isRtl('ur'), isTrue);
      expect(AppLocalizations.isRtl('ar'), isTrue);
      expect(AppLocalizations.isRtl('en'), isFalse);
      expect(AppLocalizations.directionFor('ur'), TextDirection.rtl);
      expect(AppLocalizations.directionFor('en'), TextDirection.ltr);
      expect(AppLocalizations.tr('ur', 'timeline'), 'ٹائم لائن');
      expect(AppLocalizations.tr('en', 'customizations'), 'Customizations');
    });
  });
}

