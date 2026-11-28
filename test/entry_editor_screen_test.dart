import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/diary/entry_editor_screen.dart';
import 'package:dear_diary/presentation/widgets/rich_editor_field.dart';
import 'package:dear_diary/presentation/widgets/rich_text_toolbar.dart';

import 'helpers/app_overrides.dart';

const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
  FlutterQuillLocalizations.delegate,
];

void main() {
  testWidgets('new entry shows title field, rich editor and toolbar',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: _delegates,
          home: EntryEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsWidgets); // Title field and lookups
    expect(find.byType(RichEditorField), findsOneWidget);
    expect(find.byType(RichTextToolbar), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'My First Entry');

    // Default autosave debounce is 2s.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final entries = await container.read(diaryRepositoryProvider).getAll();
    expect(entries, hasLength(1));
    expect(entries.single.title, 'My First Entry');
  });

  testWidgets('loads an existing entry into title and rich editor',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final repo = container.read(diaryRepositoryProvider);
    final entry = await repo.create(
      entryDate: DateTime(2026, 8, 24),
      title: 'Original Title',
      content: 'Original content',
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: _delegates,
          home: EntryEditorScreen(entryId: entry.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Original Title'), findsOneWidget);
    expect(find.byType(RichEditorField), findsOneWidget);

    // Update title
    await tester.enterText(find.byType(TextField).first, 'Updated Title');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final updated = await repo.getById(entry.id);
    expect(updated!.title, 'Updated Title');
  });

  testWidgets('delete button soft-deletes the entry', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final repo = container.read(diaryRepositoryProvider);
    final entry = await repo.create(
      entryDate: DateTime(2026, 8, 24),
      title: 'Doomed Entry',
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: _delegates,
          home: EntryEditorScreen(entryId: entry.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete')); // confirm dialog
    await tester.pumpAndSettle();

    expect(await repo.getById(entry.id), isNull);
  });

  testWidgets('notebook style button opens the settings sheet', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: _delegates,
          home: EntryEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notebook style'));
    await tester.pumpAndSettle();

    expect(find.text('Notebook Style'), findsOneWidget);
    expect(find.text('Paper'), findsOneWidget);
    expect(find.text('Writing Ink'), findsOneWidget);

    Navigator.of(tester.element(find.text('Notebook Style'))).pop();
    await tester.pumpAndSettle();
  });

  testWidgets('editor toolbar offers photo attach and both audio sources',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: _delegates,
          home: EntryEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Attach Media (Photo, Voice, Video, Document)'), findsOneWidget);
    expect(find.byTooltip('Attach Media (Photo, Voice, Video, Document)'), findsOneWidget);

    await tester.tap(find.byTooltip('Attach Media (Photo, Voice, Video, Document)'));
    await tester.pumpAndSettle();
    expect(find.text('Record Voice'), findsOneWidget);
    expect(find.text('Upload Audio'), findsOneWidget);
  });
}
