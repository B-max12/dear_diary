import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import 'package:dear_diary/presentation/screens/jade/calligraphy_entry_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

Finder get _field => find.byKey(const Key('sanctuary_body_input'));
Finder get _nib => find.byKey(const Key('jade_caret_pen'));

Future<TextEditingController> _open(
  WidgetTester tester, {
  double scale = 1,
  bool reduced = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final overrides = AppTestOverrides();
  addTearDown(overrides.dispose);
  final container = ProviderContainer(overrides: overrides.overrides);
  addTearDown(container.dispose);
  await tester.binding.setSurfaceSize(const Size(412, 915));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: const CalligraphyEntryScreen(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.showKeyboard(_field);
  await tester.pump();
  return tester.widget<TextField>(_field).controller!;
}

// Observe the actual translate instruction used for the ink dot and nib.
// The independent reference is the focused EditableText's global caret center.
void _checkTip(WidgetTester tester, {bool visible = true}) {
  final state = tester.state<EditableTextState>(
    find.descendant(of: _field, matching: find.byType(EditableText)),
  );
  final editable = state.renderEditable;
  final selection = state.widget.controller.selection;
  expect(selection.isCollapsed && selection.isValid, isTrue);
  final local = editable.getLocalRectForCaret(selection.extent).center;
  final expected = editable.localToGlobal(local);
  final box = tester.renderObject<RenderBox>(_nib);
  final canvas = TestRecordingCanvas();
  tester.widget<CustomPaint>(_nib).painter!.paint(canvas, box.size);
  final moves = canvas.invocations
      .map((record) => record.invocation)
      .where((call) => call.memberName == #translate)
      .toList();
  if (!visible) {
    expect(moves, isEmpty, reason: 'Do not leave a stale nib on the page.');
    return;
  }
  expect(moves, hasLength(1));
  final args = moves.single.positionalArguments;
  final tip = box.localToGlobal(Offset(args[0] as double, args[1] as double));
  final errorPx = (tip - expected).distance * tester.view.devicePixelRatio;
  expect(errorPx, lessThanOrEqualTo(1.0),
      reason: 'The painted tip must be within one physical pixel of the caret.');
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('reported text, fast input, middle edit, idle and selection',
      (tester) async {
    final ctrl = await _open(tester);
    const text = 'hello man  how  are you  how are you';
    for (final suffix in ['y', 'yo', 'you']) {
      final value = text.substring(0, text.length - 3) + suffix;
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      ));
      await tester.pump();
      _checkTip(tester);
      await tester.pump(const Duration(milliseconds: 48));
      _checkTip(tester);
    }
    expect(ctrl.text, text);
    expect(ctrl.selection.extentOffset, text.length);
    final middle = text.lastIndexOf('are') + 3;
    ctrl.selection = TextSelection.collapsed(offset: middle);
    await tester.pump();
    _checkTip(tester);
    ctrl.value = TextEditingValue(
      text: text.replaceRange(middle, middle, ','),
      selection: TextSelection.collapsed(offset: middle + 1),
    );
    await tester.pump(const Duration(milliseconds: 56));
    _checkTip(tester);
    await tester.pump(const Duration(milliseconds: 780));
    _checkTip(tester);
    expect(ctrl.text.endsWith('are, you'), isTrue);
    ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    expect(_nib, findsNothing);
    ctrl.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
    _checkTip(tester);
    await _close(tester);
  });

  testWidgets('Urdu, mixed text, IME, emoji, manual newline and brush',
      (tester) async {
    final ctrl = await _open(tester, scale: 1.2);
    for (final text in ['اردو', 'میری ڈائری hello', 'آج 🌷', 'آج\n', 'آج\nدن']) {
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: text.endsWith('دن')
            ? TextRange(start: text.length - 2, end: text.length)
            : TextRange.empty,
      ));
      await tester.pump();
      _checkTip(tester);
    }
    expect(ctrl.value.composing.isCollapsed, isFalse);
    expect(tester.widget<TextField>(_field).textDirection, TextDirection.rtl);
    await tester.tap(find.byKey(const Key('jade_nib_toggle')));
    await tester.pump();
    expect(find.text('Brush'), findsOneWidget);
    await tester.showKeyboard(_field);
    await tester.pump();
    _checkTip(tester);
    tester.widget<TextField>(_field).focusNode!.unfocus();
    await tester.pump();
    expect(_nib, findsNothing);
    await _close(tester);
  });

  testWidgets('wrapping, selection affinity, resize, scroll and reduced motion',
      (tester) async {
    final ctrl = await _open(tester, reduced: true);
    final text = List.filled(9, 'word').join(' ');
    await tester.enterText(_field, text);
    await tester.pump();
    for (final affinity in TextAffinity.values) {
      ctrl.selection = TextSelection.collapsed(offset: 15, affinity: affinity);
      await tester.pump();
      _checkTip(tester);
    }
    await tester.binding.setSurfaceSize(const Size(370, 850));
    await tester.pump();
    _checkTip(tester);
    ctrl.value = TextEditingValue(
      text: List.filled(55, 'Test').join('\n'),
      selection: const TextSelection.collapsed(offset: 15),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final scroll = tester.widget<SingleChildScrollView>(
      find.ancestor(of: _field, matching: find.byType(SingleChildScrollView)).first,
    ).controller!;
    expect(scroll.position.maxScrollExtent, greaterThan(200));
    for (final offset in [0.0, 28.0, 48.0]) {
      scroll.jumpTo(offset);
      await tester.pump();
      _checkTip(tester);
    }
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    _checkTip(tester, visible: false);
    scroll.jumpTo(0);
    await tester.pump();
    _checkTip(tester);
    await _close(tester);
  });

  testWidgets('Storybook feather quill shares exact live caret anchoring',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final overrides = AppTestOverrides();
    addTearDown(overrides.dispose);
    final container = ProviderContainer(overrides: overrides.overrides);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    await tester.pump(const Duration(milliseconds: 100));
    await tester.showKeyboard(_field);
    await tester.pump();

    final ctrl = tester.widget<TextField>(_field).controller!;
    final quillFinder = find.byKey(const Key('storybook_quill_pen'));

    void checkStorybookTip({bool visible = true}) {
      final state = tester.state<EditableTextState>(
        find.descendant(of: _field, matching: find.byType(EditableText)),
      );
      final editable = state.renderEditable;
      final selection = state.widget.controller.selection;
      final expected = editable.localToGlobal(
        editable.getLocalRectForCaret(selection.extent).center,
      );
      final box = tester.renderObject<RenderBox>(quillFinder);
      final canvas = TestRecordingCanvas();
      tester.widget<CustomPaint>(quillFinder).painter!.paint(canvas, box.size);
      final moves = canvas.invocations
          .map((record) => record.invocation)
          .where((call) => call.memberName == #translate)
          .toList();
      if (!visible) {
        expect(moves, isEmpty);
        return;
      }
      expect(moves, hasLength(1));
      final args = moves.single.positionalArguments;
      final tip = box.localToGlobal(Offset(args[0] as double, args[1] as double));
      final errorPx = (tip - expected).distance * tester.view.devicePixelRatio;
      expect(errorPx, lessThanOrEqualTo(1.0));
    }

    const text = 'Once upon a warm evening in the valley';
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ));
    await tester.pump();
    checkStorybookTip();

    // Middle edit & Urdu RTL check
    ctrl.selection = const TextSelection.collapsed(offset: 12);
    await tester.pump();
    checkStorybookTip();

    const urdu = 'آج کا دن بہت خوبصورت تھا';
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: urdu,
      selection: TextSelection.collapsed(offset: urdu.length),
    ));
    await tester.pump();
    checkStorybookTip();

    // Selection hides feather quill
    ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pump();
    expect(quillFinder, findsNothing);

    await _close(tester);
  });
}
