import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/security_providers.dart';
import '../../widgets/pattern_lock_widget.dart';

/// The Lock Screen shown on launch or resume from background when App Lock is active (spec §71).
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  AppLockType _lockType = AppLockService.cachedLockType;
  bool _canBiometrics = false;
  bool _biometricEnabled = false;

  String _enteredPin = '';
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  final GlobalKey<PatternLockWidgetState> _patternKey = GlobalKey<PatternLockWidgetState>();

  String? _errorMessage;
  int _lockoutRemaining = 0;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    _initLockState();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _initLockState() async {
    await _checkLockout();
    final type = await AppLockService.getLockType();
    final bioEnabled = await AppLockService.isBiometricEnabled();
    final canBio = await AppLockService.canCheckBiometrics();

    if (mounted) {
      setState(() {
        _lockType = type;
        _biometricEnabled = bioEnabled;
        _canBiometrics = canBio;
      });

      if (bioEnabled && canBio && _lockoutRemaining == 0) {
        // Automatically prompt biometric unlock once initialized
        _tryBiometricUnlock();
      }
    }
  }

  Future<void> _tryBiometricUnlock() async {
    if (_lockoutRemaining > 0) return;
    final authenticated = await AppLockService.authenticateBiometric();
    if (authenticated && mounted) {
      AppLockService.markUnlocked();
      ref.read(appLockStateProvider.notifier).state = false;
      context.go(RouteNames.today);
    }
  }

  Future<void> _checkLockout() async {
    final remaining = await AppLockService.lockoutSecondsRemaining();
    if (remaining > 0 && mounted) {
      setState(() {
        _lockoutRemaining = remaining;
        _errorMessage = 'Too many attempts. Try again in ${remaining}s.';
      });
      _startCountdown();
    }
  }

  void _startCountdown() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockoutRemaining <= 1) {
        timer.cancel();
        setState(() {
          _lockoutRemaining = 0;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _lockoutRemaining--;
          _errorMessage =
              'Too many attempts. Try again in ${_lockoutRemaining}s.';
        });
      }
    });
  }

  void _onDigitPressed(int digit) {
    if (_lockoutRemaining > 0) return;
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += digit.toString();
        _errorMessage = null;
      });
      if (_enteredPin.length == 4) {
        _verifySecret(_enteredPin);
      }
    }
  }

  void _onDeletePressed() {
    if (_lockoutRemaining > 0) return;
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMessage = null;
      });
    }
  }

  Future<void> _verifySecret(String secret) async {
    final correct = await AppLockService.verifySecret(secret);
    if (!mounted) return;

    if (correct) {
      AppLockService.markUnlocked();
      ref.read(appLockStateProvider.notifier).state = false;
      context.go(RouteNames.today);
    } else {
      final remaining = await AppLockService.lockoutSecondsRemaining();
      setState(() {
        _enteredPin = '';
        _passwordController.clear();
        _patternKey.currentState?.clear();
        if (remaining > 0) {
          _lockoutRemaining = remaining;
          _errorMessage =
              'Too many attempts. Try again in ${remaining}s.';
          _startCountdown();
        } else {
          _errorMessage = switch (_lockType) {
            AppLockType.pin => 'Incorrect PIN. Try again.',
            AppLockType.password => 'Incorrect Password. Try again.',
            AppLockType.pattern => 'Incorrect Pattern. Try again.',
          };
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final titleSubtitle = switch (_lockType) {
      AppLockType.pin => ('Dear Diary', 'Enter your 4-digit PIN'),
      AppLockType.password => ('Dear Diary', 'Enter your word / password'),
      AppLockType.pattern => ('Dear Diary', 'Draw your unlock pattern'),
    };

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              Icon(
                Icons.lock_outline,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                titleSubtitle.$1,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'serif',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                titleSubtitle.$2,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),

              // Lock input area
              if (_lockType == AppLockType.pin) ...[
                // PIN dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final isFilled = index < _enteredPin.length;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isFilled
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest,
                        border: Border.all(
                          color: isFilled
                              ? theme.colorScheme.primary
                              : theme.dividerColor,
                          width: 1.5,
                        ),
                      ),
                    );
                  }),
                ),
              ] else if (_lockType == AppLockType.password) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    enabled: _lockoutRemaining == 0,
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        _verifySecret(val.trim());
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.key_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _lockoutRemaining > 0
                      ? null
                      : () {
                          final pass = _passwordController.text.trim();
                          if (pass.isNotEmpty) {
                            _verifySecret(pass);
                          }
                        },
                  icon: const Icon(Icons.lock_open),
                  label: const Text('Unlock'),
                ),
              ] else if (_lockType == AppLockType.pattern) ...[
                Center(
                  child: PatternLockWidget(
                    key: _patternKey,
                    dimension: 260,
                    onPatternComplete: (points) {
                      if (_lockoutRemaining == 0 && points.isNotEmpty) {
                        _verifySecret(points.join(','));
                      }
                    },
                  ),
                ),
              ],

              const SizedBox(height: 12),
              SizedBox(
                height: 24,
                child: _errorMessage != null
                    ? Text(
                        _errorMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : null,
              ),

              // PIN Number Pad if PIN mode
              if (_lockType == AppLockType.pin) ...[
                const SizedBox(height: 10),
                _buildNumberPad(theme),
              ],

              // Biometric Unlock button if available
              if (_biometricEnabled && _canBiometrics) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _lockoutRemaining > 0 ? null : _tryBiometricUnlock,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Unlock with Biometrics'),
                ),
              ],

              const SizedBox(height: 16),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumberPad(ThemeData theme) {
    const keys = [
      [1, 2, 3],
      [4, 5, 6],
      [7, 8, 9],
      [-1, 0, -2],
    ];

    return Column(
      children: [
        for (final row in keys)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final key in row) _buildKey(key, theme),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildKey(int key, ThemeData theme) {
    if (key == -1) {
      return _KeyButton(
        onPressed: _enteredPin.isNotEmpty ? _onDeletePressed : null,
        theme: theme,
        child: const Icon(Icons.backspace_outlined, size: 22),
      );
    }
    if (key == -2) {
      return _KeyButton(
        onPressed: _enteredPin.length == 4 ? () => _verifySecret(_enteredPin) : null,
        theme: theme,
        child: const Icon(Icons.check, size: 24),
      );
    }
    return _KeyButton(
      onPressed: () => _onDigitPressed(key),
      theme: theme,
      child: Text(
        '$key',
        style: theme.textTheme.headlineSmall?.copyWith(
          fontFamily: 'serif',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.onPressed,
    required this.child,
    required this.theme,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.colorScheme.surface,
            border: Border.all(color: theme.dividerColor),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}
