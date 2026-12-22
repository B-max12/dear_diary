import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/presentation/screens/home/home_theme_dock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const en = ['Timeline', 'Calendar', 'Safina', 'More'];
  const ur = ['ٹائم لائن', 'کیلنڈر', 'میری بہت پیاری سفینہ', 'مزید'];
  const icons = [
    Icons.auto_stories_outlined,
    Icons.calendar_month_outlined,
    Icons.auto_awesome_outlined,
    Icons.grid_view_rounded,
  ];

  Widget scene(
    SanctuaryThemeId id,
    ValueChanged<int> choose, {
    bool rtl = false,
    int selected = 0,
    bool lite = false,
    bool reduced = false,
    bool night = false,
    double scale = 1,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(320, 640),
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(bottom: 24),
          viewPadding: const EdgeInsets.only(bottom: 24),
          disableAnimations: reduced,
        ),
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            bottomNavigationBar: HomeThemeDock(
              themeId: id,
              night: night,
              accent: const Color(0xff684dbb),
              settings: AppCustomizations(
                liquidGlassFloatingBars: true,
                liteMode: lite ? LiteModeSetting.manual : LiteModeSetting.off,
              ),
              selectedIndex: selected,
              items: [
                for (var i = 0; i < 4; i++)
                  (label: (rtl ? ur : en)[i], gif: null, icon: icons[i]),
              ],
              onTap: choose,
            ),
          ),
        ),
      ),
    );
  }

  Finder item(int index) => find.byKey(ValueKey('home_dock_$index'));

  for (final id in SanctuaryThemeId.values) {
    testWidgets('${id.name} keeps four targets above the gesture area',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final calls = <int>[];
      for (final rtl in [false, true]) {
        calls.clear();
        await tester.pumpWidget(scene(
          id, calls.add,
          selected: 2, rtl: rtl, lite: true, night: rtl, scale: rtl ? 2 : 1,
        ));
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        final x0 = tester.getCenter(item(0)).dx;
        final x3 = tester.getCenter(item(3)).dx;
        expect(rtl ? x0 > x3 : x0 < x3, isTrue);
        for (var i = 0; i < 4; i++) {
          final rect = tester.getRect(item(i));
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(rect.bottom, lessThanOrEqualTo(616));
          final semantics = tester.widget<Semantics>(item(i)).properties;
          expect(semantics.label, (rtl ? ur : en)[i]);
          expect(semantics.selected, i == 2);
          await tester.tap(item(i));
          await tester.pump();
        }
        expect(calls, [0, 1, 2, 3]);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('${id.name} follows rapid route changes and reduced motion',
        (tester) async {
      void noop(int value) {}
      await tester.pumpWidget(scene(id, noop));
      for (final i in [2, 1, 3, 0]) {
        await tester.pumpWidget(scene(id, noop, selected: i));
        await tester.pump(const Duration(milliseconds: 65));
        expect(tester.widget<Semantics>(item(i)).properties.selected, isTrue);
      }
      await tester.pumpAndSettle();
      await tester.pumpWidget(scene(
        id, noop, night: true, selected: 1, reduced: true,
      ));
      await tester.pumpAndSettle();
      final animations = tester.widgetList<TweenAnimationBuilder<double>>(
        find.descendant(
          of: find.byType(HomeThemeDock),
          matching: find.byType(TweenAnimationBuilder<double>),
        ),
      );
      expect(animations.length, greaterThanOrEqualTo(4));
      expect(animations.every((a) => a.duration == Duration.zero), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
