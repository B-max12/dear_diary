import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';

/// User-selectable writing instrument for the Jade Serenity Xuan scroll editor.
enum CalligraphyTool {
  featherQuill('Feather Quill', '🪶'),
  bambooBrush('Bamboo Brush', '🖌️');

  const CalligraphyTool(this.label, this.emoji);
  final String label;
  final String emoji;
}

class _InkBloomRipple {
  _InkBloomRipple({
    required this.position,
    required this.createdAtMs,
    required this.maxRadius,
  });

  final Offset position;
  final int createdAtMs;
  final double maxRadius;
}

class _InkSparkleParticle {
  _InkSparkleParticle({
    required this.origin,
    required this.velocity,
    required this.createdAtMs,
    required this.size,
  });

  final Offset origin;
  final Offset velocity;
  final int createdAtMs;
  final double size;
}

/// Jade Serenity interactive Xuan-paper scroll entry page featuring a live
/// articulated **Feather Quill** OR **Chinese Bamboo Calligraphy Brush** that
/// physically tracks every typed character with realistic wrist-tilt stroke
/// physics, wet Sumi ink bloom ripples, floating gold-jade dust, and a
/// traditional vermilion seal stamp (`印`).
class CalligraphyEntryScreen extends ConsumerStatefulWidget {
  const CalligraphyEntryScreen({
    super.key,
    this.entryId,
    this.initialDate,
    this.initialMoodId,
    this.initialTitle,
    this.initialContent,
  });

  final String? entryId;
  final DateTime? initialDate;
  final String? initialMoodId;
  final String? initialTitle;
  final String? initialContent;

  @override
  ConsumerState<CalligraphyEntryScreen> createState() =>
      _CalligraphyEntryScreenState();
}

class _CalligraphyEntryScreenState extends ConsumerState<CalligraphyEntryScreen>
    with TickerProviderStateMixin {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late final FocusNode _bodyFocusNode;
  final ScrollController _scrollController = ScrollController();

  late final AnimationController _tipXController;
  late final AnimationController _tipYController;
  late final AnimationController _strokeAnimController;
  late final AnimationController _idleFloatController;
  late final AnimationController _fxTickerController;
  late final AnimationController _sealAnimController;

  CalligraphyTool _tool = CalligraphyTool.featherQuill;
  String? _selectedMoodId;
  String? _savedEntryId;
  bool _saving = false;
  bool _isSealed = false;
  bool _isWriting = false;
  String _prevText = '';
  double _lastCanvasWidth = 320;
  int _strokePhase = 0;
  Timer? _idleTimer;

  final List<_InkBloomRipple> _ripples = <_InkBloomRipple>[];
  final List<_InkSparkleParticle> _particles = <_InkSparkleParticle>[];
  final math.Random _rng = math.Random(18);

  static const double _textPadH = 22.0;
  static const double _textPadTop = 20.0;

  @override
  void initState() {
    super.initState();
    _savedEntryId = widget.entryId;
    _selectedMoodId = widget.initialMoodId;
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _bodyController = TextEditingController(text: widget.initialContent ?? '');
    _prevText = _bodyController.text;
    _bodyFocusNode = FocusNode();

    _tipXController = AnimationController.unbounded(vsync: this, value: 36.0);
    _tipYController = AnimationController.unbounded(vsync: this, value: 44.0);
    _strokeAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
    );
    _idleFloatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _fxTickerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    _sealAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    _bodyController.addListener(_onBodyChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncNibToCaret(animate: false);
        _bodyFocusNode.requestFocus();
      }
    });
  }

  TextStyle _bodyStyle(bool isDark) => TextStyle(
        fontFamily: 'serif',
        fontSize: 17.5,
        height: 1.72,
        letterSpacing: 0.25,
        color: isDark ? const Color(0xFFEAF4F0) : const Color(0xFF1F362D),
      );

  Offset _measureCaretOffset(bool isDark) {
    final text = _bodyController.text;
    final sel = _bodyController.selection;
    final offset = (sel.isValid ? sel.baseOffset : text.length).clamp(
      0,
      text.length,
    );
    final painter = TextPainter(
      text: TextSpan(
        text: text.isEmpty ? ' ' : text,
        style: _bodyStyle(isDark),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(120, _lastCanvasWidth - _textPadH * 2));

    final caret = text.isEmpty
        ? Offset.zero
        : painter.getOffsetForCaret(
            TextPosition(offset: offset),
            Rect.zero,
          );
    final scrollOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    return Offset(
      _textPadH + caret.dx,
      _textPadTop + caret.dy + 22.0 - scrollOffset,
    );
  }

  void _syncNibToCaret({required bool animate, bool isNewline = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final target = _measureCaretOffset(isDark);
    if (!animate) {
      _tipXController.value = target.dx;
      _tipYController.value = target.dy;
      return;
    }

    final dur = Duration(milliseconds: isNewline ? 230 : 95);
    _tipXController.animateTo(
      target.dx,
      duration: dur,
      curve: isNewline ? Curves.easeInOutCubic : Curves.easeOutCubic,
    );
    _tipYController.animateTo(
      target.dy,
      duration: dur,
      curve: Curves.easeOutCubic,
    );
  }

  void _onBodyChanged() {
    final nextText = _bodyController.text;
    final textMutated = nextText != _prevText;
    final delta = nextText.length - _prevText.length;

    if (textMutated) {
      final isNewline = delta > 0 && nextText.endsWith('\n');
      _prevText = nextText;
      _strokePhase = (_strokePhase + 1) % 6;

      if (delta > 0) {
        HapticFeedback.selectionClick();
        _triggerWritingStroke(isNewline: isNewline);
      } else {
        _syncNibToCaret(animate: true);
      }

      if (!_isWriting && mounted) setState(() => _isWriting = true);
      _idleTimer?.cancel();
      _idleTimer = Timer(const Duration(milliseconds: 800), () {
        if (mounted && _isWriting) setState(() => _isWriting = false);
      });
    } else {
      _syncNibToCaret(animate: true);
    }
  }

  void _triggerWritingStroke({required bool isNewline}) {
    _syncNibToCaret(animate: true, isNewline: isNewline);
    _strokeAnimController.forward(from: 0.0);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pos = _measureCaretOffset(isDark);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // Wet Sumi ink absorption ripple
    _ripples.add(
      _InkBloomRipple(
        position: pos,
        createdAtMs: nowMs,
        maxRadius: _tool == CalligraphyTool.bambooBrush ? 18.0 : 12.0,
      ),
    );
    if (_ripples.length > 14) _ripples.removeAt(0);

    // Subtle floating jade/gold stardust shimmer
    for (var i = 0; i < 2; i++) {
      _particles.add(
        _InkSparkleParticle(
          origin: pos + Offset((_rng.nextDouble() - 0.5) * 8, 0),
          velocity: Offset(
            (_rng.nextDouble() - 0.5) * 18,
            -16 - _rng.nextDouble() * 18,
          ),
          createdAtMs: nowMs,
          size: 1.8 + _rng.nextDouble() * 2.0,
        ),
      );
    }
    if (_particles.length > 24) {
      _particles.removeRange(0, _particles.length - 24);
    }
  }

  void _stampVermilionSeal() {
    AppHaptics.mediumImpact();
    setState(() => _isSealed = !_isSealed);
    if (_isSealed) {
      _sealAnimController.forward(from: 0.0);
    }
  }

  Future<void> _saveToDiary() async {
    final body = _bodyController.text.trim();
    if (body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write a few thoughts on the scroll before saving.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    AppHaptics.mediumImpact();
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final explicitTitle = _titleController.text.trim();
      final title = explicitTitle.isNotEmpty
          ? explicitTitle
          : body.split('\n').first.trim().substring(
                0,
                math.min(body.split('\n').first.trim().length, 40),
              );

      if (_savedEntryId != null) {
        await repo.update(
          _savedEntryId!,
          DiaryEntryPatch(
            title: FieldPatch.set(title),
            content: FieldPatch.set(body),
            moodId: _selectedMoodId != null
                ? FieldPatch.set(_selectedMoodId)
                : const FieldPatch.absent(),
          ),
        );
      } else {
        final created = await repo.create(
          entryDate: widget.initialDate ?? DateTime.now(),
          title: title,
          moodId: _selectedMoodId,
          content: body,
        );
        _savedEntryId = created.id;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Scroll "$title" saved to your diary.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save scroll: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openRichEditor() {
    final body = _bodyController.text.trim();
    final title = _titleController.text.trim();
    final uri = Uri(
      path: RouteNames.diaryNew,
      queryParameters: {
        if (title.isNotEmpty) 'title': title,
        'content': body,
        if (_selectedMoodId != null) 'mood': _selectedMoodId!,
      },
    );
    context.pushReplacement(uri.toString());
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _bodyController.removeListener(_onBodyChanged);
    _titleController.dispose();
    _bodyController.dispose();
    _bodyFocusNode.dispose();
    _scrollController.dispose();
    _tipXController.dispose();
    _tipYController.dispose();
    _strokeAnimController.dispose();
    _idleFloatController.dispose();
    _fxTickerController.dispose();
    _sealAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final bgColor = isDark ? const Color(0xFF0E1915) : const Color(0xFFF1F5EE);
    final paperColor =
        isDark ? const Color(0xFF172620) : const Color(0xFFFAF8F2);
    final inkColor = isDark ? const Color(0xFFEAF4F0) : const Color(0xFF1F362D);
    final jadeAccent =
        isDark ? const Color(0xFF5FA890) : const Color(0xFF2E6857);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: inkColor,
        elevation: 0,
        title: Text(
          'Jade Scroll',
          style: TextStyle(
            fontFamily: 'serif',
            fontWeight: FontWeight.w800,
            color: inkColor,
          ),
        ),
        actions: [
          // Toggle between Feather Quill and Bamboo Calligraphy Brush
          SegmentedButton<CalligraphyTool>(
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return jadeAccent.withValues(alpha: 0.22);
                }
                return Colors.transparent;
              }),
            ),
            segments: const [
              ButtonSegment(
                value: CalligraphyTool.featherQuill,
                label: Text('🪶', style: TextStyle(fontSize: 15)),
                tooltip: 'Feather Quill',
              ),
              ButtonSegment(
                value: CalligraphyTool.bambooBrush,
                label: Text('🖌️', style: TextStyle(fontSize: 15)),
                tooltip: 'Bamboo Calligraphy Brush',
              ),
            ],
            selected: {_tool},
            onSelectionChanged: (s) {
              AppHaptics.selection();
              setState(() => _tool = s.first);
            },
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Open Rich Editor',
            onPressed: _openRichEditor,
            icon: const Icon(Icons.edit_note_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: jadeAccent,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _saving ? null : _saveToDiary,
              child: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Date + Mood Selector Ribbon
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: jadeAccent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      DiaryDateFormat.shortDate(
                        widget.initialDate ?? DateTime.now(),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: jadeAccent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: moods.take(5).length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final m = moods[idx];
                          final selected = _selectedMoodId == m.id;
                          return ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            selected: selected,
                            selectedColor: jadeAccent.withValues(alpha: 0.26),
                            label: Text(
                              '${m.icon} ${m.name}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onSelected: (_) {
                              AppHaptics.selection();
                              setState(() {
                                _selectedMoodId = selected ? null : m.id;
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Carved Wooden Scroll Top Roller ───────────────────
            const _ScrollRollerBar(),

            // ── Xuan Rice Paper Scroll Canvas with Live Animated Feather / Brush ──
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Container(
                  decoration: BoxDecoration(
                    color: paperColor,
                    border: Border.symmetric(
                      vertical: BorderSide(
                        color: const Color(0xFFC59B57).withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.45 : 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRect(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _lastCanvasWidth = constraints.maxWidth;
                        return Stack(
                          children: [
                            // Subtle Xuan rice paper fiber texture
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: isDark ? 0.12 : 0.34,
                                  child: Image.asset(
                                    isDark
                                        ? 'assets/themes/jade_serenity/textures/dark_ink_paper.webp'
                                        : 'assets/themes/jade_serenity/textures/xuan_paper.webp',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),

                            // Subtle lotus corner watermark
                            Positioned(
                              right: -12,
                              bottom: -10,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: isDark ? 0.22 : 0.42,
                                  child: Image.asset(
                                    'assets/themes/jade_serenity/decorations/lotus_flower.webp',
                                    width: 110,
                                    height: 110,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),

                            // Scrollable Title + Xuan Writing Field
                            SingleChildScrollView(
                              controller: _scrollController,
                              padding: const EdgeInsets.only(bottom: 110),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      _textPadH,
                                      14,
                                      _textPadH,
                                      2,
                                    ),
                                    child: TextField(
                                      controller: _titleController,
                                      style: TextStyle(
                                        fontFamily: 'serif',
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: inkColor,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Title of your scroll...',
                                        hintStyle: TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 22,
                                          color:
                                              inkColor.withValues(alpha: 0.36),
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                  Divider(
                                    indent: _textPadH,
                                    endIndent: _textPadH,
                                    height: 1,
                                    color: jadeAccent.withValues(alpha: 0.22),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      _textPadH,
                                      _textPadTop,
                                      _textPadH,
                                      40,
                                    ),
                                    child: TextField(
                                      key: const Key('calligraphy_body_input'),
                                      controller: _bodyController,
                                      focusNode: _bodyFocusNode,
                                      maxLines: null,
                                      minLines: 12,
                                      cursorColor: jadeAccent,
                                      style: _bodyStyle(isDark),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Dear Diary...\nAs you type, watch your ${_tool.label.toLowerCase()} glide across the Xuan paper.',
                                        hintStyle: _bodyStyle(isDark).copyWith(
                                          color:
                                              inkColor.withValues(alpha: 0.34),
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Wet Sumi Ink Bloom Ripples + Animated Feather Quill / Bamboo Brush Overlay
                            Positioned.fill(
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([
                                    _tipXController,
                                    _tipYController,
                                    _strokeAnimController,
                                    _idleFloatController,
                                    _fxTickerController,
                                  ]),
                                  builder: (context, _) {
                                    // Offset down below title area (~62px)
                                    const titleOffsetY = 62.0;
                                    final tip = Offset(
                                      _tipXController.value.clamp(
                                        20.0,
                                        constraints.maxWidth - 20.0,
                                      ),
                                      (_tipYController.value + titleOffsetY)
                                          .clamp(
                                        64.0,
                                        constraints.maxHeight - 28.0,
                                      ),
                                    );
                                    return CustomPaint(
                                      painter: _CalligraphyAnimationPainter(
                                        tipPosition: tip,
                                        tool: _tool,
                                        strokeT: _strokeAnimController.value,
                                        idleFloat: _idleFloatController.value,
                                        isWriting: _isWriting,
                                        strokePhase: _strokePhase,
                                        isDark: isDark,
                                        inkColor: inkColor,
                                        jadeAccent: jadeAccent,
                                        ripples: _ripples,
                                        particles: _particles,
                                        titleOffsetY: titleOffsetY,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),

                            // Optional Red Vermilion Seal Stamp (`印`)
                            if (_isSealed)
                              Positioned(
                                right: 20,
                                bottom: 18,
                                child: ScaleTransition(
                                  scale: CurvedAnimation(
                                    parent: _sealAnimController,
                                    curve: Curves.elasticOut,
                                  ),
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFFB91C1C),
                                        width: 2.5,
                                      ),
                                      color: const Color(0xFFB91C1C)
                                          .withValues(alpha: 0.12),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        '印',
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // ── Carved Wooden Scroll Bottom Roller + Seal Control Bar ──
            const _ScrollRollerBar(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_tool.emoji} ${_tool.label} active',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: inkColor.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFB91C1C)),
                    ),
                    onPressed: _stampVermilionSeal,
                    icon: const Icon(Icons.verified_outlined, size: 16),
                    label: Text(_isSealed ? 'Sealed 印' : 'Stamp Seal'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrollRollerBar extends StatelessWidget {
  const _ScrollRollerBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE5C185), Color(0xFF9A6F34)],
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 12,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF6B4423),
                    Color(0xFF422712),
                    Color(0xFF281609),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 14,
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE5C185), Color(0xFF9A6F34)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ultra-realistic CustomPainter rendering:
/// 1. Wet Sumi ink absorption bloom ripples at each newly typed character.
/// 2. Floating gold-jade shimmer dust particles.
/// 3. Articulated **Feather Quill** (multi-barb curved plume + golden nib) OR
///    **Bamboo Calligraphy Brush** (segmented bamboo shaft + flexing ink bristles)
///    angled naturally from the live cursor point with organic writing oscillation.
class _CalligraphyAnimationPainter extends CustomPainter {
  const _CalligraphyAnimationPainter({
    required this.tipPosition,
    required this.tool,
    required this.strokeT,
    required this.idleFloat,
    required this.isWriting,
    required this.strokePhase,
    required this.isDark,
    required this.inkColor,
    required this.jadeAccent,
    required this.ripples,
    required this.particles,
    required this.titleOffsetY,
  });

  final Offset tipPosition;
  final CalligraphyTool tool;
  final double strokeT;
  final double idleFloat;
  final bool isWriting;
  final int strokePhase;
  final bool isDark;
  final Color inkColor;
  final Color jadeAccent;
  final List<_InkBloomRipple> ripples;
  final List<_InkSparkleParticle> particles;
  final double titleOffsetY;

  @override
  void paint(Canvas canvas, Size size) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // 1. Wet Sumi ink bloom ripples
    for (final ripple in ripples) {
      final age = (nowMs - ripple.createdAtMs) / 680.0;
      if (age < 0 || age > 1.0) continue;
      final eased = Curves.easeOutCubic.transform(age);
      final pos = ripple.position + Offset(0, titleOffsetY);
      final paint = Paint()
        ..color = inkColor.withValues(alpha: (1.0 - eased) * 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(pos, 2.5 + eased * ripple.maxRadius, paint);
    }

    // 2. Floating subtle jade-gold shimmer particles
    for (final p in particles) {
      final age = (nowMs - p.createdAtMs) / 950.0;
      if (age < 0 || age > 1.0) continue;
      final pos = p.origin + Offset(0, titleOffsetY) + p.velocity * age;
      final paint = Paint()
        ..color = const Color(0xFFD4AF37)
            .withValues(alpha: (1.0 - age) * 0.65);
      canvas.drawCircle(pos, p.size * (1.0 - age * 0.4), paint);
    }

    // 3. Articulated nib/brush kinematics
    final strokeWave = math.sin(strokeT * math.pi);
    final wristOscillation = isWriting
        ? math.sin((strokePhase + strokeT) * math.pi * 1.4) * 0.09
        : (idleFloat - 0.5) * 0.04;
    final hoverLift = isWriting ? (1.0 - strokeWave) * 2.2 : 5.0 + idleFloat * 3.5;

    final contactPoint = Offset(tipPosition.dx, tipPosition.dy - hoverLift);

    // Soft cast shadow on Xuan paper beneath the tool
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.38 : 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(tipPosition.dx + 16, tipPosition.dy + 4),
        width: 34,
        height: 8,
      ),
      shadowPaint,
    );

    canvas.save();
    canvas.translate(contactPoint.dx, contactPoint.dy);
    // Natural right-hand writing tilt (~-42 degrees upward-right) + live oscillation
    canvas.rotate(-0.74 + wristOscillation - strokeWave * 0.06);

    if (tool == CalligraphyTool.featherQuill) {
      _paintFeatherQuill(canvas, strokeWave);
    } else {
      _paintBambooBrush(canvas, strokeWave);
    }

    canvas.restore();
  }

  void _paintFeatherQuill(Canvas canvas, double strokeWave) {
    // 1. Wet ink drop glistening at nib tip
    canvas.drawCircle(
      Offset.zero,
      2.2 + strokeWave * 1.1,
      Paint()..color = inkColor.withValues(alpha: 0.9),
    );

    // 2. Sculpted golden metallic nib
    final nibPath = Path()
      ..moveTo(0, 0)
      ..lineTo(14, -4.2)
      ..lineTo(22, -2.8)
      ..lineTo(22, 2.8)
      ..lineTo(14, 4.2)
      ..close();
    final nibPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF6DF9E), Color(0xFFC59B57), Color(0xFF7A561F)],
      ).createShader(const Rect.fromLTWH(0, -5, 24, 10));
    canvas.drawPath(nibPath, nibPaint);

    // Nib ink slit + breather hole
    canvas.drawLine(
      const Offset(2, 0),
      const Offset(12, 0),
      Paint()
        ..color = const Color(0xFF2D241E)
        ..strokeWidth = 0.8,
    );
    canvas.drawCircle(
      const Offset(13, 0),
      1.2,
      Paint()..color = const Color(0xFF2D241E),
    );

    // 3. Ivory/jade central rachis (quill spine) curving organically
    final rachisPath = Path()
      ..moveTo(21, 0)
      ..quadraticBezierTo(68, -6, 128, -22);
    canvas.drawPath(
      rachisPath,
      Paint()
        ..color = const Color(0xFFF3EFE6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );

    // 4. Layered realistic feather vane (upper & lower curved silhouette with jade-pearl tint)
    final upperVane = Path()
      ..moveTo(28, -1)
      ..cubicTo(48, -24, 92, -36, 134, -24)
      ..quadraticBezierTo(116, -14, 96, -12)
      ..quadraticBezierTo(64, -6, 28, -1)
      ..close();
    final lowerVane = Path()
      ..moveTo(30, 1)
      ..cubicTo(52, 16, 94, 10, 132, -21)
      ..quadraticBezierTo(82, -8, 30, 1)
      ..close();

    final vaneShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        const Color(0xFFFFFFFF),
        Color.lerp(const Color(0xFFFFFFFF), jadeAccent, 0.22)!,
        Color.lerp(const Color(0xFFEAF4F0), jadeAccent, 0.58)!,
      ],
    ).createShader(const Rect.fromLTWH(25, -40, 115, 60));

    canvas.drawPath(upperVane, Paint()..shader = vaneShader);
    canvas.drawPath(
      lowerVane,
      Paint()
        ..color = Color.lerp(const Color(0xFFE9EFEA), jadeAccent, 0.28)!
            .withValues(alpha: 0.92),
    );

    // Fine feather barb striations for handcrafted realism
    final barbPaint = Paint()
      ..color = jadeAccent.withValues(alpha: 0.34)
      ..strokeWidth = 0.75;
    for (var i = 0; i < 14; i++) {
      final t = i / 13.0;
      final sx = 34 + t * 88;
      final sy = -t * t * 18 - 1;
      canvas.drawLine(
        Offset(sx, sy),
        Offset(sx + 10, sy - 11 - math.sin(t * math.pi) * 8),
        barbPaint,
      );
      canvas.drawLine(
        Offset(sx, sy + 1),
        Offset(sx + 8, sy + 7 + math.sin(t * math.pi) * 4),
        barbPaint,
      );
    }
  }

  void _paintBambooBrush(Canvas canvas, double strokeWave) {
    // 1. Flexible goat/wolf-hair tapered calligraphy bristle tip loaded with Sumi ink
    final flex = strokeWave * 2.2;
    final bristlePath = Path()
      ..moveTo(0, flex * 0.4)
      ..quadraticBezierTo(10, -5.8 - flex * 0.3, 26, -4.5)
      ..lineTo(26, 4.5)
      ..quadraticBezierTo(10, 5.8 + flex * 0.3, 0, flex * 0.4)
      ..close();
    final bristlePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          const Color(0xFF0E1412),
          const Color(0xFF1F2B26),
          const Color(0xFFD9CDB8),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(const Rect.fromLTWH(0, -7, 28, 14));
    canvas.drawPath(bristlePath, bristlePaint);

    // 2. Carved jade ferrule collar
    final collarRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(25, -5.2, 11, 10.4),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(
      collarRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF8CCAB5),
            jadeAccent,
            const Color(0xFF163A2E),
          ],
        ).createShader(collarRect.outerRect),
    );

    // 3. Natural segmented bamboo shaft with nodes
    final shaftRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(35, -4.4, 96, 8.8),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      shaftRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFE7D3A3),
            Color(0xFFC2A366),
            Color(0xFF7D6133),
          ],
        ).createShader(shaftRect.outerRect),
    );

    // Bamboo knot rings
    final knotPaint = Paint()
      ..color = const Color(0xFF5D4622)
      ..strokeWidth = 1.6;
    for (final kx in const [62.0, 94.0, 122.0]) {
      canvas.drawLine(Offset(kx, -4.8), Offset(kx, 4.8), knotPaint);
    }

    // Crimson silk tassel loop at end of bamboo handle
    canvas.drawArc(
      const Rect.fromLTWH(128, -3.5, 10, 7),
      -math.pi / 2,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFFB91C1C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _CalligraphyAnimationPainter oldDelegate) => true;
}
