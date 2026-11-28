import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/google_providers.dart';
import '../../widgets/google_sign_in_button.dart';
import '../../../services/google/google_auth_service.dart';


class GmailDigestScreen extends ConsumerStatefulWidget {
  const GmailDigestScreen({super.key});

  @override
  ConsumerState<GmailDigestScreen> createState() => _GmailDigestScreenState();
}

class _GmailDigestScreenState extends ConsumerState<GmailDigestScreen> {
  final _emailController = TextEditingController();
  final _subjectController = TextEditingController(text: '📔 Dear Diary Weekly Digest');
  final _bodyController = TextEditingController(
    text: 'Hello from Dear Diary!\n\nHere is a summary of your recent diary reflections and moments.\n\nKeep writing and cherishing your thoughts!',
  );
  bool _isSending = false;
  String? _status;

  @override
  void dispose() {
    _emailController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSignedInAsync = ref.watch(isGoogleSignedInProvider);
    final isSignedIn = isSignedInAsync.value ?? false;
    final authUser = ref.watch(googleAuthServiceProvider).currentUser;

    if (authUser != null && _emailController.text.isEmpty) {
      _emailController.text = authUser.email;
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Gmail Digest & Share'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF2B1B1E), const Color(0xFF1E1517)]
                    : [const Color(0xFFFCE8E6), const Color(0xFFFAD2CF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFEA4335).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEA4335).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.mail_rounded,
                    color: Color(0xFFEA4335),
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gmail Digest Dispatcher',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isSignedIn
                            ? 'Logged in as ${authUser?.email ?? ""}'
                            : 'Sign in to send diary backups & reflections via Gmail',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (!isSignedIn) ...[
            Center(
              child: GoogleSignInButton(
                label: 'Connect Gmail Account',
                onPressed: () async {
                  await ref.read(googleAuthServiceProvider).signIn(
                        scopes: GoogleAuthService.gmailScopes,
                      );
                  setState(() {});
                },
              ),
            ),
          ] else ...[
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Recipient Email',
                prefixIcon: Icon(Icons.alternate_email),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _subjectController,
              decoration: const InputDecoration(
                labelText: 'Subject',
                prefixIcon: Icon(Icons.subject),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bodyController,
              decoration: const InputDecoration(
                labelText: 'Message Body',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              maxLines: 6,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_isSending ? 'Sending...' : 'Send Digest via Gmail'),
              onPressed: _isSending ? null : _sendDigest,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: const Color(0xFFEA4335),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 16),
              Text(
                _status!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _status!.contains('success') ? Colors.green : Colors.red,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _sendDigest() async {
    final to = _emailController.text.trim();
    final subject = _subjectController.text.trim();
    final body = _bodyController.text.trim();

    if (to.isEmpty || subject.isEmpty || body.isEmpty) {
      setState(() => _status = 'Please fill out all fields.');
      return;
    }

    setState(() {
      _isSending = true;
      _status = null;
    });

    final gmailService = ref.read(gmailServiceProvider);
    final success = await gmailService.sendEmail(
      to: to,
      subject: subject,
      body: body,
    );

    if (mounted) {
      setState(() {
        _isSending = false;
        _status = success
            ? 'Digest sent successfully!'
            : 'Failed to send email. Check your Google credentials.';
      });
    }
  }
}
