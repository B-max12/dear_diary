import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/today/today_screen.dart';

import 'helpers/app_overrides.dart';

void main() {
  testWidgets('shows greeting and empty state without home mood strip', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: TodayScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Good'), findsOneWidget);
    expect(find.textContaining('Aisha'), findsOneWidget);
    expect(find.textContaining('No memories yet'), findsOneWidget);
    // Mood strip removed from Home screen (mood is only inside entry)
    expect(find.textContaining('HOW ARE YOU FEELING?'), findsNothing);
    expect(find.textContaining('Happy'), findsNothing);
  });

  testWidgets("shows today's entries as they are created", (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: TodayScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await container.read(diaryRepositoryProvider).create(
          entryDate: DateTime.now(),
          title: 'Morning Thoughts',
          content: 'A beautiful beginning.',
        );
    await tester.pumpAndSettle();

    expect(find.text('Morning Thoughts'), findsOneWidget);
    expect(find.text('A beautiful beginning.'), findsOneWidget);
  });
}
