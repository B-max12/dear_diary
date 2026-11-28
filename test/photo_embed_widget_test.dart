import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/widgets/rich_editor_field.dart';
import 'package:dear_diary/presentation/widgets/rich_text_toolbar.dart';

import 'helpers/app_overrides.dart';

Uint8List _jpegBytes() {
  final image = img.Image(width: 40, height: 30);
  img.fill(image, color: img.ColorRgb8(90, 120, 170));
  return img.encodeJpg(image);
}

QuillController _controllerFor(List<dynamic> delta) {
  return QuillController(
    document: Document.fromJson(delta),
    selection: const TextSelection.collapsed(offset: 0),
  );
}

void main() {
  testWidgets('compact [📷 PHOTO] block renders with the thumbnail',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final entry = await container
        .read(diaryRepositoryProvider)
        .create(entryDate: DateTime(2026, 8, 24));
    final media = await container
        .read(mediaRepositoryProvider)
        .createPhoto(entryId: entry.id, originalBytes: _jpegBytes());

    final controller = _controllerFor([
      {'insert': {'dear-photo': media.id}},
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

    expect(find.textContaining('📷 PHOTO'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget); // the thumbnail
  });

  testWidgets('missing media shows the REMOVED placeholder', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final controller = _controllerFor([
      {'insert': {'dear-photo': 'ghost-id'}},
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

  testWidgets('toolbar photo button offers gallery and camera',
      (tester) async {
    final controller = _controllerFor([
      {'insert': '\n'},
    ]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RichTextToolbar(
            controller: controller,
            onPickPhoto: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Attach Media (Photo, Voice, Video, Document)'));
    await tester.pumpAndSettle();

    expect(find.text('Select from Gallery'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
  });
}
