import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/letter_category.dart';
import '../../../domain/entities/private_letter.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/letter_providers.dart';
import '../../providers/time_capsule_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/wax_seal_badge.dart';
import 'time_capsule_editor_screen.dart';
import 'time_capsule_reveal_screen.dart';

/// Private letters list (spec Task 17 & Task 62): vintage letter cards
/// guarded inside a confidential safe case requiring authentication.
class LetterListScreen extends ConsumerStatefulWidget {
  const LetterListScreen({super.key});

  @override
  ConsumerState<LetterListScreen> createState() => _LetterListScreenState();
}

class _LetterListScreenState extends ConsumerState<LetterListScreen> {
  bool _isUnlocked = false;
  bool _pinRequired = false;
  bool _checkingLock = true;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _checkLockStatus();
  }

  Future<void> _checkLockStatus() async {
    final enabled = await AppLockService.isEnabled();
    if (mounted) {
      setState(() {
        _pinRequired = enabled;
        _isUnlocked = !enabled;
        _checkingLock = false;
      });
      if (enabled) {
        _attemptBiometricUnlock();
      }
    }
  }

  Future<void> _attemptBiometricUnlock() async {
    final canBio = await AppLockService.canCheckBiometrics();
    if (canBio) {
      final bioSuccess = await AppLockService.authenticateBiometric(
        localizedReason: 'Authenticate with fingerprint to open Letter to God',
      );
      if (bioSuccess && mounted) {
        setState(() {
          _isUnlocked = true;
        });
      }
    }
  }

  Future<void> _promptUnlock() async {
    final canBio = await AppLockService.canCheckBiometrics();
    if (!mounted) return;
    final pinController = TextEditingController();
    var errorText = '';

    final unlocked = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, size: 22),
              SizedBox(width: 8),
              Text('Unlock Sacred Vault'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canBio) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.fingerprint, size: 24, color: Colors.teal),
                  label: const Text('Unlock with Fingerprint'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () async {
                    final bioSuccess = await AppLockService.authenticateBiometric(
                      localizedReason: 'Authenticate with fingerprint to open Letter to God',
                    );
                    if (bioSuccess && ctx.mounted) {
                      Navigator.of(dialogCtx).pop(true);
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('OR ENTER PIN', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              const Text('Enter your secret PIN / Password to open your private letters:'),
              const SizedBox(height: 14),
              TextField(
                controller: pinController,
                obscureText: true,
                autofocus: !canBio,
                decoration: InputDecoration(
                  hintText: 'PIN or Password',
                  prefixIcon: const Icon(Icons.key_outlined),
                  errorText: errorText.isNotEmpty ? errorText : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final valid = await AppLockService.verifySecret(pinController.text.trim());
                if (valid) {
                  if (ctx.mounted) Navigator.of(dialogCtx).pop(true);
                } else {
                  setDialogState(() {
                    errorText = 'Incorrect credentials';
                  });
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );

    if (unlocked == true && mounted) {
      setState(() {
        _isUnlocked = true;
      });
    }
  }

  void _relock() {
    setState(() {
      _isUnlocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingLock) {
      return const Scaffold(body: AppLoading());
    }

    final theme = Theme.of(context);

    if (!_isUnlocked) {
      return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Letters to God'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.lock_outline,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'The Sacred Safe',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontFamily: 'serif',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Your Letters to God are held in strict sacred confidence.\nThey are encrypted and stored solely on this device, completely excluded from cloud sync and AI.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                    height: 1.4,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _attemptBiometricUnlock,
                  icon: const Icon(Icons.fingerprint, size: 22),
                  label: const Text('Unlock with Fingerprint'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _promptUnlock,
                  icon: const Icon(Icons.key_outlined, size: 18),
                  label: const Text('Enter PIN or Password'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                    side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.6)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final letters = ref.watch(lettersProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 0,
              label: Text('Letters to God'),
              icon: Icon(Icons.favorite_outline, size: 16),
            ),
            ButtonSegment(
              value: 1,
              label: Text('Time Capsules'),
              icon: Icon(Icons.lock_clock, size: 16),
            ),
          ],
          selected: {_selectedTab},
          onSelectionChanged: (set) => setState(() => _selectedTab = set.first),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Letters',
            onPressed: () {
              ref.invalidate(lettersProvider);
              ref.invalidate(timeCapsulesProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Letters & capsules refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          if (_pinRequired)
            IconButton(
              icon: const Icon(Icons.lock_outline),
              tooltip: 'Lock Safe',
              onPressed: _relock,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_selectedTab == 0) {
            context.push(RouteNames.letterEditor);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const TimeCapsuleEditorScreen(),
              ),
            );
          }
        },
        icon: Icon(_selectedTab == 0 ? Icons.edit_outlined : Icons.lock_clock),
        label: Text(_selectedTab == 0 ? 'Write a Letter' : 'Seal Capsule'),
      ),
      body: SafeArea(
        child: _selectedTab == 0
            ? letters.when(
                loading: () => const AppLoading(),
                error: (_, __) => AppError(
                  message: "Couldn't load your letters.",
                  onRetry: () => ref.invalidate(lettersProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return const EmptyState(
                      icon: Icons.mark_email_unread_outlined,
                      message:
                          'No letters yet.\nSometimes the most important words\nare the ones written only for Him.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                    itemCount: list.length,
                    itemBuilder: (context, index) =>
                        _LetterCard(letter: list[index]),
                  );
                },
              )
            : _buildTimeCapsulesTab(ref),
      ),
    );
  }

  Widget _buildTimeCapsulesTab(WidgetRef ref) {
    final capsulesAsync = ref.watch(timeCapsulesProvider);

    return capsulesAsync.when(
      loading: () => const AppLoading(),
      error: (_, __) => const Center(child: Text('Could not load time capsules.')),
      data: (capsules) {
        if (capsules.isEmpty) {
          return const EmptyState(
            icon: Icons.lock_clock,
            message:
                'No time capsules sealed yet.\nWrite a letter to your future self and lock it with a vintage wax seal.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          itemCount: capsules.length,
          itemBuilder: (context, index) {
            final capsule = capsules[index];
            final isUnlocked = capsule.isUnlockable;
            final remaining = capsule.timeRemaining;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isUnlocked
                      ? const Color(0xFF6A8E7F)
                      : Color(capsule.sealColor).withValues(alpha: 0.4),
                  width: 1.2,
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: WaxSealBadge(
                  color: Color(capsule.sealColor),
                  initial: capsule.sealInitial,
                  isBroken: isUnlocked,
                  size: 42,
                ),
                title: Text(
                  capsule.title,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    isUnlocked
                        ? '✨ Ready to open! Sealed ${DateFormatters.entryHeader(capsule.createdAt)}'
                        : '🔒 Locked: ${remaining.inDays} days remaining (Unlocks ${DateFormatters.entryHeader(capsule.unlockDate)})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isUnlocked ? FontWeight.bold : FontWeight.normal,
                      color: isUnlocked ? const Color(0xFF6A8E7F) : Colors.grey,
                    ),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TimeCapsuleRevealScreen(capsule: capsule),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _LetterCard extends ConsumerWidget {
  const _LetterCard({required this.letter});

  final PrivateLetter letter;

  Future<void> _confirmPermanentDelete(BuildContext context, WidgetRef ref) async {
    // First confirmation.
    final first = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this letter?'),
        content: const Text(
            'This letter will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (first != true || !context.mounted) return;

    // Second confirmation (spec: double-confirm).
    final second = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete forever?'),
        content: const Text(
            'This is your last chance. The letter will be gone permanently.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep Letter')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete Forever')),
        ],
      ),
    );
    if (second != true || !context.mounted) return;

    try {
      await ref
          .read(privateLetterRepositoryProvider)
          .permanentlyDelete(letter.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the letter.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () =>
            context.push(RouteNames.letterEditorPath(letter.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.mark_email_unread_outlined,
                      size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      DiaryDateFormat.longDate(letter.date),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (LetterCategory.findById(letter.title) != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${LetterCategory.findById(letter.title)!.icon} ${LetterCategory.findById(letter.title)!.name}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'delete') {
                        _confirmPermanentDelete(context, ref);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'delete', child: Text('Delete Forever')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                letter.preview,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
