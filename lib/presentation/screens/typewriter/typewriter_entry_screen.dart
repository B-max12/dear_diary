import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routing/route_names.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../providers/diary_providers.dart';
import 'models/lamp_settings.dart';
import 'services/typewriter_sound_service.dart';
import 'theme/typewriter_theme.dart';
import 'utils/typewriter_layout.dart';
import 'widgets/carriage_rail_assembly.dart';
import 'widgets/curved_paper_canvas.dart';
import 'widgets/lighting_control_deck.dart';

const String _kLampPrefsKey = 'dear_diary.typewriter.lamp_settings.v1';

/// Mechanical illuminated typewriter entry screen integrated from the `dear/`
/// shader & physics engine directly into Dear Diary's local SQLite DiaryRepository.
class TypewriterEntryScreen extends ConsumerStatefulWidget {
  const TypewriterEntryScreen({
    super.key,
    this.entryId,
    this.initialDate,
    this.initialMoodId,
    this.initialTitle,
    this.initialContent,
    this.autoFocusKeyboard = true,
  });

  final String? entryId;
  final DateTime? initialDate;
  final String? initialMoodId;
  final String? initialTitle;
  final String? initialContent;
  final bool autoFocusKeyboard;

  @override
  ConsumerState<TypewriterEntryScreen> createState() =>
      _TypewriterEntryScreenState();
}

class _TypewriterEntryScreenState extends ConsumerState<TypewriterEntryScreen>
    with TickerProviderStateMixin {
  LampSettings _settings = const LampSettings();
  final TypewriterSoundService _soundService = TypewriterSoundService();

  late final TextEditingController _textController;
  late final TextEditingController _titleController;
  late final FocusNode _focusNode;

  // Physics & mechanical animation controllers.
  late final AnimationController _carriageXController;
  late final AnimationController _paperScrollController;
  late final AnimationController _manualOffsetController;
  late final AnimationController _tBarController;
  late final AnimationController _daylightController;
  late final AnimationController _keyPulseController;
  late final AnimationController _returnLedController;

  ui.FragmentProgram? _paperShaderProgram;

  double _charWidth = 9.4;
  double _lineHeight = 23.0;
  double _leftMargin = 24.0;
  int _maxCharsPerLine = 34;
  double _lastMeasuredWidth = -1;

  String _previousText = '';
  int _previousLineIndex = 0;
  int _bellRungOnLine = -1;
  bool _isTypingActive = false;
  Timer? _idleTimer;
  bool _hasInitializedPosition = false;
  bool _saving = false;
  String? _savedEntryId;

  late final TextStyle _paperTextStyle = TypewriterTheme.typewriterStyle(
    fontSize: 15.5,
    color: TypewriterTheme.inkCarbon,
    height: 1.48,
    letterSpacing: 0.15,
  );

  @override
  void initState() {
    super.initState();
    _savedEntryId = widget.entryId;
    final initialText = widget.initialContent ?? '';
    _previousText = initialText;

    _textController = TextEditingController(text: initialText);
    _textController.selection =
        TextSelection.collapsed(offset: initialText.length);
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _focusNode = FocusNode();

    _carriageXController =
        AnimationController.unbounded(vsync: this, value: 24.0);
    _paperScrollController =
        AnimationController.unbounded(vsync: this, value: 0.0);
    _manualOffsetController =
        AnimationController.unbounded(vsync: this, value: 0.0);
    _tBarController = AnimationController.unbounded(vsync: this, value: 0.0);
    _daylightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: 0.0,
    );
    _keyPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 0.0,
    );
    _returnLedController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 0.0,
    );

    _textController.addListener(_handleTextOrSelectionChanged);
    _loadSettings();
    _loadPaperShader();
    _soundService.initialize();

    if (widget.autoFocusKeyboard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLampPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final loaded = LampSettings.fromJson(decoded);
        if (mounted) {
          setState(() => _settings = loaded);
          _daylightController.value = loaded.isDaylightMode ? 1.0 : 0.0;
          _soundService.updatePreferences(
            soundEnabled: loaded.soundEnabled,
            hapticsEnabled: loaded.hapticsEnabled,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _saveSettings(LampSettings next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLampPrefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> _loadPaperShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/typewriter_paper.frag',
      );
      if (mounted) {
        setState(() => _paperShaderProgram = program);
      }
    } catch (_) {
      // Multi-layered CustomPainter fallback handles rendering seamlessly.
    }
  }

  void _measureTypography(double stageWidth) {
    if ((stageWidth - _lastMeasuredWidth).abs() < 0.5) return;
    _lastMeasuredWidth = stageWidth;

    final probe = TextPainter(
      text: TextSpan(text: 'MMMMMMMMMM', style: _paperTextStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    _charWidth = (probe.width / 10.0).clamp(7.0, 14.0);
    _lineHeight = probe.height.clamp(18.0, 32.0);
    final horizontalMargin = (stageWidth * 0.068).clamp(20.0, 36.0);
    _leftMargin = horizontalMargin;

    final usableWidth =
        math.max(stageWidth - horizontalMargin * 2, _charWidth * 20);
    _maxCharsPerLine = (usableWidth / _charWidth).floor().clamp(24, 42);

    final layout = _computeCurrentLayout();
    final targetX = _columnToCursorX(layout.cursorColumn);
    final targetScroll = layout.cursorLineIndex * _lineHeight;

    if (!_hasInitializedPosition) {
      _hasInitializedPosition = true;
      _carriageXController.value = targetX;
      _paperScrollController.value = targetScroll;
      _previousLineIndex = layout.cursorLineIndex;
    }
  }

  TypewriterLayoutResult _computeCurrentLayout() {
    final text = _textController.text;
    final sel = _textController.selection;
    final offset = sel.isValid ? sel.baseOffset : text.length;
    return TypewriterLayoutEngine.compute(
      text: text,
      maxCharsPerLine: _maxCharsPerLine,
      cursorOffset: offset,
    );
  }

  double _columnToCursorX(int col) =>
      _leftMargin + col * _charWidth + (_charWidth * 0.48);

  void _handleTextOrSelectionChanged() {
    final currentText = _textController.text;
    final textChanged = currentText != _previousText;
    final deltaLength = currentText.length - _previousText.length;

    final layout = _computeCurrentLayout();
    final targetX = _columnToCursorX(layout.cursorColumn);
    final targetScrollY = layout.cursorLineIndex * _lineHeight;

    final lineIncreased = layout.cursorLineIndex > _previousLineIndex;
    final lineDecreased = layout.cursorLineIndex < _previousLineIndex;

    if (textChanged) {
      _markTypingActive();
      _snapBackManualScrollIfNeeded();

      if (deltaLength > 0) {
        final caretPos = _textController.selection.isValid
            ? _textController.selection.baseOffset
            : currentText.length;
        final typedChar = (caretPos > 0 && caretPos <= currentText.length)
            ? currentText[caretPos - 1]
            : currentText[currentText.length - 1];
        final manualEnter = typedChar == '\n';

        if (manualEnter || lineIncreased) {
          _triggerCarriageReturn(
            targetX: targetX,
            targetScrollY: targetScrollY,
          );
          _bellRungOnLine = -1;
        } else {
          if (typedChar == ' ') {
            _soundService.playSpace();
          } else {
            _soundService.playKeystroke();
          }
          _triggerKeyStrikeAnimation();
          _animateCarriageStep(targetX);

          if (layout.hasCrossedBellMargin &&
              _bellRungOnLine != layout.cursorLineIndex) {
            _bellRungOnLine = layout.cursorLineIndex;
            _soundService.playMarginBell();
          }
        }
      } else if (deltaLength < 0) {
        _soundService.playBackspace();
        _triggerKeyPulse();
        _animateCarriageStep(targetX, durationMs: lineDecreased ? 180 : 75);
        if (lineDecreased) {
          _animatePaperScroll(targetScrollY, durationMs: 170);
          if (!layout.hasCrossedBellMargin) _bellRungOnLine = -1;
        }
      } else {
        _soundService.playKeystroke();
        _triggerKeyStrikeAnimation();
        _animateCarriageStep(targetX);
        if (lineIncreased || lineDecreased) {
          _animatePaperScroll(targetScrollY);
        }
      }

      _previousText = currentText;
      _previousLineIndex = layout.cursorLineIndex;
      if (mounted) setState(() {});
    } else {
      _animateCarriageStep(targetX, durationMs: 90);
      if (layout.cursorLineIndex != _previousLineIndex) {
        _animatePaperScroll(targetScrollY, durationMs: 160);
        _previousLineIndex = layout.cursorLineIndex;
      }
    }
  }

  void _markTypingActive() {
    if (!_isTypingActive && mounted) {
      setState(() => _isTypingActive = true);
    }
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(milliseconds: 620), () {
      if (mounted && _isTypingActive) {
        setState(() => _isTypingActive = false);
      }
    });
  }

  void _triggerKeyPulse() {
    _keyPulseController.value = 1.0;
    _keyPulseController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
  }

  Future<void> _triggerKeyStrikeAnimation() async {
    _triggerKeyPulse();
    try {
      await _tBarController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 35),
        curve: Curves.easeOutQuad,
      );
      if (!mounted) return;
      await _tBarController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 75),
        curve: Curves.easeOutCubic,
      );
    } catch (_) {}
  }

  Future<void> _triggerCarriageReturn({
    required double targetX,
    required double targetScrollY,
  }) async {
    _soundService.playCarriageReturn();
    _triggerKeyPulse();
    _animatePaperScroll(targetScrollY, durationMs: 210);

    final zipSimulation = SpringSimulation(
      const SpringDescription(mass: 1.0, stiffness: 360.0, damping: 37.5),
      _carriageXController.value,
      targetX,
      -120.0,
    );
    _carriageXController.animateWith(zipSimulation);

    _returnLedController.value = 1.0;
    _returnLedController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 950),
      curve: Curves.easeOutCubic,
    );

    try {
      await _tBarController.animateTo(
        -0.42,
        duration: const Duration(milliseconds: 65),
        curve: Curves.easeOut,
      );
      if (!mounted) return;
      await _tBarController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutBack,
      );
    } catch (_) {}
  }

  void _animateCarriageStep(double targetX, {int durationMs = 75}) {
    _carriageXController.animateTo(
      targetX,
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutCubic,
    );
  }

  void _animatePaperScroll(double targetScrollY, {int durationMs = 190}) {
    _paperScrollController.animateTo(
      targetScrollY,
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutCubic,
    );
  }

  void _snapBackManualScrollIfNeeded() {
    if (_manualOffsetController.value.abs() > 0.5) {
      _manualOffsetController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handlePaperVerticalDrag(DragUpdateDetails details) {
    final maxScrollBack = math.max(0.0, _paperScrollController.value);
    if (maxScrollBack <= 1.0) return;
    final nextOffset =
        (_manualOffsetController.value + details.delta.dy).clamp(
      0.0,
      maxScrollBack,
    );
    _manualOffsetController.value = nextOffset;
  }

  void _updateLampSettings(LampSettings next) {
    setState(() => _settings = next);
    _soundService.updatePreferences(
      soundEnabled: next.soundEnabled,
      hapticsEnabled: next.hapticsEnabled,
    );
    _saveSettings(next);
  }

  void _toggleDaylightMode() {
    final nextDaylight = !_settings.isDaylightMode;
    _soundService.playSliderDetent();
    _updateLampSettings(_settings.copyWith(isDaylightMode: nextDaylight));
    _daylightController.animateTo(
      nextDaylight ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeInOutCubic,
    );
  }

  String _deriveTitle(String body) {
    final explicit = _titleController.text.trim();
    if (explicit.isNotEmpty) return explicit;
    final firstLine = body
        .split('\n')
        .map((e) => e.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');
    if (firstLine.isEmpty) return 'Typewriter Sheet';
    return firstLine.length > 42 ? '${firstLine.substring(0, 42)}…' : firstLine;
  }

  Future<void> _saveToDiary({bool popAfter = true}) async {
    final body = _textController.text.trim();
    if (body.isEmpty) {
      if (popAfter && mounted) context.pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final title = _deriveTitle(body);
      if (_savedEntryId != null) {
        await repo.update(
          _savedEntryId!,
          DiaryEntryPatch(
            title: FieldPatch.set(title),
            content: FieldPatch.set(body),
          ),
        );
      } else {
        final created = await repo.create(
          entryDate: widget.initialDate ?? DateTime.now(),
          title: title,
          moodId: widget.initialMoodId,
          content: body,
        );
        _savedEntryId = created.id;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "$title" to your diary.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (popAfter) context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save sheet: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _handoffToRichEditor() {
    final body = _textController.text.trim();
    final title = _deriveTitle(body);
    final uri = Uri(
      path: RouteNames.diaryNew,
      queryParameters: {
        'title': title,
        'content': body,
        if (widget.initialMoodId != null) 'mood': widget.initialMoodId!,
      },
    );
    context.pushReplacement(uri.toString());
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _textController.removeListener(_handleTextOrSelectionChanged);
    _textController.dispose();
    _titleController.dispose();
    _focusNode.dispose();
    _carriageXController.dispose();
    _paperScrollController.dispose();
    _manualOffsetController.dispose();
    _tBarController.dispose();
    _daylightController.dispose();
    _keyPulseController.dispose();
    _returnLedController.dispose();
    _soundService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = _computeCurrentLayout();
    final charCount = _textController.text.length;
    final isMarginWarning = layout.isNearRightMargin ||
        charCount >= TypewriterTheme.maxCharacters - 100;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _saveToDiary(popAfter: true);
      },
      child: Scaffold(
        backgroundColor: TypewriterTheme.studioBgTop,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              // Hidden native soft-keyboard input engine
              Positioned(
                left: 0,
                top: 0,
                width: 1,
                height: 1,
                child: Opacity(
                  opacity: 0.0,
                  child: TextField(
                    key: const Key('typewriter_hidden_input'),
                    controller: _textController,
                    focusNode: _focusNode,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    maxLines: null,
                    maxLength: TypewriterTheme.maxCharacters,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    keyboardAppearance: Brightness.dark,
                    autocorrect: true,
                    enableSuggestions: true,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      counterText: '',
                      isCollapsed: true,
                    ),
                    style:
                        const TextStyle(color: Colors.transparent, fontSize: 1),
                  ),
                ),
              ),

              Column(
                children: <Widget>[
                  _buildTopHeader(charCount),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stageWidth = constraints.maxWidth;
                        final stageHeight = constraints.maxHeight;
                        _measureTypography(stageWidth);

                        const deckHeight = 76.0;
                        final paperTopY =
                            (stageHeight * 0.065).clamp(10.0, 28.0);
                        final railY = (stageHeight - deckHeight - 16.0)
                            .clamp(paperTopY + 76.0, stageHeight - 54.0);

                        return AnimatedBuilder(
                          animation: Listenable.merge(<Listenable>[
                            _carriageXController,
                            _paperScrollController,
                            _manualOffsetController,
                            _tBarController,
                            _daylightController,
                            _keyPulseController,
                            _returnLedController,
                          ]),
                          builder: (context, child) {
                            final cursorX = _carriageXController.value;
                            final carriageGeom = CarriageGeometry.resolve(
                              cursorX: cursorX,
                              stageWidth: stageWidth,
                            );
                            final effectiveScrollY =
                                _paperScrollController.value -
                                    _manualOffsetController.value;
                            final daylight = _daylightController.value;

                            return Stack(
                              clipBehavior: Clip.none,
                              children: <Widget>[
                                Positioned.fill(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _focusNode.requestFocus(),
                                    onVerticalDragUpdate:
                                        _handlePaperVerticalDrag,
                                    child: CurvedPaperCanvas(
                                      layout: layout,
                                      lampSettings: _settings,
                                      daylightFactor: daylight,
                                      emitterX: carriageGeom.emitterX,
                                      paperTopY: paperTopY,
                                      railY: railY,
                                      leftMargin: _leftMargin,
                                      lineHeight: _lineHeight,
                                      effectiveScrollY: effectiveScrollY,
                                      textStyle: _paperTextStyle,
                                      isEmpty: _textController.text.isEmpty,
                                      paperShaderProgram: _paperShaderProgram,
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CarriageRailAssembly(
                                      railY: railY,
                                      cursorX: cursorX,
                                      strikeProgress: _tBarController.value,
                                      lightIntensity: _settings.lightIntensity,
                                      isTypingActive: _isTypingActive,
                                      keyPulse: _keyPulseController.value,
                                      isMarginWarning: isMarginWarning,
                                      returnLedGlow: _returnLedController.value,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 6,
                                  child: LightingControlDeck(
                                    settings: _settings,
                                    daylightFactor: daylight,
                                    onSettingsChanged: _updateLampSettings,
                                    onDetentTick:
                                        _soundService.playSliderDetent,
                                    onToggleDaylight: _toggleDaylightMode,
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(int charCount) {
    final nearLimit = charCount >= TypewriterTheme.maxCharacters - 100;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 4),
      child: Row(
        children: <Widget>[
          IconButton(
            key: const Key('typewriter_back_button'),
            tooltip: 'Save & Return',
            onPressed: _saving ? null : () => _saveToDiary(popAfter: true),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: TypewriterTheme.chromeLight,
              size: 21,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _titleController,
              style: TypewriterTheme.typewriterStyle(
                fontSize: 14,
                color: TypewriterTheme.chromeLight,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                hintText: 'Untitled manuscript...',
                hintStyle: TypewriterTheme.typewriterStyle(
                  fontSize: 13.5,
                  color: TypewriterTheme.chromeMuted,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            tooltip: _settings.soundEnabled ? 'Mute Mechanical Sound' : 'Unmute Mechanical Sound',
            onPressed: () {
              _updateLampSettings(
                _settings.copyWith(soundEnabled: !_settings.soundEnabled),
              );
            },
            icon: Icon(
              _settings.soundEnabled
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              color: TypewriterTheme.chromeMuted,
              size: 19,
            ),
          ),
          IconButton(
            tooltip: 'Open in Rich Editor (Photos/Audio)',
            onPressed: _handoffToRichEditor,
            icon: const Icon(
              Icons.edit_note_rounded,
              color: TypewriterTheme.chromeMuted,
              size: 20,
            ),
          ),
          Text(
            TypewriterTheme.formatCharCounter(charCount),
            key: const Key('editor_char_counter'),
            style: TypewriterTheme.typewriterStyle(
              fontSize: 11.5,
              color: nearLimit
                  ? TypewriterTheme.ledAmber
                  : TypewriterTheme.chromeMuted,
              height: 1.2,
              tabularFigures: true,
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFA67C45),
              foregroundColor: const Color(0xFF171512),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            onPressed: _saving ? null : () => _saveToDiary(popAfter: true),
            child: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    'Save',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
          ),
        ],
      ),
    );
  }
}
