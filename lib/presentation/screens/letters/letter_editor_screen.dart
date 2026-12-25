import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../domain/entities/letter_category.dart';
import '../../../domain/entities/notebook_settings.dart';
import '../../../domain/entities/private_letter.dart';
import '../../providers/letter_providers.dart';
import '../../providers/notebook_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_loading.dart';
import '../../../services/security/stamp_service.dart';
import '../../widgets/wax_seal_stamp_badge.dart';

/// Private letter editor (spec §67): vintage handwritten-letter
/// experience. "Dear God" header + "Your Creation: [Name]" + date +
/// purpose category + freeform writing area.
class LetterEditorScreen extends ConsumerStatefulWidget {
  const LetterEditorScreen({super.key, this.letterId});

  /// Null → new letter; otherwise edit.
  final String? letterId;

  @override
  ConsumerState<LetterEditorScreen> createState() =>
      _LetterEditorScreenState();
}

class _LetterEditorScreenState extends ConsumerState<LetterEditorScreen> {
  PrivateLetter? _letter;
  String? _error;
  late final TextEditingController _textController;
  Timer? _saveDebounce;
  bool _saving = false;
  DateTime? _lastSavedAt;
  String _selectedCategory = 'prayer';
  bool _showDisclosure = true;
  bool _isStamped = false;
  bool _isStamping = false;
  StampData? _stampData;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();

    if (widget.letterId == null) {
      // New letter — listen for changes immediately.
      _textController.addListener(_onChanged);
    } else {
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    try {
      final letter = await ref
          .read(privateLetterRepositoryProvider)
          .getById(widget.letterId!);
      if (!mounted) return;
      if (letter == null) {
        setState(() => _error = 'This letter no longer exists.');
        return;
      }
      _textController.text = letter.content ?? '';
      _textController.addListener(_onChanged);
      if (letter.title != null && letter.title!.isNotEmpty) {
        _selectedCategory = letter.title!;
      }
      _isStamped = await StampService.instance.isLetterStamped(letter.id);
      if (_isStamped) {
        _stampData = await StampService.instance.getLetterStamp(letter.id);
      }
      setState(() => _letter = letter);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open this letter.');
    }
  }

  void _onChanged() {
    if (_isStamped) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(seconds: 2), () {
      if (mounted) _save();
    });
  }

  Future<void> _save() async {
    if (_saving || _isStamped) return;
    _saving = true;
    setState(() {});

    try {
      final content = _textController.text;
      if (content.trim().isEmpty) return; // don't save empty letters

      if (_letter == null) {
        _letter = await ref
            .read(privateLetterRepositoryProvider)
            .create(
              title: _selectedCategory,
              content: content,
            );
      } else {
        await ref.read(privateLetterRepositoryProvider).update(
              _letter!.id,
              title: _selectedCategory,
              content: content,
            );
      }
      _lastSavedAt = DateTime.now();
    } catch (_) {
      // Silent — next keystroke retries.
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmStampLetter() async {
    if (_textController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot stamp an empty letter. Write something first!')),
      );
      return;
    }

    if (_isStamped || _isStamping) return;
    final activeDesign = await StampService.instance.resolveActiveDesign();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Seal & Stamp this Letter?'),
        content: const Text(
          'Once stamped with the wax seal, this letter is permanently preserved and read-only for lifetime authenticity.\n\nYou will not be able to edit or delete it afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.shield_rounded),
            label: const Text('Place Wax Seal & Lock'),
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isStamping = true);
    try {
      await _save();
      if (_letter == null) {
        throw StateError('Letter could not be saved before sealing.');
      }
      final savedStamp = await StampService.instance.stampLetter(
        _letter!.id,
        design: activeDesign,
      );
      if (!mounted) return;
      setState(() {
        _isStamped = true;
        _isStamping = false;
        _stampData = savedStamp;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Letter sealed and permanently preserved.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isStamping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not seal letter: $e')),
        );
      }
    }
  }

  Future<void> _confirmPermanentDelete() async {
    if (_letter == null) return;
    if (_isStamped) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This letter is stamped and sealed for lifetime preservation. It cannot be deleted.')),
      );
      return;
    }

    // First confirmation (spec: explicit).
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
    if (first != true || !mounted) return;

    // Second confirmation (spec: "must require explicit confirmation").
    final second = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete forever?'),
        content: const Text(
            'This is your last chance. The letter will be gone permanently. '
            'It cannot be recovered.'),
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
    if (second != true || !mounted) return;

    try {
      await ref
          .read(privateLetterRepositoryProvider)
          .permanentlyDelete(_letter!.id);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the letter.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    // Flush unsaved changes.
    if (_textController.text.trim().isNotEmpty &&
        _textController.text != (_letter?.content ?? '')) {
      _save();
    }
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionProvider); // for the name

    // Paper color from notebook settings (Task 09).
    final settings = ref.watch(notebookSettingsProvider).value ??
        const NotebookSettings();
    final paper = resolvePaper(settings, Theme.of(context).brightness);
    final ink = resolveInk(settings);

    final session = ref.watch(sessionProvider).value;
    final displayName =
        (session?.displayName ?? '').trim().isEmpty ? '' : session!.displayName;

    return Scaffold(
      backgroundColor: paper.page,
      appBar: AppBar(
        backgroundColor: paper.page,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          _saving
              ? 'Saving…'
              : _lastSavedAt != null
                  ? 'Saved'
                  : 'Letter to God',
        ),
        actions: [
          if (!_isStamped)
            IconButton(
              icon: const Icon(Icons.shield_outlined, color: Color(0xFF881337)),
              tooltip: 'Stamp & Seal Letter',
              onPressed: _confirmStampLetter,
            ),
          if (_letter != null && !_isStamped)
            IconButton(
              icon: const Icon(Icons.delete_forever_outlined),
              tooltip: 'Delete letter permanently',
              onPressed: _confirmPermanentDelete,
            ),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Text(_error!,
                    style: Theme.of(context).textTheme.bodyLarge))
            : _letter == null && widget.letterId != null
                ? const AppLoading()
                : _buildLetterBody(
                    context, displayName, _letter?.date ?? DateTime.now(), ink),
      ),
    );
  }

  Widget _buildLetterBody(
      BuildContext context, String name, DateTime date, Color ink) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Letter Purpose / Category (Req 5) ─────────────
          Text(
            'PURPOSE OF THIS LETTER',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: ink.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in LetterCategory.all)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${cat.icon} ${cat.name} · ${cat.urduSubtitle}'),
                      selected: _selectedCategory == cat.id,
                      onSelected: _isStamped
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() => _selectedCategory = cat.id);
                                _save();
                              }
                            },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_showDisclosure) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ink.withValues(alpha: 0.15)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, size: 18, color: ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sacred, Encrypted & Offline',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'This letter is encrypted at rest and excluded from regular diary search and cloud sync.\n'
                          'Developer Mode Disclosure: Future versions may allow supportive human guidance, strictly enabled only with your explicit informed consent. Today, your letters remain 100% private to you.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color: ink.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 16, color: ink.withValues(alpha: 0.6)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() => _showDisclosure = false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ── "Dear God" header (spec §67) ──────────────────────
          Center(
            child: Column(
              children: [
                Text(
                  'Dear God',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your Creation: ${name.isEmpty ? 'Your child' : name}',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: ink.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Date: ${DiaryDateFormat.longDate(date)}',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 13,
                    color: ink.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 1,
                  color: ink.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 4),
                Container(
                  height: 1,
                  color: ink.withValues(alpha: 0.15),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // ── "Dear God," salutation ─────────────────────────────
          Text(
            'Dear God,',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 17,
              color: ink,
            ),
          ),
          const SizedBox(height: 12),

          // ── Freeform writing area ─────────────────────────────
          TextField(
            controller: _textController,
            readOnly: _isStamped,
            maxLines: null,
            minLines: 12,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 16,
              height: 1.9,
              color: ink,
            ),
            decoration: InputDecoration(
              hintText: 'With everything I cannot say…',
              hintStyle: TextStyle(
                fontFamily: 'serif',
                fontSize: 16,
                color: ink.withValues(alpha: 0.35),
                fontStyle: FontStyle.italic,
              ),
              border: InputBorder.none,
              filled: false,
            ),
          ),

          const SizedBox(height: 32),

          // ── Closing sentiment ──────────────────────────────────
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'With everything I cannot say…',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 14,
                fontStyle: FontStyle.italic,
                color: ink.withValues(alpha: 0.5),
              ),
            ),
          ),

          // ── Wax Seal Stamp Badge (when sealed) ──────────────────
          if (_isStamped && _stampData != null) ...[
            const SizedBox(height: 24),
            WaxSealStampBadge(stampData: _stampData!),
          ],
        ],
      ),
    );
  }
}
