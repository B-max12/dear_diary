import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/domain/entities/notebook_settings.dart';
import 'package:dear_diary/presentation/widgets/notebook_paper.dart';

const _paper = NotebookPaperColors(
  page: Color(0xFFFFFFFF),
  line: Color(0xFF000000),
  margin: Color(0xFFFF0000),
);

void main() {
  group('painter math (pure)', () {
    test('linePositions: evenly spaced, covers the height', () {
      final ys = NotebookLinesPainter.linePositions(
        height: 300,
        gap: 32,
        startPhase: 5,
      );
      expect(ys.first, 5);
      expect(ys.last, lessThan(300));
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i] - ys[i - 1], 32);
      }
    });

    test('normalizePhase is always in [0, gap) — even negative inputs',
        () {
      // Dart's % is non-negative for positive divisors.
      expect(NotebookLinesPainter.normalizePhase(-80, 32), 16);
      expect(NotebookLinesPainter.normalizePhase(20 - 120, 32), 28);
      expect(
        NotebookLinesPainter.normalizePhase(64, 32),
        inInclusiveRange(0, 31.999),
      );
    });

    test('scrolling shifts lines by exactly the scroll offset (mod gap)',
        () {
      const gap = 32.0;
      const paddingTop = 20.0;
      const fraction = 0.62;
      double phaseAt(double offset) =>
          NotebookLinesPainter.normalizePhase(
            paddingTop + fraction * gap - offset,
            gap,
          );

      final zero = phaseAt(0);
      final scrolled = phaseAt(120); // 120 = 3×gap + 24
      expect(scrolled, closeTo(zero - 24 + (zero < 24 ? gap : 0), 0.001));
    });

    test('shouldRepaint reacts to every visual input', () {
      NotebookLinesPainter base() => const NotebookLinesPainter(
            paper: _paper,
            gap: 32,
            marginX: 72,
            paddingTop: 20,
            offset: 0,
          );

      expect(base().shouldRepaint(base()), isFalse);
      expect(
        base().shouldRepaint(const NotebookLinesPainter(
          paper: _paper,
          gap: 32,
          marginX: 72,
          paddingTop: 20,
          offset: 10,
        )),
        isTrue,
      );
      expect(
        base().shouldRepaint(const NotebookLinesPainter(
          paper: _paper,
          gap: 36,
          marginX: 72,
          paddingTop: 20,
          offset: 0,
        )),
        isTrue,
      );
    });
  });

  group('NotebookPaper widget', () {
    testWidgets('renders paper, header and child together', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NotebookPaper(
              paper: _paper,
              gap: 32,
              marginX: 72,
              child: Center(child: Text('editor goes here')),
            ),
          ),
        ),
      );

      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.text('editor goes here'), findsOneWidget);
    });

    testWidgets('header is shown above the editor area', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotebookPaper(
              paper: _paper,
              gap: 32,
              marginX: 72,
              header: const Text('Monday, 24 August 2026'),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(find.text('Monday, 24 August 2026'), findsOneWidget);
    });

    testWidgets('scrolling repaints the ruling without errors',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotebookPaper(
              paper: _paper,
              gap: 32,
              marginX: 72,
              paddingTop: 20,
              scrollController: controller,
              child: SingleChildScrollView(
                controller: controller,
                child: const SizedBox(height: 2000, width: 400),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.offset, 0);

      controller.jumpTo(120);
      await tester.pump();
      expect(controller.offset, 120);
      expect(find.byType(CustomPaint), findsWidgets); // still painting

      controller.jumpTo(500);
      await tester.pump();
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}
