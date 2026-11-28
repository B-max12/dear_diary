import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../providers/e2ee_providers.dart';

class E2EEBackupScreen extends ConsumerStatefulWidget {
  const E2EEBackupScreen({super.key});

  @override
  ConsumerState<E2EEBackupScreen> createState() => _E2EEBackupScreenState();
}

class _E2EEBackupScreenState extends ConsumerState<E2EEBackupScreen> {
  bool _isGeneratingBackup = false;
  String? _lastGeneratedVault;

  final _restoreVaultController = TextEditingController();
  final _restoreMnemonicController = TextEditingController();
  String? _restoreResult;

  @override
  void dispose() {
    _restoreVaultController.dispose();
    _restoreMnemonicController.dispose();
    super.dispose();
  }

  Future<void> _createBackup() async {
    setState(() => _isGeneratingBackup = true);
    final mnemonic = ref.read(e2eeMnemonicProvider);

    try {
      final vault = await ref
          .read(e2eeBackupManagerProvider)
          .createEncryptedBackup(mnemonic);
      setState(() {
        _lastGeneratedVault = vault;
        _isGeneratingBackup = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E2EE Vault created! Copy and store it safely.'),
          ),
        );
      }
    } catch (e) {
      setState(() => _isGeneratingBackup = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup creation failed. Please try again.')),
        );
      }
    }
  }

  Future<void> _verifyBackup() async {
    final rawVault = _restoreVaultController.text.trim();
    final mnemonic = _restoreMnemonicController.text.trim();

    if (rawVault.isEmpty || mnemonic.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both vault data and mnemonic.')),
      );
      return;
    }

    try {
      final count = await ref
          .read(e2eeBackupManagerProvider)
          .verifyAndInspectBackup(rawVault, mnemonic);
      setState(() {
        _restoreResult = '✅ Verified! Vault contains $count authentic entries.';
      });
    } catch (e) {
      setState(() {
        _restoreResult = '❌ Verification failed: Invalid phrase or corrupted vault.';
      });
    }
  }

  Future<void> _restoreToDiary() async {
    final rawVault = _restoreVaultController.text.trim();
    final mnemonic = _restoreMnemonicController.text.trim();

    if (rawVault.isEmpty || mnemonic.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both vault data and 12-word phrase.'),
        ),
      );
      return;
    }

    try {
      final result = await ref
          .read(e2eeBackupManagerProvider)
          .restoreBackupToDiary(rawVault, mnemonic);
      setState(() {
        _restoreResult = '✅ Restored! ${result.summary}';
      });
    } catch (e) {
      setState(() {
        _restoreResult =
            '❌ Restore failed: Invalid recovery phrase or corrupted vault.';
      });
    }
  }

  Future<void> _loadVaultFile() async {
    final picked = await FilePicker.pickFiles(type: FileType.any);
    final path = picked.firstOrNull?.path;
    if (path == null) return;
    final content = await File(path).readAsString();
    setState(() {
      _restoreVaultController.text = content.trim();
    });
  }

  @override
  Widget build(BuildContext context) {
    final mnemonic = ref.watch(e2eeMnemonicProvider);
    final words = mnemonic.split(' ');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('End-to-End Encryption'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Security Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Text('🔐 ', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Encrypted journal export',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'This vault protects your exported entries, gratitude notes and map pins with your recovery phrase. Keep the phrase separately.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // BIP-39 12-Word Mnemonic Phrase
          Text(
            'Your 12-Word Recovery Phrase',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Write down these 12 words in order. This phrase is the master key to decrypt your vault.',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(words.length, (i) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? Colors.white12 : Colors.black12,
                    ),
                  ),
                  child: Text(
                    '${i + 1}. ${words[i]}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: mnemonic));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Recovery phrase copied to clipboard!')),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy Phrase'),
              ),
              const SizedBox(width: 10),
              TextButton.icon(
                onPressed: () {
                  ref.read(e2eeMnemonicProvider.notifier).generateNew();
                },
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('New Phrase'),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // Create Encrypted Backup Section
          Text(
            'Export Encrypted Vault',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _isGeneratingBackup ? null : _createBackup,
            icon: _isGeneratingBackup
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.enhanced_encryption),
            label: const Text('Generate Encrypted .diary.vault'),
          ),

          if (_lastGeneratedVault != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.grey[100],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Vault Payload (Encrypted & HMAC Tagged):',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_lastGeneratedVault!.substring(0, 120)}... (${_lastGeneratedVault!.length} bytes)',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: _lastGeneratedVault!),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Vault copied to clipboard!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy JSON'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final path = await ref
                                .read(e2eeBackupManagerProvider)
                                .saveVaultToFile(_lastGeneratedVault!);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Saved to $path')),
                              );
                            }
                          },
                          icon: const Icon(Icons.save_alt, size: 16),
                          label: const Text('Save File'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 20),

          // Restore / Verify Section
          Text(
            'Verify or Restore Vault',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Test your mnemonic against an encrypted vault payload to verify integrity.',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _restoreMnemonicController,
            decoration: const InputDecoration(
              labelText: '12-Word Mnemonic Phrase',
              hintText: 'word1 word2 ... word12',
              prefixIcon: Icon(Icons.key),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _restoreVaultController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Encrypted Vault JSON',
              hintText: 'Paste DDVAULT1 JSON content here...',
              prefixIcon: Icon(Icons.file_present),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loadVaultFile,
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: const Text('Load File'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _verifyBackup,
                  icon: const Icon(Icons.verified_user, size: 18),
                  label: const Text('Verify'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _restoreToDiary,
            icon: const Icon(Icons.restore_page_outlined),
            label: const Text('Restore & Import Vault into Diary'),
          ),

          if (_restoreResult != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _restoreResult!.startsWith('✅')
                    ? Colors.green.withValues(alpha: 0.12)
                    : Colors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _restoreResult!,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _restoreResult!.startsWith('✅')
                      ? Colors.green[800]
                      : Colors.red[800],
                ),
              ),
            ),
          ],

          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
