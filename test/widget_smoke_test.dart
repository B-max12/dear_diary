import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/app.dart';
import 'package:dear_diary/presentation/providers/bootstrap_provider.dart';

import 'helpers/app_overrides.dart';

void main() {
  testWidgets('app boots with session and lands on Today', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final o = AppTestOverrides();
    addTearDown(o.dispose);

    final container = ProviderContainer(overrides: o.overrides);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DearDiaryApp(),
      ),
    );

    // Splash is visible first.
    expect(find.text('Dear Diary'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('Timeline'), findsWidgets);
  });

  testWidgets('startup failure shows error state with retry', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bootstrapProvider.overrideWith(
            (ref) async => throw Exception('database failed'),
          ),
        ],
        child: const DearDiaryApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Try Again'), findsOneWidget);
  });
}
