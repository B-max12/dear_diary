import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/startup/app_bootstrap.dart';
import '../../services/reminders/reminder_service.dart';
import '../../services/security/app_lock_service.dart';
import 'security_providers.dart';

/// Runs (and can re-run on retry) all startup initialization.
/// Non-autoDispose so that sessionProvider can safely depend on it
/// without the bootstrap re-running.
final FutureProvider<AppStartupState> bootstrapProvider =
    FutureProvider<AppStartupState>((ref) async {
  final state = await AppBootstrap.initialize();
  try {
    final lockEnabled = await AppLockService.isEnabled();
    if (lockEnabled) {
      ref.read(appLockStateProvider.notifier).state = true;
    }
  } catch (_) {}
  // Initialize reminders in the background so offline startup is instant.
  unawaited(ReminderService.instance.init().catchError((_) {}));
  return state;
});
