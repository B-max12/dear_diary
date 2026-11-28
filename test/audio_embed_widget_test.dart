import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/widgets/rich_editor_field.dart';
import 'package:dear_diary/presentation/widgets/rich_text_toolbar.dart';

import 'helpers/app_overrides.dart';

QuillController _controllerFor(List<dynamic> delta) {
  return QuillController(
    document: Document.fromJson(delta),
    selection: const TextSelection.collapsed(offset: 0),
  );
}

void main() {
  testWidgets('compact [🎙 VOICE NOTE] block renders with formatted duration',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final tempFile = File('${o.mediaDirectory.path}/test_source2.m4a');
    tempFile.writeAsBytesSync([0, 1, 2, 3]);

    final entry = await container
        .read(diaryRepositoryProvider)
        .create(entryDate: DateTime(2026, 8, 24));
    final media = await container.read(mediaRepositoryProvider).createAudio(
          entryId: entry.id,
          sourcePath: tempFile.path,
          durationSeconds: 84, // 01:24
        );

    final controller = _controllerFor([
      {'insert': {'dear-audio': media.id}},
      {'insert': '\n'},
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: RichEditorField(controller: controller)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('🎙 VOICE NOTE — 01:24'), findsOneWidget);
  });

  testWidgets('missing audio shows the REMOVED placeholder', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final controller = _controllerFor([
      {'insert': {'dear-audio': 'ghost-id'}},
      {'insert': '\n'},
    ]);
    addTearDown(controller.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: RichEditorField(controller: controller)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('REMOVED'), findsOneWidget);
  });

  testWidgets('toolbar offers audio recording button', (tester) async {
    final controller = _controllerFor([
      {'insert': '\n'},
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RichTextToolbar(
            controller: controller,
            onRecordAudio: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Attach Media (Photo, Voice, Video, Document)'), findsOneWidget);
  });
}
