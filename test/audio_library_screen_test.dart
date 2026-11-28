import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/screens/audio/audio_library_screen.dart';

import 'helpers/app_overrides.dart';

void main() {
  testWidgets('empty library shows a friendly empty state', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AudioLibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No voice notes recorded yet'), findsOneWidget);
  });

  testWidgets('voice notes appear as list items and open the sheet',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final tempFile = File('${o.mediaDirectory.path}/test_source.m4a');
    tempFile.writeAsBytesSync([0, 1, 2, 3]);

    final entry = await container
        .read(diaryRepositoryProvider)
        .create(entryDate: DateTime(2026, 8, 24), title: 'A day out');
    final media = await container.read(mediaRepositoryProvider).createAudio(
          entryId: entry.id,
          sourcePath: tempFile.path,
          durationSeconds: 84, // 01:24
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AudioLibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Voice Note — 01:24'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('audio-tile-${media.id}')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Delete voice note'), findsOneWidget);
    expect(find.textContaining('View in Diary'), findsOneWidget);

    // Close sheet and pump enough fake time for Riverpod/Drift autoDispose timers to fire
    Navigator.of(tester.element(find.byTooltip('Delete voice note'))).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
}
