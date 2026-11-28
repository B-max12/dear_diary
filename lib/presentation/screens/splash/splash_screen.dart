import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/route_names.dart';
import '../../providers/bootstrap_provider.dart';
import '../../providers/security_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';

/// Launch screen: runs bootstrap + session restore, then enters the app.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final launch = ref.watch(appLaunchProvider);

    ref.listen<AsyncValue<void>>(appLaunchProvider, (previous, next) {
      if (next.hasValue) {
        final isLocked = ref.read(appLockStateProvider);
        if (isLocked) {
          context.go(RouteNames.lock);
        } else {
          context.go(RouteNames.today);
        }
      }
    });

    return Scaffold(
      body: SafeArea(
        child: launch.when(
          loading: () =>
              _body(context, child: const AppLoading(message: 'Opening your journal…')),
          error: (error, stackTrace) => _body(
            context,
            child: AppError(
              message: 'We could not start your journal on this device.\n'
                  'Your data is safe. Please try again.',
              onRetry: () {
                ref.invalidate(bootstrapProvider);
                ref.invalidate(sessionProvider);
                ref.invalidate(appLaunchProvider);
              },
            ),
          ),
          data: (_) =>
              _body(context, child: const AppLoading(message: 'Opening your journal…')),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, {required Widget child}) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const Spacer(flex: 3),
        Text(AppConstants.appName, style: theme.textTheme.displayLarge),
        const SizedBox(height: 8),
        Text('Your Vintage Journal', style: theme.textTheme.titleSmall),
        const Spacer(flex: 2),
        child,
        const Spacer(flex: 1),
      ],
    );
  }
}
