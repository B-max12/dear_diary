import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'route_names.dart';

extension NavigationBackExtension on BuildContext {
  /// Safely pops the current screen if Navigator can pop,
  /// otherwise navigates to [fallbackRoute] (defaults to Home).
  void safePop([String fallbackRoute = RouteNames.today]) {
    if (Navigator.of(this).canPop()) {
      Navigator.of(this).pop();
    } else {
      go(fallbackRoute);
    }
  }
}

/// A reliable back button for AppBars that safely pops the navigation stack
/// or returns to the home screen if opened via shell routing.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color? color;
  final String fallbackRoute;

  const AppBackButton({
    super.key,
    this.onPressed,
    this.color,
    this.fallbackRoute = RouteNames.today,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.arrow_back, color: color),
      tooltip: 'Back',
      onPressed: onPressed ?? () => context.safePop(fallbackRoute),
    );
  }
}
