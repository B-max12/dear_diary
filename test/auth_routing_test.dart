import 'package:dear_diary/core/routing/app_router.dart';
import 'package:dear_diary/core/routing/route_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('journal opens directly and respects the optional device lock', () {
    expect(evaluateRedirect(RouteNames.today, isLocked: false), isNull);
    expect(evaluateRedirect(RouteNames.today, isLocked: true), RouteNames.lock);
    expect(evaluateRedirect(RouteNames.lock, isLocked: false), RouteNames.today);
  });
}
