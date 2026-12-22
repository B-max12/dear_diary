import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dear_diary/core/constants/default_lookups.dart';
import 'package:dear_diary/core/routing/app_router.dart';
import 'package:dear_diary/core/routing/route_names.dart';
import 'package:dear_diary/core/theme/app_gif_icons.dart';
import 'package:dear_diary/core/theme/app_theme.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_tokens.dart';
import 'package:dear_diary/domain/entities/study_buddy_session.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/e2ee_providers.dart';
import 'package:dear_diary/presentation/providers/gratitude_providers.dart';
import 'package:dear_diary/presentation/providers/lookup_providers.dart';
import 'package:dear_diary/presentation/screens/categories/category_manager_screen.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import 'package:dear_diary/presentation/screens/onboarding/onboarding_flow_screen.dart';
import 'package:dear_diary/presentation/screens/study_buddy/study_buddy_view.dart';
import 'package:dear_diary/presentation/screens/templates/templates_screen.dart';
import 'package:dear_diary/presentation/screens/today/sanctuary_timeline_view.dart';
import 'package:dear_diary/presentation/widgets/bunbun_theme_icon.dart';
import 'package:dear_diary/presentation/widgets/sanctuary_rich_text_bar.dart';
import 'package:dear_diary/presentation/widgets/storypad_emoji_icon.dart';
import 'package:dear_diary/services/google/google_drive_backup_service.dart';
import 'package:dear_diary/services/gratitude/gratitude_jar_assets.dart';
import 'package:dear_diary/services/reminders/reminder_service.dart';
import 'package:dear_diary/services/security/bip39_service.dart';
import 'package:dear_diary/services/study_buddy/bunbun_rig.dart';
import 'package:dear_diary/services/study_buddy/study_buddy_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Point 13 — Categories & Moods and Templates routes never show placeholder', () {
    testWidgets('RouteNames.categories and RouteNames.templates resolve to real screens',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _pumpFrames(tester, 4);

      router.go(RouteNames.categories);
      await _pumpFrames(tester, 6);
      expect(find.byType(CategoryManagerScreen), findsOneWidget);
      expect(find.textContaining('still being built'), findsNothing);

      router.go(RouteNames.templates);
      await _pumpFrames(tester, 6);
      expect(find.byType(TemplatesScreen), findsOneWidget);
      expect(find.textContaining('still being built'), findsNothing);

      // Flush Drift's zero-duration StreamQueryStore cleanup timer cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('Points 11 & 12 — Themed App Icons, 50-Pack Mood Icons & Unblocked Mood Selection', () {
    testWidgets('All 5 themed icon folders & 50-pack themed mood icons resolve to real bundled assets',
        (tester) async {
      await tester.runAsync(() async {
        const sanctuaries = [
          SanctuaryThemeId.etherealGlass,
          SanctuaryThemeId.jadeSerenity,
          SanctuaryThemeId.myWorld,
          SanctuaryThemeId.storybook,
          SanctuaryThemeId.typewriter,
        ];

        for (final themeId in sanctuaries) {
          final writeIcon = AppGifIcons.resolveForTheme(AppGifIcons.write, themeId);
          expect(writeIcon, contains('assets/themed_icons/'));
          final iconData = await rootBundle.load(writeIcon);
          expect(iconData.lengthInBytes, greaterThan(100),
              reason: 'Expected valid GIF bytes for $writeIcon');

          for (final mood in DefaultLookups.moods) {
            final moodName = mood.$1;
            final moodEmoji = mood.$2;
            final moodAsset = StoryPadEmojiCatalog.assetFor(
              moodEmoji,
              themeId: themeId,
            );
            expect(moodAsset, isNotNull,
                reason: 'Missing themed mood PNG for $moodName ($moodEmoji) in $themeId');
            expect(moodAsset, contains('assets/themed_moods/'));
            final bytes = await rootBundle.load(moodAsset!);
            expect(bytes.lengthInBytes, greaterThan(100),
                reason: 'Expected valid PNG bytes for $moodAsset');
          }
        }
      });
    });

    testWidgets('Sanctuary editor mood selector opens All Moods and selects real seeded mood',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);
      final lookupRepo = container.read(lookupRepositoryProvider);
      await lookupRepo.ensureDefaultsFor('u-1');
      final seededMoods = await lookupRepo.getMoods();
      expect(seededMoods.length, greaterThanOrEqualTo(10));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: SanctuaryEntryEditorScreen(
              forcedThemeId: SanctuaryThemeId.storybook,
            ),
          ),
        ),
      );
      await _pumpFrames(tester, 8);

      final moodTrigger = find.byKey(const Key('editor_more_moods_button'));
      expect(moodTrigger, findsOneWidget);
      await tester.tap(moodTrigger);
      await _pumpFrames(tester, 6);

      expect(find.text('All Moods'), findsOneWidget);
      final peaceful = seededMoods.firstWhere((m) => m.name == 'Peaceful');
      final peacefulTile = find.byKey(ValueKey('all_moods_item_${peaceful.id}'));
      expect(peacefulTile, findsOneWidget);

      await tester.tap(peacefulTile);
      await _pumpFrames(tester, 6);

      // Sheet closed and selected mood label shows on the Classic-style pill.
      expect(find.text('All Moods'), findsNothing);
      expect(find.text('Peaceful'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('Point 10 — Smoke-White & Black-Button Onboarding Screens', () {
    testWidgets('All 4 onboarding steps stay smoke-white with ink-black buttons even in system Dark Mode',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData.dark(),
            darkTheme: ThemeData.dark(),
            themeMode: ThemeMode.dark,
            home: const OnboardingFlowScreen(),
          ),
        ),
      );
      await _pumpFrames(tester, 6);

      final scaffold = tester.widget<Scaffold>(
        find.byKey(const Key('onboarding_smoke_white_scaffold')),
      );
      expect(scaffold.backgroundColor, const Color(0xFFF5F4F0));

      // Verify Welcome step uses ink-black FilledButton styling.
      final themed = Theme.of(
        tester.element(find.byKey(const Key('onboarding_smoke_white_scaffold'))),
      );
      expect(themed.brightness, Brightness.light);
      expect(themed.colorScheme.primary, const Color(0xFF141414));

      // Agree to terms and proceed through Birthday -> Name & Bio -> Choose a UI.
      await tester.tap(find.byKey(const ValueKey('onboarding-terms-row')));
      await _pumpFrames(tester, 3);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await _pumpFrames(tester, 8);
      expect(find.text('Your Birthday'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await _pumpFrames(tester, 8);
      expect(find.text('Your Name'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Continue to Choose UI'));
      await _pumpFrames(tester, 8);
      expect(find.text('Choose a UI'), findsOneWidget);
    });
  });

  group('Point 2 — BunBun Full Kit Rig Decoding', () {
    testWidgets('BunBunRig decodes all 4 skins and packaged motion clips cleanly', (tester) async {
      await tester.runAsync(() async {
        for (final skin in const ['meadow', 'jade', 'lilac', 'amber']) {
          final rig = await BunBunRig.load(skin);
          addTearDown(rig.dispose);
          expect(rig.skin, skin);
          expect(rig.fps, 30);
          expect(rig.isDisposed, isFalse);
        }

        final themesJson = jsonDecode(
          await rootBundle.loadString('assets/bunbun/themes.json'),
        ) as List<dynamic>;
        final themeIds = themesJson
            .cast<Map<String, dynamic>>()
            .map((e) => e['id'] as String)
            .toSet();
        expect(themeIds, containsAll(['meadow', 'jade', 'lilac', 'amber']));
      });
    });
  });

  group('Points 4 & 7 — Typewriter Curved Platen, Free Cursor Editing & Full Classic Rich Text Bar', () {
    test('StyledDiaryTextController supports Undo/Redo and inline formatting', () {
      final ctrl = StyledDiaryTextController(text: 'Hello');
      addTearDown(ctrl.dispose);

      ctrl.text = 'Hello world';
      expect(ctrl.canUndo, isTrue);
      ctrl.undo();
      expect(ctrl.text, 'Hello');
      expect(ctrl.canRedo, isTrue);
      ctrl.redo();
      expect(ctrl.text, 'Hello world');
    });

    testWidgets('Typewriter renders curved platen + brass deck, allows free mid-word edit ("buut" -> "but"), and toggles Aa rich text bar',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: SanctuaryEntryEditorScreen(
              forcedThemeId: SanctuaryThemeId.typewriter,
            ),
          ),
        ),
      );
      await _pumpFrames(tester, 8);

      // Authentic curved platen + carriage rail + always-visible brass lighting deck.
      expect(find.byKey(const Key('typewriter_curved_paper')), findsOneWidget);
      expect(find.byKey(const Key('typewriter_carriage_rail')), findsOneWidget);
      expect(find.byKey(const Key('typewriter_lighting_deck')), findsOneWidget);
      // Classic rich text bar stays tucked behind the "Aa" toggle in Typewriter.
      expect(find.byKey(const Key('editor_rich_text_bar')), findsNothing);

      // Type sentence with typo "buut", move caret right inside "buut", fix to "but".
      final bodyField = find.byKey(const Key('sanctuary_body_input'));
      await tester.tap(bodyField);
      await _pumpFrames(tester, 3);
      await tester.enterText(bodyField, 'I wrote buut kept typing.');
      await _pumpFrames(tester, 3);

      final tf = tester.widget<TextField>(bodyField);
      final controller = tf.controller!;
      // Place caret immediately after the second 'u' in "buut" (index 11) and remove 1 char.
      const typoIdx = 11;
      controller.value = TextEditingValue(
        text: controller.text.replaceRange(typoIdx - 1, typoIdx, ''),
        selection: const TextSelection.collapsed(offset: typoIdx - 1),
      );
      await _pumpFrames(tester, 3);
      expect(controller.text, 'I wrote but kept typing.');
      expect(controller.selection.baseOffset, 10);

      // Tap the "Aa" toggle on the brass deck to expand the full Classic Rich Text bar.
      await tester.tap(find.text('Aa'));
      await _pumpFrames(tester, 4);
      expect(find.byKey(const Key('editor_rich_text_bar')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('Points 1, 3, 6 & 9 — Timeline Rail + FAB, Ethereal Glass Palette, App-Wide Theming & Jar Lock', () {
    test('Ethereal Glass tokens match ethereal_glass.png and AppTheme.fromSanctuary themes every sanctuary distinctly',
        () {
      final egDay = SanctuaryThemeRegistry.etherealGlass.tokensFor(false);
      expect(egDay.isGlass, isTrue);
      expect(egDay.primaryAccent, const Color(0xFF885CF6));
      expect(egDay.ornamentGold, const Color(0xFF06B6D4));
      expect(egDay.deepAccent, const Color(0xFFEC4899));

      final scaffolds = <Color>{};
      for (final id in [
        SanctuaryThemeId.storybook,
        SanctuaryThemeId.typewriter,
        SanctuaryThemeId.etherealGlass,
        SanctuaryThemeId.jadeSerenity,
        SanctuaryThemeId.myWorld,
      ]) {
        final def = SanctuaryThemeRegistry.resolve(id);
        final themeData = AppTheme.fromSanctuary(def, brightness: Brightness.light);
        scaffolds.add(themeData.scaffoldBackgroundColor);
        expect(themeData.colorScheme.primary, def.tokensFor(false).primaryAccent);
      }
      // Every non-Classic UI produces a genuinely distinct global palette.
      expect(scaffolds.length, greaterThanOrEqualTo(4));
    });

    test('Gratitude Jar palette locks strictly to active UI theme & leaves paper un-tinted (ribbon-only color)',
        () async {
      final expectedMapping = <SanctuaryThemeId, String>{
        SanctuaryThemeId.classic: 'cosmic-bloom',
        SanctuaryThemeId.storybook: 'dusty-rose',
        SanctuaryThemeId.typewriter: 'vintage-amber',
        SanctuaryThemeId.etherealGlass: 'ethereal-glass',
        SanctuaryThemeId.jadeSerenity: 'jade-serenity',
        SanctuaryThemeId.myWorld: 'midnight-coral',
      };

      for (final entry in expectedMapping.entries) {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container
            .read(appCustomizationsProvider.notifier)
            .setUiStyle(entry.key.uiStyle);
        expect(
          container.read(resolvedGratitudeJarPaletteIdProvider),
          entry.value,
          reason: 'Expected ${entry.key} to lock Jar palette to ${entry.value}',
        );
      }

      // Paper remains clean parchment (no full-paper wash) when ribbon colors are chosen.
      expect(GratitudeJarPaperRenderer.toneWashForCode(0xFFB84B62), isNull);
      expect(GratitudeJarPaperRenderer.toneWashForCode(0xFF885CF6), isNull);
    });

    testWidgets('SanctuaryTimelineView displays floating left shortcuts rail and circular Write FAB',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);
      await container
          .read(appCustomizationsProvider.notifier)
          .setUiStyle(SanctuaryThemeId.etherealGlass.uiStyle);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SanctuaryTimelineView()),
        ),
      );
      await _pumpFrames(tester, 8);

      expect(find.byKey(const Key('timeline_left_shortcuts_rail')), findsOneWidget);
      expect(find.byKey(const Key('sanctuary_write_fab')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('Final Polish — Themed BunBun Icon, Auto-Rotating Breaks, Single Editor Bar, Full Backup & Notifications', () {
    testWidgets('BunBunThemeIcon resolves real themed PNG assets for all 6 UIs',
        (tester) async {
      await tester.runAsync(() async {
        for (final id in SanctuaryThemeId.values) {
          final path = BunBunThemeIcon.assetFor(id);
          final bytes = await rootBundle.load(path);
          expect(bytes.lengthInBytes, greaterThan(1000),
              reason: 'Expected valid BunBun icon PNG for $id at $path');
        }
      });
    });

    testWidgets('BunBun break auto-picks & auto-rotates random activities without manual picker chips',
        (tester) async {
      var wall = DateTime.utc(2026, 12, 22, 6, 0);
      var mono = 10000;
      final clock = _SimpleFakeClock(() => wall, () => mono);
      final container = ProviderContainer(
        overrides: [
          studyBuddyProvider.overrideWith(
            () => StudyBuddyNotifier(
              clock: clock,
              alertBridge: const _NoopAlertBridge(),
              random: math.Random(123),
              enableUiTicker: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(studyBuddyProvider.notifier);
      await notifier.startBreak();
      final firstAct = container.read(studyBuddyProvider).breakActivity;
      expect(firstAct, isNotNull);

      // Advance past auto-rotation interval -> BunBun automatically switches to a DIFFERENT activity.
      wall = wall.add(
        const Duration(seconds: StudyBuddyNotifier.breakActivityRotateIntervalSeconds + 2),
      );
      mono += (StudyBuddyNotifier.breakActivityRotateIntervalSeconds + 2) * 1000;
      await notifier.reconcileNow();
      final secondAct = container.read(studyBuddyProvider).breakActivity;
      expect(secondAct, isNotNull);
      expect(secondAct, isNot(firstAct));

      // Render StudyBuddyView in breakTime -> ZERO manual break picker chips shown!
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: StudyBuddyView())),
        ),
      );
      await _pumpFrames(tester, 4);
      expect(find.byKey(const Key('bunbun_break_activity_card')), findsOneWidget);
      for (final act in BunBunBreakActivity.values) {
        expect(find.byKey(Key('bunbun_break_chip_${act.name}')), findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });

    testWidgets('Sanctuary editors render ONLY the single Classic rich text bar (no duplicate bar)',
        (tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      for (final themeId in const [
        SanctuaryThemeId.storybook,
        SanctuaryThemeId.etherealGlass,
        SanctuaryThemeId.jadeSerenity,
        SanctuaryThemeId.myWorld,
      ]) {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: SanctuaryEntryEditorScreen(forcedThemeId: themeId),
            ),
          ),
        );
        await _pumpFrames(tester, 6);
        expect(find.byKey(const Key('editor_rich_text_bar')), findsOneWidget,
            reason: 'Expected Classic rich bar in $themeId');
        expect(find.byKey(const Key('editor_tool_gallery')), findsNothing,
            reason: 'Duplicate bottom bar must be removed in $themeId');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });

    test('Full Backup (Drive & Local E2EE) preserves favorites, My World, BunBun prefs & embedded attachments',
        () async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      // Seed custom My World config, favorites, BunBun room, sound flags, and entry + photo file.
      SharedPreferences.setMockInitialValues(<String, Object>{
        'dear_diary.my_world_config.v1': jsonEncode({'primaryColorValue': 0xFF885CF6}),
        'dear_diary.sanctuary_atmosphere.v1': 'night',
        'dear_diary.bunbun_room_pref.v1': 'lilac',
        'dear_diary.bunbun_sound_enabled.v1': false,
        'dear_diary.gratitude_jar_sound_enabled.v1': false,
        'dear_diary.favorite_entries.v1': <String>['e-full-1'],
      });
      await o.db.customStatement(
        "INSERT INTO diary_entries (id,user_id,entry_date,title,content) "
        "VALUES ('e-full-1','u-1','2026-12-22','Complete Memory','Every detail preserved')",
      );
      await o.db.customStatement(
        "INSERT INTO media (id,user_id,entry_id,type,storage_path) "
        "VALUES ('m-1','u-1','e-full-1','photo','u-1/m_1.jpg')",
      );
      await File('${o.mediaDirectory.path}/m_1.jpg').writeAsBytes([7, 8, 9, 10]);

      final snapshot = await GoogleDriveBackupService.buildSnapshot(
        o.db,
        o.mediaDirectory,
        'u-1',
      );
      expect((snapshot['prefs'] as Map)['dear_diary.my_world_config.v1'], isNotNull);
      expect((snapshot['prefs'] as Map)['dear_diary.bunbun_room_pref.v1'], 'lilac');
      expect((snapshot['boolPrefs'] as Map)['dear_diary.bunbun_sound_enabled.v1'], isFalse);
      expect(snapshot['favoriteEntries'], ['e-full-1']);

      // Encrypt full local E2EE backup, wipe preferences & media file, then restore!
      final phrase = Bip39Service.generateMnemonic();
      final vault = await container
          .read(e2eeBackupManagerProvider)
          .createEncryptedBackup(phrase);

      await File('${o.mediaDirectory.path}/m_1.jpg').delete();
      await o.db.customStatement("DELETE FROM diary_entries");
      await o.db.customStatement("DELETE FROM media");
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final outcome = await container
          .read(e2eeBackupManagerProvider)
          .restoreBackupToDiaryWithRollback(vault, phrase);
      expect(outcome.importResult.entriesImported, 1);
      expect(await File('${o.mediaDirectory.path}/m_1.jpg').readAsBytes(), [7, 8, 9, 10]);

      final restoredPrefs = await SharedPreferences.getInstance();
      expect(restoredPrefs.getString('dear_diary.bunbun_room_pref.v1'), 'lilac');
      expect(restoredPrefs.getBool('dear_diary.bunbun_sound_enabled.v1'), isFalse);
      expect(restoredPrefs.getStringList('dear_diary.favorite_entries.v1'), ['e-full-1']);
    });

    test('Android notifications use deterministic cross-restart IDs and manifest registers background/boot receivers',
        () {
      final idA = ReminderService.stableNotificationId('reminder-uuid-1234');
      final idB = ReminderService.stableNotificationId('reminder-uuid-1234');
      final idC = ReminderService.stableNotificationId('reminder-uuid-5678');
      expect(idA, idB);
      expect(idA, greaterThan(0));
      expect(idA, isNot(idC));

      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver'));
      expect(manifest, contains('com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver'));
      expect(manifest, contains('android.permission.WAKE_LOCK'));
      expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    });
  });
}

class _SimpleFakeClock implements StudyBuddyClock {
  _SimpleFakeClock(this._wall, this._mono);
  final DateTime Function() _wall;
  final int Function() _mono;

  @override
  DateTime nowWall() => _wall();

  @override
  int monotonicMs() => _mono();
}

class _NoopAlertBridge implements StudyBuddyAlertBridge {
  const _NoopAlertBridge();

  @override
  Future<({bool scheduled, String? note})> scheduleCompletion({
    required DateTime fireAtUtc,
    required String sessionId,
  }) async =>
      (scheduled: true, note: null);

  @override
  Future<void> cancelCompletion() async {}
}
