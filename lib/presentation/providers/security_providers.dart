import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/security/app_lock_service.dart';

/// Thin wrapper for the static AppLockService (Riverpod-friendly).
class AppLockWrapper {
  Future<void> setPin(String pin) => AppLockService.setPin(pin);
  Future<bool> verifyPin(String pin) => AppLockService.verifyPin(pin);
  Future<void> removePin() => AppLockService.removePin();
  Future<bool> isEnabled() => AppLockService.isEnabled();
  Future<int> lockoutSecondsRemaining() =>
      AppLockService.lockoutSecondsRemaining();
}

/// App lock service wrapper provider.
final Provider<AppLockWrapper> appLockServiceProvider =
    Provider<AppLockWrapper>((ref) => AppLockWrapper());

/// Whether the app is currently LOCKED (true = show lock screen).
final appLockStateProvider =
    NotifierProvider<AppLockStateController, bool>(AppLockStateController.new);

class AppLockStateController extends Notifier<bool> {
  @override
  bool build() => AppLockService.cachedIsEnabled;

  @override
  set state(bool value) => super.state = value;
}
