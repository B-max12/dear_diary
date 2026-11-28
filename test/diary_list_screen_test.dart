import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/diary/diary_list_screen.dart';

import 'helpers/app_overrides.dart';

void main() {
  testWidgets('groups entries under date headers', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    final repo = container.read(diaryRepositoryProvider);
    await repo.create(
        entryDate: DateTime(2026, 8, 24), title: 'Morning Thoughts');
    await repo.create(
        entryDate: DateTime(2026, 8, 24), title: 'Late Night Thoughts');
    await repo.create(entryDate: DateTime(2026, 8, 25), title: 'Next Day');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DiaryListScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('24 August 2026'), findsOneWidget);
    expect(find.textContaining('25 August 2026'), findsOneWidget);
    expect(find.text('Morning Thoughts'), findsOneWidget);
    expect(find.text('Late Night Thoughts'), findsOneWidget);
    expect(find.text('Next Day'), findsOneWidget);
  });

  testWidgets('shows a friendly empty state', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: DiaryListScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Your diary is empty'), findsOneWidget);
    expect(find.text('Write Your First Entry'), findsOneWidget);
  });
}
