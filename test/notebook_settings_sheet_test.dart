import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/domain/entities/notebook_settings.dart';
import 'package:dear_diary/presentation/providers/notebook_providers.dart';
import 'package:dear_diary/presentation/widgets/notebook_settings_sheet.dart';

void main() {
  testWidgets('shows all paper, ink and size sections', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: NotebookSettingsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Paper'), findsOneWidget);
    expect(find.text('Classic'), findsOneWidget);
    expect(find.text('Dark Paper'), findsOneWidget);
    expect(find.text('Writing Ink'), findsOneWidget);
    expect(find.text('Dark Brown'), findsOneWidget);
    expect(find.text('Text Size'), findsOneWidget);
  });

  testWidgets('tapping a paper swatch updates the persisted setting',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: NotebookSettingsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cream'));
    await tester.pumpAndSettle();

    expect(
      container.read(notebookSettingsProvider).value?.paper,
      PaperChoice.cream,
    );
  });

  testWidgets('choosing Custom reveals the hex field', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: NotebookSettingsSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Custom paper'), findsNothing);
    await tester.tap(find.text('Custom').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Custom paper'), findsOneWidget);
  });
}
