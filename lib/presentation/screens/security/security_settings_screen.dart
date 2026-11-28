import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../services/security/app_lock_service.dart';
import '../../widgets/pattern_lock_widget.dart';

/// Screen for managing App Lock (PIN, Password, Pattern, Biometrics),
/// Inline Lock password, and viewing privacy guarantees.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  bool _isLoading = true;
  bool _isLockEnabled = false;
  AppLockType _currentLockType = AppLockType.pin;
  bool _biometricEnabled = false;
  bool _hasBiometrics = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final enabled = await AppLockService.isEnabled();
    final lockType = await AppLockService.getLockType();
    final bioEnabled = await AppLockService.isBiometricEnabled();
    final canBio = await AppLockService.canCheckBiometrics();

    if (mounted) {
      setState(() {
        _isLockEnabled = enabled;
        _currentLockType = lockType;
        _biometricEnabled = bioEnabled;
        _hasBiometrics = canBio;
        _isLoading = false;
      });
    }
  }

  // ── 1. Set PIN Dialog ───────────────────────────────────────

  Future<void> _showSetPinDialog() async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Set 4-Digit PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Enter PIN',
                  hintText: '4 digits',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm PIN',
                  hintText: 'Re-enter 4 digits',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();

                if (pin.length != 4 || int.tryParse(pin) == null) {
                  setDialogState(() {
                    error = 'PIN must be exactly 4 digits.';
                  });
                  return;
                }
                if (pin != confirm) {
                  setDialogState(() {
                    error = 'PINs do not match.';
                  });
                  return;
                }

                await AppLockService.setSecret(pin, type: AppLockType.pin);
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                await _loadState();
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('PIN Lock enabled.')),
                  );
                }
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
  }

  // ── 2. Set Password / Word Lock Dialog ─────────────────────

  Future<void> _showSetPasswordDialog() async {
    final passController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Set Alphabet / Word Lock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: passController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Enter Word / Password',
                  hintText: 'Letters or words',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                  hintText: 'Re-enter word / password',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final pass = passController.text.trim();
                final confirm = confirmController.text.trim();

                if (pass.isEmpty) {
                  setDialogState(() {
                    error = 'Password cannot be empty.';
                  });
                  return;
                }
                if (pass != confirm) {
                  setDialogState(() {
                    error = 'Passwords do not match.';
                  });
                  return;
                }

                await AppLockService.setSecret(pass, type: AppLockType.password);
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                await _loadState();
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('Word Lock enabled.')),
                  );
                }
              },
              child: const Text('Save Password'),
            ),
          ],
        ),
      ),
    );
  }

  // ── 3. Set Pattern Lock Dialog ─────────────────────────────

  Future<void> _showSetPatternDialog() async {
    List<int>? firstPattern;
    String statusMessage = 'Draw your pattern by connecting dots (at least 4)';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          return AlertDialog(
            title: const Text('Set Pattern Lock'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  statusMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: PatternLockWidget(
                    dimension: 240,
                    onPatternComplete: (points) {
                      if (firstPattern == null) {
                        if (points.length < 4) {
                          setDialogState(() {
                            statusMessage = 'Connect at least 4 dots. Try again.';
                          });
                          return;
                        }
                        setDialogState(() {
                          firstPattern = points;
                          statusMessage = 'Draw the pattern again to confirm';
                        });
                      } else {
                        // Confirm pattern
                        final matches = points.length == firstPattern!.length &&
                            Iterable.generate(points.length).every((i) => points[i] == firstPattern![i]);

                        if (matches) {
                          final patternStr = points.join(',');
                          AppLockService.setSecret(patternStr, type: AppLockType.pattern);
                          Navigator.pop(dialogContext);
                          _loadState();
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(content: Text('Pattern Lock enabled.')),
                          );
                        } else {
                          setDialogState(() {
                            firstPattern = null;
                            statusMessage = 'Patterns did not match. Draw pattern again.';
                          });
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── 4. Change Inline Lock Password Dialog (Req 12) ─────────

  Future<void> _showChangeInlinePasswordDialog() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Inline Lock Password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Set a custom password or PIN to unlock secret inline text in your diary entries.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current Lock Secret / PIN',
                    hintText: 'Verify identity',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Inline Password / PIN',
                    hintText: 'Your secret inline code',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm New Inline Password',
                    hintText: 'Re-enter to confirm',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final current = currentController.text.trim();
                final newPass = newController.text.trim();
                final confirm = confirmController.text.trim();

                final currentValid = await AppLockService.verifySecret(current) ||
                    await AppLockService.verifyInlinePassword(current);

                if (!currentValid) {
                  setDialogState(() {
                    error = 'Current password or PIN is incorrect.';
                  });
                  return;
                }

                if (newPass.isEmpty) {
                  setDialogState(() {
                    error = 'New password cannot be empty.';
                  });
                  return;
                }

                if (newPass != confirm) {
                  setDialogState(() {
                    error = 'New passwords do not match.';
                  });
                  return;
                }

                await AppLockService.setInlinePassword(newPass);
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('Inline lock password updated.')),
                  );
                }
              },
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Disable App Lock ───────────────────────────────────────

  Future<void> _disableAppLock() async {
    final secretController = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Disable App Lock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter your current PIN or password to disable App Lock:'),
              const SizedBox(height: 12),
              TextField(
                controller: secretController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current Secret',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final secret = secretController.text.trim();
                final valid = await AppLockService.verifySecret(secret);
                if (!valid) {
                  setDialogState(() {
                    error = 'Incorrect secret.';
                  });
                  return;
                }
                await AppLockService.removePin();
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                await _loadState();
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(content: Text('App Lock disabled.')),
                  );
                }
              },
              child: const Text('Disable'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Security & Privacy'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('App Lock', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: SwitchListTile(
                      secondary: Icon(
                        _isLockEnabled ? Icons.lock : Icons.lock_open,
                        color: _isLockEnabled
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: const Text('Enable App Lock'),
                      subtitle: Text(
                        _isLockEnabled
                            ? 'App Lock is active. Authentication required on resume.'
                            : 'Protect your diary from unauthorized physical access.',
                      ),
                      value: _isLockEnabled,
                      onChanged: (enabled) {
                        if (enabled) {
                          _showSetPinDialog();
                        } else {
                          _disableAppLock();
                        }
                      },
                    ),
                  ),

                  // ── Lock Method Selection (Req 9) ───────────────────
                  if (_isLockEnabled) ...[
                    const SizedBox(height: 16),
                    Text('Lock Authentication Method', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Card(
                      margin: EdgeInsets.zero,
                      child: RadioGroup<AppLockType>(
                        groupValue: _currentLockType,
                        onChanged: (val) {
                          if (val == AppLockType.pin) {
                            _showSetPinDialog();
                          } else if (val == AppLockType.password) {
                            _showSetPasswordDialog();
                          } else if (val == AppLockType.pattern) {
                            _showSetPatternDialog();
                          }
                        },
                        child: const Column(
                          children: [
                            RadioListTile<AppLockType>(
                              title: Text('4-Digit PIN'),
                              subtitle: Text('Classic numeric keypad'),
                              value: AppLockType.pin,
                            ),
                            Divider(height: 1),
                            RadioListTile<AppLockType>(
                              title: Text('Alphabet / Word Lock'),
                              subtitle: Text('Passphrase or word-based password'),
                              value: AppLockType.password,
                            ),
                            Divider(height: 1),
                            RadioListTile<AppLockType>(
                              title: Text('Pattern Lock'),
                              subtitle: Text('Android-style 3x3 dot grid pattern'),
                              value: AppLockType.pattern,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── System Biometrics ─────────────────────────────
                    if (_hasBiometrics) ...[
                      const SizedBox(height: 16),
                      Card(
                        margin: EdgeInsets.zero,
                        child: SwitchListTile(
                          secondary: const Icon(Icons.fingerprint),
                          title: const Text('System Biometric Unlock'),
                          subtitle: const Text(
                            'Use device fingerprint or face recognition for instant unlock',
                          ),
                          value: _biometricEnabled,
                          onChanged: (val) async {
                            await AppLockService.setBiometricEnabled(val);
                            setState(() => _biometricEnabled = val);
                          },
                        ),
                      ),
                    ],
                  ],

                  // ── Inline Lock Settings (Req 12) ───────────────────
                  const SizedBox(height: 24),
                  Text('Inline Content Lock', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.lock_clock_outlined),
                      title: const Text('Change Inline Lock Password'),
                      subtitle: const Text(
                        'Set or change the secret password for inline locked text',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showChangeInlinePasswordDialog,
                    ),
                  ),

                  // ── End-to-End Encryption & BIP-39 Backup ───────────
                  const SizedBox(height: 24),
                  Text('Zero-Knowledge E2EE Backup', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.enhanced_encryption_outlined),
                      title: const Text('BIP-39 Encrypted Cloud Backup'),
                      subtitle: const Text(
                        'Export or restore encrypted .diary.vault with 12-word mnemonic phrase',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(RouteNames.e2eeBackup),
                    ),
                  ),

                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),

                  Text('Privacy Guarantees',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ..._buildPrivacyGuarantees(theme),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildPrivacyGuarantees(ThemeData theme) {
    const guarantees = [
      (
        'Zero Knowledge at Rest',
        'Your diary entries are encrypted locally on your device. Only you possess the credentials to decrypt them.',
        Icons.key_outlined,
      ),
      (
        'Sacred Private Letters',
        'Private letters to God are end-to-end encrypted and completely excluded from search, statistics, and AI context.',
        Icons.mark_email_unread_outlined,
      ),
      (
        'Session-Only Inline Unlocks',
        'Unlocked inline content is only visible in memory during the viewing session and automatically relocks when closed.',
        Icons.lock_reset_outlined,
      ),
      (
        'Secure Hardware Storage',
        'Lock hashes use unique random salt + iterative HMAC-SHA512 stored in hardware keystore/keychain, never plain text.',
        Icons.memory_outlined,
      ),
    ];

    return guarantees
        .map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              child: ListTile(
                leading: Icon(g.$3, color: theme.colorScheme.primary),
                title: Text(g.$1,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                subtitle: Text(g.$2, style: theme.textTheme.bodySmall),
              ),
            ),
          ),
        )
        .toList();
  }
}
