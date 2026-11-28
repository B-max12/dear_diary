import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/screens/photos/photo_album_screen.dart';

import 'helpers/app_overrides.dart';

Uint8List _jpegBytes() {
  final image = img.Image(width: 40, height: 30);
  img.fill(image, color: img.ColorRgb8(90, 120, 170));
  return img.encodeJpg(image);
}

void main() {
  testWidgets('empty album shows a friendly empty state', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PhotoAlbumScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No memories captured yet'), findsOneWidget);
  });

  testWidgets('photos appear as tiles and open the viewer', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final entry = await container
        .read(diaryRepositoryProvider)
        .create(entryDate: DateTime(2026, 8, 24), title: 'A day out');
    final media = await container.read(mediaRepositoryProvider).createPhoto(
          entryId: entry.id,
          originalBytes: _jpegBytes(),
          caption: 'The lake',
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PhotoAlbumScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('photo-tile-${media.id}')));
    await tester.pumpAndSettle();

    // Viewer opened with caption + entry link (spec §23, §24).
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.text('The lake'), findsOneWidget);
    expect(find.text('View in Diary'), findsOneWidget);
    expect(find.textContaining('A day out'), findsOneWidget);
  });
}
