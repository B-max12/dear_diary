import 'package:dear_diary/core/routing/app_router.dart';
import 'package:dear_diary/core/routing/route_names.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('router defines all destinations for the local journal', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    final paths = _collectPaths(router.configuration.routes);

    expect(paths.toSet().intersection({'/login', '/register', '/reset-password'}), isEmpty);
    expect(
      paths,
      containsAll([
        RouteNames.splash,
        RouteNames.today,
        RouteNames.calendar,
        RouteNames.diary,
        RouteNames.photos,
        RouteNames.audio,
        RouteNames.statistics,
        RouteNames.routine,
        RouteNames.reflection,
        RouteNames.ai,
        RouteNames.letters,
        RouteNames.settings,
      ]),
    );
  });

  test('initial location is splash', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    final currentUri = router.routerDelegate.currentConfiguration.uri.toString();
    final effectivePath = currentUri.isEmpty ? '/' : currentUri;
    expect(
      effectivePath,
      RouteNames.splash,
    );
  });
}

List<String> _collectPaths(List<RouteBase> routes) {
  final paths = <String>[];
  for (final route in routes) {
    if (route is GoRoute) {
      paths.add(route.path);
    } else if (route is ShellRoute) {
      paths.addAll(_collectPaths(route.routes));
    }
  }
  return paths;
}
