import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../data/local/datasources/urdu_literature_bank.dart';
import '../../../services/ai/core/ai_types.dart';
import '../../providers/ai_providers.dart';
import '../../providers/reflection_providers.dart';
import '../../widgets/app_loading.dart';

/// Daily Reflection screen (spec §35, §37, §38).
/// Daily Philosopher quote, Daily Riddle (with validation & hints), Daily Quran verse (with Urdu & Safina translations),
/// and Urdu Literature & Poetry reflections.
class ReflectionScreen extends ConsumerStatefulWidget {
  const ReflectionScreen({super.key});

  @override
  ConsumerState<ReflectionScreen> createState() => _ReflectionScreenState();
}

class _ReflectionScreenState extends ConsumerState<ReflectionScreen> {
  final TextEditingController _quoteController = TextEditingController();
  final TextEditingController _puzzleController = TextEditingController();
  final TextEditingController _quranController = TextEditingController();
  final TextEditingController _urduLitController = TextEditingController();

  bool _loading = true;
  String? _quoteText;
  String? _quoteAuthor;
  String _quoteId = 'q1';

  String? _puzzleText;
  String? _puzzleAnswer;
  String? _puzzleHint;
  String _puzzleId = 'p1';
  bool? _isAnswerCorrect;
  bool _showHint = false;
  bool _showAnswer = false;

  String? _quranArabic;
  String? _quranEnglish;
  String? _quranUrdu;
  String? _quranRef;
  String _quranVerseId = 'v1';

  UrduLiteratureQuote? _todayUrduLit;
  bool _savedUrduLit = false;

  bool _savedQuote = false;
  bool _savedPuzzle = false;
  bool _savedQuran = false;

  @override
  void initState() {
    super.initState();
    _loadTodayContent();
  }

  @override
  void dispose() {
    _quoteController.dispose();
    _puzzleController.dispose();
    _quranController.dispose();
    _urduLitController.dispose();
    super.dispose();
  }

  String _cleanPuzzleText(String raw) {
    var s = raw.trim();
    if (s.startsWith('{') && s.endsWith('}')) {
      s = s.substring(1, s.length - 1).trim();
    }
    final puzzleKeyPrefix = RegExp(r'^"?puzzle"?\s*:\s*"?', caseSensitive: false);
    if (puzzleKeyPrefix.hasMatch(s)) {
      s = s.replaceFirst(puzzleKeyPrefix, '');
    }
    if (s.endsWith('"') || s.endsWith('}')) {
      s = s.substring(0, s.length - 1).trim();
    }
    return s;
  }

  Future<void> _loadTodayContent() async {
    final now = DateTime.now();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    final dayHash = ((dayOfYear * 7) + (now.year * 31) + 17).abs();

    // 1. Instantly initialize solid default content so cards NEVER show null or empty
    _quoteText =
        'Two roads diverged in a wood, and I—\nI took the one less traveled by,\nAnd that has made all the difference.';
    _quoteAuthor = 'Robert Frost';
    _quoteId = 'q_p1';

    _puzzleText =
        'I have cities, but no houses. I have mountains, but no trees. I have water, but no fish. What am I?';
    _puzzleAnswer = 'A map';
    _puzzleHint = 'Cartographers draw this to guide travelers across continents.';
    _puzzleId = 'p8';

    _quranArabic = 'إِنَّ مَعَ الْعُسْرِ يُسْرًا';
    _quranEnglish = 'Indeed, with hardship [will be] ease.';
    _quranUrdu = 'بے شک مشکل کے ساتھ آسانی ہے۔';
    _quranRef = 'Surah Ash-Sharh (94:6)';
    _quranVerseId = 'v2';

    if (urduLiteratureBank.isNotEmpty) {
      _todayUrduLit = urduLiteratureBank[dayOfYear % urduLiteratureBank.length];
    }

    try {
      // 2. Ensure content seeded in local Drift DB safely
      try {
        final repo = ref.read(reflectionRepositoryProvider);
        await repo.ensureContentSeeded();
      } catch (e) {
        debugPrint('[ReflectionScreen] ensureContentSeeded notice: $e');
      }

      // 3. Load previously saved reflections for today
      try {
        final repo = ref.read(reflectionRepositoryProvider);
        final quoteReflection = await repo.getDailyReflection(now, 'philosopher');
        final puzzleReflection = await repo.getDailyReflection(now, 'puzzle');
        final quranReflection = await repo.getQuranReflection(now);
        final urduReflection = await repo.getDailyReflection(now, 'urdu_literature');

        if (quoteReflection?.response != null) {
          _quoteController.text = quoteReflection!.response!;
        }
        if (puzzleReflection?.response != null) {
          _puzzleController.text = puzzleReflection!.response!;
        }
        if (quranReflection?.response != null) {
          _quranController.text = quranReflection!.response!;
        }
        if (urduReflection?.response != null) {
          _urduLitController.text = urduReflection!.response!;
        }
      } catch (e) {
        debugPrint('[ReflectionScreen] Error loading saved reflections: $e');
      }

      // 4. Load from local database tables
      try {
        final localDs = ref.read(reflectionLocalDataSourceProvider);
        final quotes = await localDs.allQuotes();
        final puzzles = await localDs.allPuzzles();
        final verses = await localDs.allVerses();

        if (quotes.isNotEmpty) {
          final selected = quotes[dayHash % quotes.length];
          _quoteText = selected.quote;
          _quoteAuthor = selected.author;
          _quoteId = selected.id;
        }

        if (puzzles.isNotEmpty) {
          final puzzleIndex = (dayHash * 13) % puzzles.length;
          final selected = puzzles[puzzleIndex];
          _puzzleText = _cleanPuzzleText(selected.puzzle);
          _puzzleAnswer = selected.answer;
          _puzzleHint = _fallbackHintFor(selected.answer);
          _puzzleId = selected.id;
        }

        if (verses.isNotEmpty) {
          final selected = verses[dayOfYear % verses.length];
          _quranArabic = selected.arabicText;
          final fullTranslation = selected.translation;
          final parts = fullTranslation.split('\n\n');
          _quranEnglish = parts.isNotEmpty ? parts[0] : fullTranslation;
          _quranUrdu = parts.length > 1
              ? parts[1]
              : (selected.source.isNotEmpty ? selected.source : null);
          _quranRef =
              'Surah ${selected.surahName} (${selected.surahNumber}:${selected.ayahNumber})';
          _quranVerseId = selected.id;
        }
      } catch (e) {
        debugPrint('[ReflectionScreen] Error reading local bank: $e');
      }

      // 5. Check cache for today's AI quote & riddle
      try {
        final prefs = await SharedPreferences.getInstance();
        final dateKey = '${now.year}_${now.month}_${now.day}';
        final cachedQuote = prefs.getString('reflection_ai_quote_$dateKey');
        final cachedAuthor = prefs.getString('reflection_ai_author_$dateKey');
        final cachedPuzzle = prefs.getString('reflection_ai_puzzle_$dateKey');
        final cachedAnswer = prefs.getString('reflection_ai_answer_$dateKey');
        final cachedHint = prefs.getString('reflection_ai_hint_$dateKey');

        if (cachedQuote != null &&
            cachedAuthor != null &&
            cachedPuzzle != null &&
            cachedQuote.isNotEmpty) {
          _quoteText = cachedQuote;
          _quoteAuthor = cachedAuthor;
          _puzzleText = _cleanPuzzleText(cachedPuzzle);
          _puzzleAnswer = cachedAnswer;
          _puzzleHint = cachedHint;
          _quoteId = 'ai_q_$dateKey';
          _puzzleId = 'ai_p_$dateKey';
        } else {
          // Attempt fast AI generation with 3-second timeout; fallback to local bank on failure
          final aiServiceAsync = ref.read(aiServiceProvider);
          final aiService = aiServiceAsync.value;
          if (aiService != null && aiService.isConfigured) {
            final quoteResp = await aiService.generateText(AIGenerateRequest(
              prompt:
                  'Generate an inspiring philosophical quote OR a short contemplative poem/rhyme (2 to 4 lines) about life, resilience, introspection, or wisdom. Specify the author or poet. Return strictly a raw JSON object: {"quote": "...", "author": "..."}',
              systemPrompt:
                  'You are a contemplative philosopher and poet. Output strictly valid JSON with no markdown backticks.',
              task: AITask.reasoning,
              temperature: 0.8,
            )).timeout(const Duration(seconds: 4));

            final riddleResp = await aiService.generateText(AIGenerateRequest(
              prompt:
                  'Generate a clever, unique, thought-provoking riddle with its answer and a hint. '
                  'Make it diverse and avoid common cliches like an echo or fire. '
                  'Output strict JSON format: {"puzzle": "Riddle question text here", "answer": "Simple one or two word answer", "hint": "A gentle clue"}',
              systemPrompt:
                  'You are an ancient riddle master. Output strictly valid JSON without code blocks.',
              task: AITask.reasoning,
              temperature: 0.85,
            )).timeout(const Duration(seconds: 4));

            final qClean = _extractJson(quoteResp.text);
            final rClean = _extractJson(riddleResp.text);

            final qMap = jsonDecode(qClean) as Map<String, dynamic>;
            final rMap = jsonDecode(rClean) as Map<String, dynamic>;

            if (qMap['quote'] != null &&
                qMap['author'] != null &&
                rMap['puzzle'] != null) {
              _quoteText = qMap['quote'].toString();
              _quoteAuthor = qMap['author'].toString();
              _puzzleText = _cleanPuzzleText(rMap['puzzle'].toString());
              _puzzleAnswer = rMap['answer']?.toString();
              _puzzleHint = rMap['hint']?.toString();
              _quoteId = 'ai_q_$dateKey';
              _puzzleId = 'ai_p_$dateKey';

              await prefs.setString('reflection_ai_quote_$dateKey', _quoteText!);
              await prefs.setString('reflection_ai_author_$dateKey', _quoteAuthor!);
              await prefs.setString('reflection_ai_puzzle_$dateKey', _puzzleText!);
              if (_puzzleAnswer != null) {
                await prefs.setString(
                    'reflection_ai_answer_$dateKey', _puzzleAnswer!);
              }
              if (_puzzleHint != null) {
                await prefs.setString(
                    'reflection_ai_hint_$dateKey', _puzzleHint!);
              }
            }
          }
        }
      } catch (e) {
        debugPrint('[ReflectionScreen] AI quote/riddle skipped: $e');
      }
    } catch (e) {
      debugPrint('[ReflectionScreen] Error in _loadTodayContent: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _fallbackHintFor(String answer) {
    final lower = answer.toLowerCase();
    if (lower.contains('echo')) return 'It bounces your voice back to you in an empty room or canyon.';
    if (lower.contains('footstep')) return 'You leave two behind every time you take a step forward.';
    if (lower.contains('keyboard')) return 'You are typing on one right now.';
    if (lower.contains('fire')) return 'It gives warmth and light, but water extinguishes it immediately.';
    if (lower.contains('stamp')) return 'Licked and stuck on an envelope, yet it visits distant shores.';
    if (lower.contains('bank')) return 'It holds savings and notes, and also lines a river.';
    return 'Think about common daily wonders, language, and nature.';
  }

  String _extractJson(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start != -1 && end != -1 && end > start) {
      return text.substring(start, end + 1);
    }
    return text.trim();
  }

  void _checkPuzzleAnswer() {
    final input = _puzzleController.text.trim();
    if (input.isEmpty || _puzzleAnswer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an answer to check!')),
      );
      return;
    }

    String normalize(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'^(a|an|the)\s+'), '')
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .trim();

    final normInput = normalize(input);
    final normAnswer = normalize(_puzzleAnswer!);

    final isCorrect = normInput == normAnswer ||
        normAnswer.contains(normInput) && normInput.length >= 3 ||
        normInput.contains(normAnswer);

    setState(() {
      _isAnswerCorrect = isCorrect;
      if (isCorrect) _showAnswer = true;
    });
  }

  Future<void> _saveQuote() async {
    final text = _quoteController.text.trim();
    if (text.isEmpty) return;

    try {
      await ref.read(reflectionRepositoryProvider).saveResponse(
            date: DateTime.now(),
            type: 'philosopher',
            contentId: _quoteId,
            response: text,
          );

      if (mounted) {
        setState(() => _savedQuote = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quote reflection saved.')),
        );
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _savedQuote = false);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save reflection: $e')),
        );
      }
    }
  }

  Future<void> _savePuzzle() async {
    final text = _puzzleController.text.trim();
    if (text.isEmpty) return;

    try {
      await ref.read(reflectionRepositoryProvider).saveResponse(
            date: DateTime.now(),
            type: 'puzzle',
            contentId: _puzzleId,
            response: text,
          );

      if (mounted) {
        setState(() => _savedPuzzle = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Riddle answer saved.')),
        );
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _savedPuzzle = false);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save answer: $e')),
        );
      }
    }
  }

  Future<void> _saveQuran() async {
    final text = _quranController.text.trim();
    if (text.isEmpty) return;

    try {
      await ref.read(reflectionRepositoryProvider).saveResponse(
            date: DateTime.now(),
            type: 'quran',
            contentId: _quranVerseId,
            response: text,
          );

      if (mounted) {
        setState(() => _savedQuran = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quran reflection saved.')),
        );
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _savedQuran = false);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save reflection: $e')),
        );
      }
    }
  }

  Future<void> _saveUrduLit() async {
    final text = _urduLitController.text.trim();
    if (text.isEmpty || _todayUrduLit == null) return;

    try {
      await ref.read(reflectionRepositoryProvider).saveResponse(
            date: DateTime.now(),
            type: 'urdu_literature',
            contentId: _todayUrduLit!.id,
            response: text,
          );

      if (mounted) {
        setState(() => _savedUrduLit = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Urdu reflection saved.')),
        );
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _savedUrduLit = false);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save reflection: $e')),
        );
      }
    }
  }

  void _shareQuranAyah() {
    final arabic = _quranArabic ?? '';
    final english = _quranEnglish ?? '';
    final urdu = _quranUrdu ?? '';
    final refText = _quranRef ?? '';

    final shareText = '''
📖 Holy Quran • Daily Ayah

$arabic

"$english"

$urdu

$refText
(Shared via Dear Diary)
''';

    SharePlus.instance.share(
      ShareParams(
        text: shareText,
        subject: 'Daily Quran Ayah: $refText',
      ),
    );
  }

  void _openSafinaTranslationSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SafinaAyahTranslationSheet(
        arabicText: _quranArabic ?? '',
        englishText: _quranEnglish ?? '',
        urduText: _quranUrdu ?? '',
        surahRef: _quranRef ?? '',
      ),
    );
  }

  void _showWriterSuggestionDialog() {
    final nameCtrl = TextEditingController();
    final quoteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Text('✍️ ', style: TextStyle(fontSize: 22)),
            Expanded(
              child: Text(
                'Suggest Writer / Literature',
                style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Recommend your favorite Urdu fiction writer, poet, or quote (e.g. Manto, Krishan Chander, Munshi Premchand, Shahabuddin, Iqbal, Ghalib):',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Writer / Poet Name',
                hintText: 'e.g. Saadat Hasan Manto / Munshi Premchand',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: quoteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Favorite Quote, Story, or Line (Optional)',
                hintText: 'Type line in Urdu or English...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                final prefs = await SharedPreferences.getInstance();
                final existing = prefs.getStringList('user_suggested_writers') ?? [];
                existing.add('$name: ${quoteCtrl.text.trim()}');
                await prefs.setStringList('user_suggested_writers', existing);

                if (ctx.mounted && mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Thank you! "$name" suggestion saved for future reflections.')),
                  );
                }
              }
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Reflection'),
        ),
        body: const Center(child: AppLoading()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Reflection'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Daily Content',
            onPressed: () {
              setState(() => _loading = true);
              _loadTodayContent();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Refreshing daily reflections...'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.history_edu_outlined),
            tooltip: 'Reflection history',
            onPressed: () => context.push(RouteNames.reflectionHistory),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              DiaryDateFormat.longDate(DateTime.now()),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pause, ponder, and write your daily reflections.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
            const SizedBox(height: 20),

            // ── Section 1: Daily Quote ───────────────────────────
            _buildCard(
              theme: theme,
              icon: Icons.format_quote_outlined,
              title: 'Daily Wisdom',
              contentWidget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${_quoteText ?? 'Between stimulus and response there is a space. In that space is our power to choose our response.'}"',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontStyle: FontStyle.italic,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _quoteAuthor ?? 'Viktor Frankl',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              controller: _quoteController,
              hintText: 'What does this quote evoke in you today?',
              onSave: _saveQuote,
              saved: _savedQuote,
            ),
            const SizedBox(height: 20),

            // ── Section 2: Daily Riddle (Cleaned + Check Answer + Hints) ──
            Card(
              elevation: 0,
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.extension_outlined, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('Daily Riddle', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        if (_savedPuzzle)
                          Text(
                            'Saved ✓',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: theme.colorScheme.primary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Riddle text cleaned of raw JSON format
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF26201B) : const Color(0xFFF9F5EC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
                        ),
                      ),
                      child: Text(
                        _puzzleText ?? 'I speak without a mouth and hear without ears. What am I?',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.5,
                          fontFamily: 'serif',
                          fontSize: 15,
                        ),
                      ),
                    ),

                    // Hint section if revealed
                    if (_showHint && _puzzleHint != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('💡 ', style: TextStyle(fontSize: 16)),
                            Expanded(
                              child: Text(
                                'Hint: $_puzzleHint',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Correct / Incorrect Feedback Banner
                    if (_isAnswerCorrect != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isAnswerCorrect!
                              ? const Color(0xFF10B981).withValues(alpha: 0.15)
                              : const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _isAnswerCorrect!
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isAnswerCorrect! ? Icons.check_circle : Icons.cancel_outlined,
                              color: _isAnswerCorrect! ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _isAnswerCorrect!
                                    ? '✅ Correct! The answer is: $_puzzleAnswer'
                                    : '❌ Not quite! Give it another thought or tap the hint below.',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: _isAnswerCorrect!
                                      ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46))
                                      : (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (_showAnswer && _puzzleAnswer != null && _isAnswerCorrect != true) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Solution: $_puzzleAnswer',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    TextField(
                      controller: _puzzleController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Type your guess or reflection here…',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Puzzle action row: Check Answer + Hint + Save
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _checkPuzzleAnswer,
                              icon: const Icon(Icons.rule, size: 16),
                              label: const Text('Check Answer', style: TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 6),
                            if (_puzzleHint != null && !_showHint)
                              TextButton.icon(
                                onPressed: () => setState(() => _showHint = true),
                                icon: const Icon(Icons.lightbulb_outline, size: 16),
                                label: const Text('Hint', style: TextStyle(fontSize: 12)),
                              ),
                            if (!_showAnswer && _puzzleAnswer != null)
                              TextButton(
                                onPressed: () => setState(() => _showAnswer = true),
                                child: const Text('Reveal', style: TextStyle(fontSize: 11)),
                              ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _savePuzzle,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Save Reflection'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Section 3: Daily Quran Ayah (English + Urdu + Safina Translation) ──
            Card(
              elevation: 0,
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_stories_outlined, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('Daily Ayah', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        if (_savedQuran)
                          Text(
                            'Saved ✓',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: theme.colorScheme.primary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Arabic Text
                    if (_quranArabic != null) ...[
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          _quranArabic!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontFamily: 'serif',
                            height: 2.1,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // English Translation
                    if (_quranEnglish != null) ...[
                      Text(
                        '"$_quranEnglish"',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontStyle: FontStyle.italic,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Urdu Translation (اردو ترجمہ)
                    if (_quranUrdu != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF28231C) : const Color(0xFFF7F2E7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF45392D) : const Color(0xFFEADBCE),
                          ),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            _quranUrdu!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.8,
                              color: isDark ? const Color(0xFFE8D7C3) : const Color(0xFF5A3E2B),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Surah Reference
                    Text(
                      _quranRef ?? '',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Translate with Safina & Share Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.translate, size: 16),
                            label: const Text('Translate Safina', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: _openSafinaTranslationSheet,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: const Text('Share Ayah', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: _shareQuranAyah,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: _quranController,
                      maxLines: 3,
                      minLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Personal contemplation on this verse…',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonalIcon(
                        onPressed: _saveQuran,
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('Save Reflection'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Section 4: Urdu Literature & Poets (اردو ادب و شاعری) ──
            if (_todayUrduLit != null) ...[
              Card(
                elevation: 0,
                color: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: const Color(0xFFE5A93C).withValues(alpha: 0.5),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text('📜 ', style: TextStyle(fontSize: 20)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Urdu Literature & Poetry',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'اردو ادب و شاعری',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_comment_outlined, size: 20),
                            tooltip: 'Suggest Writer / Quote',
                            onPressed: _showWriterSuggestionDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Urdu Text in RTL
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF26201B) : const Color(0xFFF9F5EC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
                          ),
                        ),
                        child: Column(
                          children: [
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Text(
                                _todayUrduLit!.urduText,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '"${_todayUrduLit!.englishMeaning}"',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_todayUrduLit!.author} (${_todayUrduLit!.authorUrdu})'
                              '${_todayUrduLit!.sourceWork != null ? ' • ${_todayUrduLit!.sourceWork}' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      TextField(
                        controller: _urduLitController,
                        maxLines: 3,
                        minLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Reflect on this Urdu literary thought or poetry…',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.recommend_outlined, size: 16),
                            label: const Text('Suggest Writer', style: TextStyle(fontSize: 12)),
                            onPressed: _showWriterSuggestionDialog,
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _saveUrduLit,
                            icon: const Icon(Icons.check, size: 16),
                            label: Text(_savedUrduLit ? 'Saved ✓' : 'Save Reflection'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCard({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required Widget contentWidget,
    required TextEditingController controller,
    required String hintText,
    required VoidCallback onSave,
    required bool saved,
  }) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
                const Spacer(),
                if (saved)
                  Text(
                    'Saved ✓',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.primary),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            contentWidget,
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 4,
              minLines: 2,
              decoration: InputDecoration(
                hintText: hintText,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: onSave,
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Save Reflection'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet allowing users to translate the daily Quran Ayah into any language with Safina AI.
class _SafinaAyahTranslationSheet extends ConsumerStatefulWidget {
  const _SafinaAyahTranslationSheet({
    required this.arabicText,
    required this.englishText,
    required this.urduText,
    required this.surahRef,
  });

  final String arabicText;
  final String englishText;
  final String urduText;
  final String surahRef;

  @override
  ConsumerState<_SafinaAyahTranslationSheet> createState() =>
      _SafinaAyahTranslationSheetState();
}

class _SafinaAyahTranslationSheetState
    extends ConsumerState<_SafinaAyahTranslationSheet> {
  String _selectedLanguage = 'Urdu (اردو)';
  bool _translating = false;
  String? _translationResult;

  final List<String> _languages = [
    'Urdu (اردو)',
    'French (Français)',
    'Spanish (Español)',
    'German (Deutsch)',
    'Turkish (Türkçe)',
    'Indonesian (Bahasa)',
    'Persian (فارسی)',
    'Hindi (हिन्दी)',
    'Safina Deep Tafseer & Reflection',
  ];

  Future<void> _runTranslation() async {
    setState(() {
      _translating = true;
      _translationResult = null;
    });

    try {
      final aiService = await ref.read(aiServiceProvider.future);
      if (!aiService.isConfigured) {
        if (_selectedLanguage.contains('Urdu') && widget.urduText.isNotEmpty) {
          setState(() {
            _translationResult = widget.urduText;
            _translating = false;
          });
          return;
        }
        setState(() {
          _translationResult = 'AI service not configured. Default translation: ${widget.englishText}';
          _translating = false;
        });
        return;
      }

      final isTafseer = _selectedLanguage.contains('Tafseer');
      final prompt = isTafseer
          ? '''
Please provide an insightful, compassionate reflection and context for this Quranic verse for a personal diary:
Arabic: ${widget.arabicText}
English: ${widget.englishText}
Surah: ${widget.surahRef}

Write 2-3 warm, contemplative paragraphs highlighting its spiritual wisdom and how a person can apply it to find peace in daily life.
'''
          : '''
Translate and provide the translation of this Quran verse into $_selectedLanguage:
Arabic: ${widget.arabicText}
Reference: ${widget.surahRef}
English translation for context: ${widget.englishText}

Provide the translation accurately, respectfully, with brief commentary if helpful.
''';

      final resp = await aiService.generateText(AIGenerateRequest(
        prompt: prompt,
        systemPrompt:
            'You are Safina, an empathetic, respectful companion with deep appreciation for sacred literature.',
        task: AITask.reasoning,
        temperature: 0.3,
      ));

      if (mounted) {
        setState(() {
          _translationResult = resp.text.trim();
          _translating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _translationResult = 'Could not retrieve translation: $e';
          _translating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFD97706), size: 22),
                const SizedBox(width: 8),
                Text(
                  'Translate Ayah with Safina',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              widget.surahRef,
              style: TextStyle(fontSize: 12, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: 14),

            // Language Selector Dropdown
            DropdownButtonFormField<String>(
              initialValue: _selectedLanguage,
              items: _languages
                  .map((l) => DropdownMenuItem(value: l, child: Text(l, style: const TextStyle(fontSize: 13.5))))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedLanguage = val);
                }
              },
              decoration: const InputDecoration(
                labelText: 'Select Language or Mode',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),

            ElevatedButton.icon(
              icon: _translating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.translate, size: 18),
              label: Text(_translating ? 'Safina is translating…' : 'Translate / Reflect'),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              onPressed: _translating ? null : _runTranslation,
            ),

            if (_translationResult != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF26201B) : const Color(0xFFF9F5EC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          _selectedLanguage,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          tooltip: 'Copy translation',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _translationResult!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Copied to clipboard!')),
                            );
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    Text(
                      _translationResult!,
                      style: const TextStyle(fontSize: 13.5, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
