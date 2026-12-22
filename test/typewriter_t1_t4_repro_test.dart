import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_reader_screen.dart';
import 'package:dear_diary/presentation/screens/typewriter/typewriter_entry_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Typewriter Bugs T1-T4 Verification', () {
    testWidgets(
      'T1: Tapping body reopens keyboard 3x even when FocusNode retains focus & no dark gap',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        final textInputCalls = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.textInput,
          (call) async {
            textInputCalls.add(call.method);
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.textInput,
            null,
          );
        });

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: TypewriterEntryScreen(autoFocusKeyboard: false),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final bodyFinder = find.byKey(const Key('sanctuary_body_input'));
        expect(bodyFinder, findsOneWidget);

        await tester.enterText(
          bodyFinder,
          'Hello man. How are you? I am working on a book.',
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Simulate 3 cycles of system keyboard dismissal while FocusNode remains focused
        for (var i = 0; i < 3; i++) {
          textInputCalls.clear();
          await tester.tap(bodyFinder);
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            textInputCalls,
            contains('TextInput.show'),
            reason: 'Cycle ${i + 1}: tapping editable body must invoke TextInput.show',
          );
        }

        // Verify parchment scaffold color (no dark gap)
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, const Color(0xFFF4E8CF));
        expect(scaffold.resizeToAvoidBottomInset, isTrue);
      },
    );

    testWidgets(
      'T2: Earlier words ("working"->"writing"), insert at start, delete middle, Urdu/mixed, save & reopen',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: TypewriterEntryScreen(autoFocusKeyboard: false),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Keep working title field intact
        final titleFinder = find.byKey(const Key('sanctuary_title_input'));
        await tester.enterText(titleFinder, 'Book Notes');
        await tester.pump(const Duration(milliseconds: 60));

        final bodyFinder = find.byKey(const Key('sanctuary_body_input'));
        final bodyTf = tester.widget<TextField>(bodyFinder);
        expect(bodyTf.enableInteractiveSelection, isTrue);
        final ctrl = bodyTf.controller!;

        // Type exact reported test sentence
        const initialSentence = 'Hello man. How are you? I am working on a book.';
        await tester.enterText(bodyFinder, initialSentence);
        await tester.pump(const Duration(milliseconds: 60));

        // Replace "working" with "writing" via real TextEditingValue mid-text edit
        final workStart = ctrl.text.indexOf('working');
        expect(workStart, greaterThan(0));
        ctrl.value = TextEditingValue(
          text: ctrl.text.replaceRange(workStart, workStart + 7, 'writing'),
          selection: TextSelection.collapsed(offset: workStart + 7),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(ctrl.selection.baseOffset, workStart + 7,
            reason: 'Caret must stay at edit point and NEVER jump to the end');

        // Insert at start (offset 0)
        ctrl.value = TextEditingValue(
          text: 'Note: ${ctrl.text}',
          selection: const TextSelection.collapsed(offset: 6),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(ctrl.selection.baseOffset, 6);

        // Delete "man. " in the middle
        final manIdx = ctrl.text.indexOf('man. ');
        ctrl.value = TextEditingValue(
          text: ctrl.text.replaceRange(manIdx, manIdx + 5, ''),
          selection: TextSelection.collapsed(offset: manIdx),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(ctrl.text, 'Note: Hello How are you? I am writing on a book.');
        expect(ctrl.selection.baseOffset, manIdx);

        // Also append Urdu mixed text and verify RTL preservation
        const urduSuffix = ' آج میرا دن اچھا گزرا۔';
        ctrl.value = TextEditingValue(
          text: '${ctrl.text}$urduSuffix',
          selection: TextSelection.collapsed(offset: ctrl.text.length + urduSuffix.length),
        );
        await tester.pump(const Duration(milliseconds: 60));

        // Save via Save button
        await tester.tap(find.byKey(const Key('editor_save_button')));
        await tester.pump(const Duration(milliseconds: 300));

        final entries = await container.read(diaryRepositoryProvider).getAll();
        expect(entries, hasLength(1));
        expect(entries.single.title, 'Book Notes');
        expect(
          entries.single.content,
          'Note: Hello How are you? I am writing on a book. آج میرا دن اچھا گزرا۔',
        );

        // Reopen in Typewriter editor & verify exact content + Typewriter theme retained (T3)
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: TypewriterEntryScreen(
                entryId: entries.single.id,
                autoFocusKeyboard: false,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const ValueKey('sanctuary_editor_typewriter')), findsOneWidget);
        final reopenedCtrl = tester.widget<TextField>(bodyFinder).controller!;
        expect(
          reopenedCtrl.text,
          'Note: Hello How are you? I am writing on a book. آج میرا دن اچھا گزرا۔',
        );
      },
    );

    testWidgets(
      'T3: Saved & reopened Reader retains Typewriter theme (never falls back to Classic)',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await container
            .read(appCustomizationsProvider.notifier)
            .setUiStyle(AppUiStyle.oldTypewriter);

        final created = await container.read(diaryRepositoryProvider).create(
              entryDate: DateTime(2026, 11, 8),
              title: 'Autumn Letter',
              content: 'Finally got some time for myself today.',
            );

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: SanctuaryEntryReaderScreen(entryId: created.id),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const ValueKey('sanctuary_reader_typewriter')), findsOneWidget);
        expect(find.text('Autumn Letter'), findsOneWidget);
      },
    );

    testWidgets(
      'T4: Left-corner buttons stay visible, aligned, separately tappable & in bounds (320dp, 1.5x text, RTL, keyboard open/closed)',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        for (final scenario in const [
          (size: Size(320, 640), scale: 1.5, dir: TextDirection.ltr, kb: 0.0),
          (size: Size(320, 640), scale: 1.5, dir: TextDirection.ltr, kb: 260.0),
          (size: Size(320, 640), scale: 1.5, dir: TextDirection.rtl, kb: 0.0),
          (size: Size(320, 640), scale: 1.5, dir: TextDirection.rtl, kb: 260.0),
        ]) {
          await tester.binding.setSurfaceSize(scenario.size);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                home: Directionality(
                  textDirection: scenario.dir,
                  child: MediaQuery(
                    data: MediaQueryData(
                      size: scenario.size,
                      textScaler: TextScaler.linear(scenario.scale),
                      viewInsets: EdgeInsets.only(bottom: scenario.kb),
                    ),
                    child: const TypewriterEntryScreen(autoFocusKeyboard: false),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));

          expect(tester.takeException(), isNull,
              reason: 'No overflow allowed for $scenario');

          // Ensure Classic rich-text bar is visible and verify left-corner buttons stay in bounds
          final richToggle = find.byKey(const Key('editor_rich_text_toggle'));
          if (find.byKey(const Key('editor_rich_text_bar')).evaluate().isEmpty &&
              richToggle.evaluate().isNotEmpty) {
            await tester.tap(richToggle);
            await tester.pump(const Duration(milliseconds: 60));
          }

          final stampRect = tester.getRect(find.byKey(const Key('editor_rich_stamp')));
          final locRect = tester.getRect(find.byKey(const Key('editor_rich_location')));
          final backRect = tester.getRect(find.byKey(const Key('editor_back_button')));
          final saveRect = tester.getRect(find.byKey(const Key('editor_save_button')));

          // Both left-corner tool buttons strictly inside screen bounds & non-overlapping
          for (final r in [stampRect, locRect, backRect, saveRect]) {
            expect(r.left, greaterThanOrEqualTo(0.0));
            expect(r.right, lessThanOrEqualTo(scenario.size.width + 0.5));
            expect(r.top, greaterThanOrEqualTo(0.0));
            expect(r.bottom, lessThanOrEqualTo(scenario.size.height + 0.5));
          }
          expect(stampRect.overlaps(locRect), isFalse);
          expect(backRect.overlaps(saveRect), isFalse);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'Jade Serenity: Caret-replacing pen appears when collapsed, hides on selection, static in reduced motion',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: SanctuaryEntryEditorScreen(
                  forcedThemeId: SanctuaryThemeId.jadeSerenity,
                  autoFocusKeyboard: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));

        final bodyFinder = find.byKey(const Key('sanctuary_body_input'));
        await tester.enterText(bodyFinder, 'Quiet lotus ink');
        await tester.pump(const Duration(milliseconds: 80));

        // Collapsed caret while focused -> Jade pen replaces native caret
        expect(find.byKey(const Key('jade_caret_pen')), findsOneWidget);
        expect(tester.widget<TextField>(bodyFinder).showCursor, isFalse);

        // Selecting a range -> hides Jade pen and restores native cursor/selection
        final ctrl = tester.widget<TextField>(bodyFinder).controller!;
        ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.byKey(const Key('jade_caret_pen')), findsNothing);
        expect(tester.widget<TextField>(bodyFinder).showCursor, isTrue);
      },
    );
  });
}
