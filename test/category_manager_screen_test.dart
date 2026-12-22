import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/providers/lookup_providers.dart';
import 'package:dear_diary/presentation/screens/categories/category_manager_screen.dart';

import 'helpers/app_overrides.dart';

void main() {
  testWidgets('defaults are listed and immutable (no edit/delete actions)',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CategoryManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Default'), findsWidgets);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('creates a custom category through the dialog', (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CategoryManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Fitness');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Fitness'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('duplicate name shows an inline error and keeps the dialog open',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CategoryManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'personal');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.textContaining('already exists'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget); // dialog still open
  });

  testWidgets('deleting a custom category removes it from the list',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await container
        .read(lookupRepositoryProvider)
        .createCategory(name: 'Fitness');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CategoryManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Fitness'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.textContaining('no longer be available'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Fitness'), findsNothing);
  });

  testWidgets('moods tab lists defaults and creates a custom mood',
      (tester) async {
    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CategoryManagerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Moods'));
    await tester.pumpAndSettle();

    expect(find.text('Happy'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Motivated');
    await tester.tap(find.bySemanticsLabel('💪'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Motivated'), findsOneWidget);
  });
}
