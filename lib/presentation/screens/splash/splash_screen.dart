import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/route_names.dart';
import '../../providers/bootstrap_provider.dart';
import '../../providers/customization_providers.dart';
import '../../providers/security_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';

/// Launch screen: runs bootstrap + session restore, then enters onboarding or the app.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final launch = ref.watch(appLaunchProvider);

    ref.listen<AsyncValue<void>>(appLaunchProvider, (previous, next) async {
      if (next.hasValue) {
        final isLocked = ref.read(appLockStateProvider);
        if (isLocked) {
          if (context.mounted) context.go(RouteNames.lock);
          return;
        }
        final completed =
            await AppCustomizationsNotifier.readOnboardingCompleted();
        final user = ref.read(sessionProvider).value;
        final hasExistingProfile = user != null &&
            user.displayName.trim().isNotEmpty &&
            user.displayName.trim() != 'My journal';
        if (!context.mounted) return;
        if (completed || hasExistingProfile) {
          context.go(RouteNames.today);
        } else {
          context.go(RouteNames.onboarding);
        }
      }
    });

    final onboardingDone =
        ref.watch(appCustomizationsProvider).onboardingCompleted;

    return Scaffold(
      backgroundColor: onboardingDone ? null : const Color(0xFFF5F4F0),
      body: SafeArea(
        child: launch.when(
          loading: () => _body(
            context,
            smokeWhite: !onboardingDone,
            child: const AppLoading(message: 'Opening your journal…'),
          ),
          error: (error, stackTrace) => _body(
            context,
            smokeWhite: !onboardingDone,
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
          data: (_) => _body(
            context,
            smokeWhite: !onboardingDone,
            child: const AppLoading(message: 'Opening your journal…'),
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context, {
    required Widget child,
    bool smokeWhite = false,
  }) {
    final theme = Theme.of(context);
    final titleColor = smokeWhite ? const Color(0xFF141414) : null;
    final subColor = smokeWhite ? const Color(0xFF52504B) : null;
    return Column(
      children: [
        const Spacer(flex: 3),
        Text(
          AppConstants.appName,
          style: theme.textTheme.displayLarge?.copyWith(color: titleColor),
        ),
        const SizedBox(height: 8),
        Text(
          'Your Vintage Journal',
          style: theme.textTheme.titleSmall?.copyWith(color: subColor),
        ),
        const Spacer(flex: 2),
        child,
        const Spacer(flex: 1),
      ],
    );
  }
}
