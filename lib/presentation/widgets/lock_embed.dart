import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../core/utils/letter_cipher.dart';
import '../../services/security/app_lock_service.dart';

/// Embed representing inline locked content within a diary entry (Task 34).
class DearLockEmbed extends Embeddable {
  const DearLockEmbed(this.encryptedContent) : super('dear-lock', encryptedContent);

  /// Encrypted content stored inside the embed node.
  final String encryptedContent;

  static const String embedKey = 'dear-lock';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DearLockEmbed &&
          runtimeType == other.runtimeType &&
          encryptedContent == other.encryptedContent;

  @override
  int get hashCode => encryptedContent.hashCode;

  @override
  String toString() => 'DearLockEmbed($encryptedContent)';
}

/// Renders a privacy-masked inline card for locked content.
/// Maintains session-only decryption state: does NOT mutate or delete the Quill delta!
class DearLockEmbedBuilder extends EmbedBuilder {
  DearLockEmbedBuilder({
    required this.controller,
    this.userId = 'user',
    this.gap = 20,
  });

  final QuillController controller;
  final String userId;
  final double gap;

  @override
  String get key => DearLockEmbed.embedKey;

  bool get wantsInline => true;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final value = embedContext.node.value;

    final encryptedData = value is DearLockEmbed
        ? value.encryptedContent
        : (value.data is String
            ? value.data as String
            : (value.data is Map
                ? (value.data as Map)['data']?.toString() ?? ''
                : ''));

    return InlineLockChip(
      encryptedData: encryptedData,
      userId: userId,
      gap: gap,
    );
  }
}

/// In-memory session decrypted chip widget with immediate re-lock capability.
class InlineLockChip extends StatefulWidget {
  const InlineLockChip({
    super.key,
    required this.encryptedData,
    required this.userId,
    this.gap = 20,
  });

  final String encryptedData;
  final String userId;
  final double gap;

  /// Global in-memory cache for session-unlocked embeds.
  /// Clearing this re-locks all inline items.
  static final Map<String, String> sessionDecryptedMap = {};

  static void clearSession() {
    sessionDecryptedMap.clear();
  }

  @override
  State<InlineLockChip> createState() => _InlineLockChipState();
}

class _InlineLockChipState extends State<InlineLockChip> {
  bool get _isUnlocked =>
      InlineLockChip.sessionDecryptedMap.containsKey(widget.encryptedData);

  String get _decryptedText =>
      InlineLockChip.sessionDecryptedMap[widget.encryptedData] ?? '';

  Future<void> _handleUnlock() async {
    final passController = TextEditingController();
    var errorText = '';
    final canBio = await AppLockService.canCheckBiometrics();
    if (!mounted) return;

    final unlocked = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_outline, size: 22),
              SizedBox(width: 8),
              Text('Unlock Content'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter your PIN/Password or verify fingerprint to reveal:',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passController,
                obscureText: true,
                autofocus: !canBio,
                onSubmitted: (val) async {
                  final valid = await AppLockService.verifyInlinePassword(val.trim());
                  if (valid) {
                    if (ctx.mounted) Navigator.of(dialogCtx).pop(true);
                  } else {
                    setDialogState(() {
                      errorText = 'Incorrect Password / PIN';
                    });
                  }
                },
                decoration: InputDecoration(
                  hintText: 'PIN or Password',
                  errorText: errorText.isNotEmpty ? errorText : null,
                ),
              ),
              if (canBio) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final authenticated = await AppLockService.authenticateBiometric(
                      localizedReason: 'Authenticate to unlock private note',
                    );
                    if (authenticated && ctx.mounted) {
                      Navigator.of(dialogCtx).pop(true);
                    }
                  },
                  icon: const Icon(Icons.fingerprint, size: 20),
                  label: const Text('Unlock with Fingerprint'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final valid =
                    await AppLockService.verifyInlinePassword(passController.text.trim());
                if (valid) {
                  if (ctx.mounted) Navigator.of(dialogCtx).pop(true);
                } else {
                  setDialogState(() {
                    errorText = 'Incorrect Password / PIN';
                  });
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );

    if (unlocked != true || !mounted) return;

    // Decrypt without deleting or modifying the Quill delta!
    final decrypted = LetterCipher.decrypt(widget.encryptedData, widget.userId) ??
        _fallbackDecrypt(widget.encryptedData);

    setState(() {
      InlineLockChip.sessionDecryptedMap[widget.encryptedData] = decrypted;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Content unlocked for this session.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _handleRelock() {
    setState(() {
      InlineLockChip.sessionDecryptedMap.remove(widget.encryptedData);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Content re-locked.'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  String _fallbackDecrypt(String data) {
    try {
      return utf8.decode(base64Decode(data));
    } catch (_) {
      return data;
    }
  }

  void _showFullDecryptedDialog(BuildContext context, String text) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lock_open_rounded, size: 20, color: Colors.teal),
            SizedBox(width: 8),
            Text('Unlocked Secret Note'),
          ],
        ),
        content: SelectableText(
          text,
          style: const TextStyle(fontSize: 15, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _handleRelock();
            },
            icon: const Icon(Icons.lock_outline, size: 16),
            label: const Text('Re-lock Now'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;

    if (_isUnlocked) {
      // Solid opaque card with high contrast so ruling lines don't show through
      final cardBg = isDark ? const Color(0xFF28231E) : const Color(0xFFFFFDF8);
      final inkColor = isDark ? const Color(0xFFFBF8F2) : const Color(0xFF1E140A);
      final borderColor = isDark ? const Color(0xFF8D735C) : const Color(0xFF8B5E3C);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 450),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: borderColor,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.1),
                blurRadius: 4,
                offset: const Offset(0, 1.5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_open_rounded,
                size: 15,
                color: isDark ? Colors.tealAccent : Colors.teal.shade700,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: GestureDetector(
                  onTap: () => _showFullDecryptedDialog(context, _decryptedText),
                  child: Text(
                    _decryptedText,
                    style: TextStyle(
                      color: inkColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: _handleRelock,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: isDark ? 0.25 : 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 12,
                        color: isDark ? const Color(0xFFE5D5C5) : primaryColor,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Lock',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isDark ? const Color(0xFFE5D5C5) : primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Locked chip
    final lockedBg = isDark ? const Color(0xFF332B25) : const Color(0xFFEFE8DA);
    final lockedBorder = isDark ? const Color(0xFF7A624E) : const Color(0xFF9E7B5C);
    final lockedTextColor = isDark ? const Color(0xFFE2D4C3) : const Color(0xFF5D4037);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: InkWell(
        onTap: _handleUnlock,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: lockedBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: lockedBorder,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_rounded,
                size: 13,
                color: lockedTextColor,
              ),
              const SizedBox(width: 6),
              Text(
                'Locked Content',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: lockedTextColor,
                  fontSize: 11,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.touch_app_outlined,
                size: 12,
                color: lockedTextColor.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}