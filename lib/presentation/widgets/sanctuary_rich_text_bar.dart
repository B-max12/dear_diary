import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../core/utils/letter_cipher.dart';
import 'text_color_picker_sheet.dart';

Color? _parseHexColor(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  } else if (clean.length == 8) {
    final val = int.tryParse(clean, radix: 16);
    if (val != null) return Color(val);
  }
  return null;
}

/// Native `TextEditingController` subclass with built-in Undo/Redo history and
/// live WYSIWYG inline/block rich formatting rendering right inside `TextField`.
///
/// Preserves 100% genuine `EditableText` / `RenderEditable` caret geometry so
/// Jade Serenity's calligraphy pen, Storybook's feather quill, Urdu/English
/// IME composition, and selection handles remain pixel-accurate.
class StyledDiaryTextController extends TextEditingController {
  StyledDiaryTextController({super.text}) {
    _history.add(value);
    _historyIndex = 0;
    addListener(_recordHistory);
  }

  final List<TextEditingValue> _history = <TextEditingValue>[];
  int _historyIndex = 0;
  bool _suppressHistory = false;
  String? _activeColorHex;

  String? get activeColorHex => _activeColorHex;

  set activeColorHex(String? hex) {
    if (_activeColorHex == hex) return;
    _activeColorHex = hex;
    notifyListeners();
  }

  bool get canUndo => _historyIndex > 0;
  bool get canRedo => _historyIndex < _history.length - 1;

  void _recordHistory() {
    if (_suppressHistory) return;
    if (_history.isNotEmpty && _history[_historyIndex].text == value.text) {
      return;
    }
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }
    _history.add(value);
    if (_history.length > 80) {
      _history.removeAt(0);
    }
    _historyIndex = _history.length - 1;
  }

  void undo() {
    if (!canUndo) return;
    _suppressHistory = true;
    _historyIndex--;
    value = _history[_historyIndex];
    _suppressHistory = false;
  }

  void redo() {
    if (!canRedo) return;
    _suppressHistory = true;
    _historyIndex++;
    value = _history[_historyIndex];
    _suppressHistory = false;
  }

  void resetHistoryWith(String newText) {
    _suppressHistory = true;
    text = newText;
    _history
      ..clear()
      ..add(value);
    _historyIndex = 0;
    _suppressHistory = false;
  }

  /// Wraps active selection (or inserts pair at caret) for inline styles.
  void applyInline(String prefix, String suffix) {
    final val = value;
    final raw = val.text;
    final sel = val.selection.isValid
        ? val.selection
        : TextSelection.collapsed(offset: raw.length);
    final start = sel.start.clamp(0, raw.length);
    final end = sel.end.clamp(start, raw.length);
    final selected = raw.substring(start, end);
    // Toggle off if already wrapped
    if (selected.startsWith(prefix) &&
        selected.endsWith(suffix) &&
        selected.length >= prefix.length + suffix.length) {
      final inner = selected.substring(prefix.length, selected.length - suffix.length);
      final next = raw.replaceRange(start, end, inner);
      value = TextEditingValue(
        text: next,
        selection: TextSelection(baseOffset: start, extentOffset: start + inner.length),
      );
      return;
    }
    final replacement = '$prefix$selected$suffix';
    final nextText = raw.replaceRange(start, end, replacement);
    final nextCursor = selected.isEmpty ? start + prefix.length : start + replacement.length;
    value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextCursor),
    );
  }

  /// Inserts or toggles a line-start block marker (`# `, `## `, `> `, `• `, `1. `, `☐ `).
  void applyLinePrefix(String marker, {bool standaloneBlock = false}) {
    final val = value;
    final raw = val.text;
    final offset = val.selection.isValid
        ? val.selection.baseOffset.clamp(0, raw.length)
        : raw.length;
    if (standaloneBlock) {
      final insertion = (offset > 0 && raw[offset - 1] != '\n')
          ? '\n$marker\n'
          : '$marker\n';
      final next = raw.replaceRange(offset, offset, insertion);
      value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: offset + insertion.length),
      );
      return;
    }
    final lineStart = offset == 0 ? 0 : (raw.lastIndexOf('\n', offset - 1) + 1);
    final lineTail = raw.substring(lineStart);
    if (lineTail.startsWith(marker)) {
      final next = raw.replaceRange(lineStart, lineStart + marker.length, '');
      value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(
          offset: (offset - marker.length).clamp(lineStart, next.length),
        ),
      );
    } else {
      final next = raw.replaceRange(lineStart, lineStart, marker);
      value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: offset + marker.length),
      );
    }
  }

  /// Strips inline/block formatting markers from the selection or current line.
  void clearFormatting() {
    final val = value;
    final raw = val.text;
    final sel = val.selection.isValid
        ? val.selection
        : TextSelection.collapsed(offset: raw.length);
    final start = sel.start.clamp(0, raw.length);
    final end = sel.end.clamp(start, raw.length);
    if (end > start) {
      var chunk = raw.substring(start, end);
      chunk = chunk
          .replaceAll('**', '')
          .replaceAll('__', '')
          .replaceAll('~~', '')
          .replaceAll('*', '');
      final next = raw.replaceRange(start, end, chunk);
      value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: start + chunk.length),
      );
    } else {
      final lineStart = start == 0 ? 0 : (raw.lastIndexOf('\n', start - 1) + 1);
      final lineEndIdx = raw.indexOf('\n', lineStart);
      final lineEnd = lineEndIdx == -1 ? raw.length : lineEndIdx;
      var line = raw.substring(lineStart, lineEnd);
      line = line
          .replaceFirst(RegExp(r'^(#{1,3}\s+|>\s+|•\s+|\d+\.\s+|☐\s+|☑\s+)'), '')
          .replaceAll('**', '')
          .replaceAll('__', '')
          .replaceAll('~~', '')
          .replaceAll('*', '');
      final next = raw.replaceRange(lineStart, lineEnd, line);
      value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: lineStart + line.length),
      );
    }
    _activeColorHex = null;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = (style ?? const TextStyle()).copyWith(
      color: _activeColorHex != null
          ? _parseHexColor(_activeColorHex) ?? style?.color
          : style?.color,
    );
    // While actively composing IME text, defer to Flutter's default composing underline
    // so Android/Urdu IME composition never glitches.
    if (withComposing &&
        value.composing.isValid &&
        !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: base,
        withComposing: withComposing,
      );
    }

    final text = value.text;
    if (text.isEmpty) {
      return TextSpan(style: base, text: '');
    }

    final spans = <InlineSpan>[];
    final lines = text.split('\n');
    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      var lineStyle = base;
      if (line.startsWith('## ')) {
        lineStyle = base.copyWith(
          fontSize: (base.fontSize ?? 16) * 1.18,
          fontWeight: FontWeight.w700,
        );
      } else if (line.startsWith('# ')) {
        lineStyle = base.copyWith(
          fontSize: (base.fontSize ?? 16) * 1.34,
          fontWeight: FontWeight.w800,
        );
      } else if (line.startsWith('> ')) {
        lineStyle = base.copyWith(
          fontStyle: FontStyle.italic,
          color: base.color?.withValues(alpha: 0.78),
        );
      } else if (line.trim() == '---') {
        lineStyle = base.copyWith(
          color: base.color?.withValues(alpha: 0.4),
          letterSpacing: 4,
        );
      }
      _appendInlineSpans(line, lineStyle, spans);
      if (li < lines.length - 1) {
        spans.add(TextSpan(text: '\n', style: base));
      }
    }
    return TextSpan(style: base, children: spans);
  }

  static final RegExp _inlineTokenRe = RegExp(
    r'(\*\*[^*]+\*\*|__[^_]+__|~~[^~]+~~|\*[^*\n]+\*|\[🔒[^\]]+\])',
  );

  void _appendInlineSpans(
    String line,
    TextStyle lineStyle,
    List<InlineSpan> out,
  ) {
    var cursor = 0;
    for (final match in _inlineTokenRe.allMatches(line)) {
      if (match.start > cursor) {
        out.add(TextSpan(text: line.substring(cursor, match.start), style: lineStyle));
      }
      final tok = match.group(0)!;
      final markerColor = lineStyle.color?.withValues(alpha: 0.28);
      if (tok.startsWith('**') && tok.endsWith('**')) {
        out.add(TextSpan(text: '**', style: lineStyle.copyWith(color: markerColor)));
        out.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: lineStyle.copyWith(fontWeight: FontWeight.w800),
        ));
        out.add(TextSpan(text: '**', style: lineStyle.copyWith(color: markerColor)));
      } else if (tok.startsWith('__') && tok.endsWith('__')) {
        out.add(TextSpan(text: '__', style: lineStyle.copyWith(color: markerColor)));
        out.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: lineStyle.copyWith(decoration: TextDecoration.underline),
        ));
        out.add(TextSpan(text: '__', style: lineStyle.copyWith(color: markerColor)));
      } else if (tok.startsWith('~~') && tok.endsWith('~~')) {
        out.add(TextSpan(text: '~~', style: lineStyle.copyWith(color: markerColor)));
        out.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: lineStyle.copyWith(decoration: TextDecoration.lineThrough),
        ));
        out.add(TextSpan(text: '~~', style: lineStyle.copyWith(color: markerColor)));
      } else if (tok.startsWith('*') && tok.endsWith('*')) {
        out.add(TextSpan(text: '*', style: lineStyle.copyWith(color: markerColor)));
        out.add(TextSpan(
          text: tok.substring(1, tok.length - 1),
          style: lineStyle.copyWith(fontStyle: FontStyle.italic),
        ));
        out.add(TextSpan(text: '*', style: lineStyle.copyWith(color: markerColor)));
      } else if (tok.startsWith('[🔒')) {
        out.add(TextSpan(
          text: tok,
          style: lineStyle.copyWith(
            fontWeight: FontWeight.w700,
            backgroundColor: const Color(0x28D4AF37),
          ),
        ));
      } else {
        out.add(TextSpan(text: tok, style: lineStyle));
      }
      cursor = match.end;
    }
    if (cursor < line.length) {
      out.add(TextSpan(text: line.substring(cursor), style: lineStyle));
    }
  }
}

/// Complete Classic-parity Rich-Text & Media Formatting Toolbar for ALL UIs
/// (Storybook, Typewriter, Ethereal Glass, Jade Serenity, My World).
///
/// Mirrors every single capability of Classic's [RichTextToolbar]:
/// Stamp/Wax Seal, Pin GPS Location, StoryPad Templates, Unified Media Attach
/// (Gallery, Camera, Video, Record Voice, Upload Audio, Upload Document),
/// Lock Secret Note, Undo/Redo, Bold, Italic, Underline, Strikethrough,
/// Text Color Picker, H1, H2, Quote, Bullet List, Numbered List, Checklist,
/// Align Left/Center/Right, LTR/RTL Direction, Language/Script Selector,
/// Insert Divider, and Clear Formatting.
class SanctuaryClassicRichTextBar extends StatelessWidget {
  const SanctuaryClassicRichTextBar({
    super.key,
    required this.controller,
    required this.tokens,
    required this.isNight,
    required this.reduceBlur,
    this.isStamped = false,
    this.textAlign = TextAlign.start,
    this.textDirection = TextDirection.ltr,
    this.onTextAlignChanged,
    this.onDirectionChanged,
    this.onLanguageSelected,
    this.onStamp,
    this.onPinLocation,
    this.onPickTemplate,
    this.onPickPhoto,
    this.onRecordAudio,
    this.onPickAudio,
    this.onPickVideo,
    this.onPickDocument,
    this.onContentMutated,
  });

  final StyledDiaryTextController controller;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final bool reduceBlur;
  final bool isStamped;
  final TextAlign textAlign;
  final TextDirection textDirection;
  final ValueChanged<TextAlign>? onTextAlignChanged;
  final ValueChanged<TextDirection>? onDirectionChanged;
  final ValueChanged<String>? onLanguageSelected;
  final VoidCallback? onStamp;
  final VoidCallback? onPinLocation;
  final VoidCallback? onPickTemplate;
  final Future<void> Function(ImageSource source)? onPickPhoto;
  final Future<void> Function()? onRecordAudio;
  final Future<void> Function()? onPickAudio;
  final Future<void> Function()? onPickVideo;
  final Future<void> Function()? onPickDocument;
  final VoidCallback? onContentMutated;

  Future<void> _handleLockNote(BuildContext context) async {
    final sel = controller.selection;
    final raw = controller.text;
    if (sel.isValid && !sel.isCollapsed && sel.end <= raw.length) {
      final selectedText = raw.substring(sel.start, sel.end).trim();
      if (selectedText.isNotEmpty) {
        final encrypted = LetterCipher.encrypt(selectedText, 'user');
        final marker = '[🔒 Locked:$encrypted]';
        controller.value = TextEditingValue(
          text: raw.replaceRange(sel.start, sel.end, marker),
          selection: TextSelection.collapsed(offset: sel.start + marker.length),
        );
        onContentMutated?.call();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Selected text encrypted and locked.'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
    }

    final noteCtrl = TextEditingController();
    final secret = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lock_outline, size: 20),
            SizedBox(width: 8),
            Text('Lock Secret Note'),
          ],
        ),
        content: TextField(
          controller: noteCtrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Your confidential secret...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(noteCtrl.text.trim()),
            child: const Text('Lock & Insert'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
    if (secret != null && secret.isNotEmpty) {
      final encrypted = LetterCipher.encrypt(secret, 'user');
      final marker = '[🔒 Locked:$encrypted] ';
      final pos = controller.selection.isValid
          ? controller.selection.baseOffset.clamp(0, controller.text.length)
          : controller.text.length;
      controller.value = TextEditingValue(
        text: controller.text.replaceRange(pos, pos, marker),
        selection: TextSelection.collapsed(offset: pos + marker.length),
      );
      onContentMutated?.call();
    }
  }

  void _openUnifiedAttachSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (onPickPhoto != null) ...[
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: tokens.primaryAccent),
                title: Text('Select from Gallery', style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickPhoto!(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_camera_outlined, color: tokens.primaryAccent),
                title: Text('Take Photo', style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickPhoto!(ImageSource.camera);
                },
              ),
            ],
            if (onPickVideo != null)
              ListTile(
                leading: Icon(Icons.videocam_outlined, color: tokens.primaryAccent),
                title: Text('Attach Video', style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickVideo!();
                },
              ),
            if (onRecordAudio != null)
              ListTile(
                leading: Icon(Icons.mic_none_outlined, color: tokens.primaryAccent),
                title: Text('Record Voice', style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onRecordAudio!();
                },
              ),
            if (onPickAudio != null)
              ListTile(
                leading: Icon(Icons.audio_file_outlined, color: tokens.primaryAccent),
                title: Text('Upload Audio', style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickAudio!();
                },
              ),
            if (onPickDocument != null)
              ListTile(
                leading: Icon(Icons.attach_file_rounded, color: tokens.primaryAccent),
                title: Text(
                  'Upload Document (PDF, Word, Excel…)',
                  style: TextStyle(color: tokens.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onPickDocument!();
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openLanguageSheet(BuildContext context) {
    const langs = [
      ('en', 'English (LTR)'),
      ('ur', 'اردو · Urdu (RTL)'),
      ('ar', 'العربية · Arabic (RTL)'),
      ('es', 'Español (LTR)'),
      ('fr', 'Français (LTR)'),
      ('hi', 'हिन्दी (LTR)'),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: tokens.surface,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (code, label) in langs)
              ListTile(
                leading: Icon(Icons.translate_rounded, color: tokens.primaryAccent),
                title: Text(label, style: TextStyle(color: tokens.textPrimary)),
                onTap: () {
                  Navigator.pop(ctx);
                  onLanguageSelected?.call(code);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goldColor = isNight ? const Color(0xFFD4AF37) : const Color(0xFFB45309);
    if (isStamped) {
      return Container(
        key: const Key('editor_rich_text_bar'),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: goldColor.withValues(alpha: 0.12),
          border: Border(top: BorderSide(color: goldColor.withValues(alpha: 0.35))),
        ),
        child: Row(
          children: [
            Icon(Icons.shield_rounded, size: 18, color: goldColor),
            const SizedBox(width: 8),
            Text(
              '✦ Wax Sealed & Lifetime Preserved (Read-Only) ✦',
              style: TextStyle(
                color: goldColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      );
    }

    final iconColor = tokens.textPrimary;
    final activeBg = tokens.primaryAccent.withValues(alpha: 0.18);

    Widget btn({
      Key? key,
      required IconData icon,
      required String tooltip,
      required VoidCallback? onTap,
      bool selected = false,
      Color? tint,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: selected ? activeBg : Colors.transparent,
            ),
            child: Icon(
              icon,
              size: 18,
              color: onTap == null
                  ? iconColor.withValues(alpha: 0.32)
                  : (selected ? tokens.primaryAccent : (tint ?? iconColor)),
            ),
          ),
        ),
      );
    }

    Widget div() => Container(
          width: 1,
          height: 20,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          color: tokens.border.withValues(alpha: 0.55),
        );

    final bar = Container(
      key: const Key('editor_rich_text_bar'),
      decoration: BoxDecoration(
        color: tokens.isGlass
            ? (reduceBlur
                ? tokens.dockStart.withValues(alpha: 0.96)
                : tokens.dockStart.withValues(alpha: 0.78))
            : tokens.surfaceSecondary,
        border: Border(
          top: BorderSide(color: tokens.border.withValues(alpha: 0.55)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 46,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final activeColor =
                  _parseHexColor(controller.activeColorHex);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    if (onStamp != null) ...[
                      btn(
                        key: const Key('editor_rich_stamp'),
                        icon: Icons.shield_outlined,
                        tooltip: 'Stamp & Seal Entry (Permanent Read-Only)',
                        tint: const Color(0xFF9F1239),
                        onTap: onStamp,
                      ),
                      div(),
                    ],
                    if (onPinLocation != null) ...[
                      btn(
                        key: const Key('editor_rich_location'),
                        icon: Icons.pin_drop_outlined,
                        tooltip: 'Pin GPS Location & Add to Footsteps Map',
                        tint: tokens.primaryAccent,
                        onTap: onPinLocation,
                      ),
                      div(),
                    ],
                    if (onPickTemplate != null) ...[
                      btn(
                        key: const Key('editor_rich_template'),
                        icon: Icons.auto_stories_outlined,
                        tooltip: 'Insert Writing Template',
                        tint: tokens.primaryAccent,
                        onTap: onPickTemplate,
                      ),
                      div(),
                    ],
                    if (onPickPhoto != null ||
                        onRecordAudio != null ||
                        onPickAudio != null ||
                        onPickVideo != null ||
                        onPickDocument != null) ...[
                      btn(
                        key: const Key('editor_rich_attach'),
                        icon: Icons.attach_file_rounded,
                        tooltip: 'Attach Photo, Video, Audio or Document',
                        tint: tokens.primaryAccent,
                        onTap: () => _openUnifiedAttachSheet(context),
                      ),
                      div(),
                    ],
                btn(
                  icon: Icons.lock_outline,
                  tooltip: 'Lock confidential block',
                  onTap: () => _handleLockNote(context),
                ),
                div(),
                btn(
                  icon: Icons.undo,
                  tooltip: 'Undo',
                  onTap: controller.canUndo
                      ? () {
                          controller.undo();
                          onContentMutated?.call();
                        }
                      : null,
                ),
                btn(
                  icon: Icons.redo,
                  tooltip: 'Redo',
                  onTap: controller.canRedo
                      ? () {
                          controller.redo();
                          onContentMutated?.call();
                        }
                      : null,
                ),
                div(),
                btn(
                  icon: Icons.format_bold,
                  tooltip: 'Bold',
                  onTap: () {
                    controller.applyInline('**', '**');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_italic,
                  tooltip: 'Italic',
                  onTap: () {
                    controller.applyInline('*', '*');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_underlined,
                  tooltip: 'Underline',
                  onTap: () {
                    controller.applyInline('__', '__');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_strikethrough,
                  tooltip: 'Strikethrough',
                  onTap: () {
                    controller.applyInline('~~', '~~');
                    onContentMutated?.call();
                  },
                ),
                Tooltip(
                  message: 'Text color',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      TextColorPickerSheet.show(
                        context: context,
                        currentColorHex: controller.activeColorHex,
                        onColorSelected: (hex) {
                          controller.activeColorHex = hex;
                          onContentMutated?.call();
                        },
                      );
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.format_color_text_rounded,
                            size: 16,
                            color: activeColor ?? iconColor,
                          ),
                          Container(
                            width: 14,
                            height: 2.5,
                            color: activeColor ?? tokens.primaryAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                div(),
                btn(
                  icon: Icons.title,
                  tooltip: 'Heading 1',
                  onTap: () {
                    controller.applyLinePrefix('# ');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_size,
                  tooltip: 'Heading 2',
                  onTap: () {
                    controller.applyLinePrefix('## ');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_quote,
                  tooltip: 'Quote',
                  onTap: () {
                    controller.applyLinePrefix('> ');
                    onContentMutated?.call();
                  },
                ),
                div(),
                btn(
                  icon: Icons.format_list_bulleted,
                  tooltip: 'Bullet list',
                  onTap: () {
                    controller.applyLinePrefix('• ');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_list_numbered,
                  tooltip: 'Numbered list',
                  onTap: () {
                    controller.applyLinePrefix('1. ');
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.check_box_outlined,
                  tooltip: 'Checklist',
                  onTap: () {
                    controller.applyLinePrefix('☐ ');
                    onContentMutated?.call();
                  },
                ),
                div(),
                btn(
                  icon: Icons.format_align_left,
                  tooltip: 'Align left',
                  selected: textAlign == TextAlign.left ||
                      (textAlign == TextAlign.start &&
                          textDirection == TextDirection.ltr),
                  onTap: () => onTextAlignChanged?.call(TextAlign.left),
                ),
                btn(
                  icon: Icons.format_align_center,
                  tooltip: 'Align center',
                  selected: textAlign == TextAlign.center,
                  onTap: () => onTextAlignChanged?.call(TextAlign.center),
                ),
                btn(
                  icon: Icons.format_align_right,
                  tooltip: 'Align right',
                  selected: textAlign == TextAlign.right ||
                      (textAlign == TextAlign.start &&
                          textDirection == TextDirection.rtl),
                  onTap: () => onTextAlignChanged?.call(TextAlign.right),
                ),
                div(),
                btn(
                  icon: textDirection == TextDirection.rtl
                      ? Icons.format_textdirection_r_to_l
                      : Icons.format_textdirection_l_to_r,
                  tooltip: textDirection == TextDirection.rtl
                      ? 'Direction: RTL (Urdu / Arabic)'
                      : 'Direction: LTR (English)',
                  selected: textDirection == TextDirection.rtl,
                  onTap: () => onDirectionChanged?.call(
                    textDirection == TextDirection.rtl
                        ? TextDirection.ltr
                        : TextDirection.rtl,
                  ),
                ),
                btn(
                  icon: Icons.translate_rounded,
                  tooltip: 'Language / Script',
                  onTap: () => _openLanguageSheet(context),
                ),
                div(),
                btn(
                  icon: Icons.horizontal_rule,
                  tooltip: 'Insert divider',
                  onTap: () {
                    controller.applyLinePrefix('---', standaloneBlock: true);
                    onContentMutated?.call();
                  },
                ),
                btn(
                  icon: Icons.format_clear,
                  tooltip: 'Clear formatting',
                  onTap: () {
                    controller.clearFormatting();
                    onContentMutated?.call();
                  },
                ),
              ],
            ),
          );
        },
          ),
        ),
      ),
    );

    if (!tokens.isGlass || reduceBlur) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: bar,
      ),
    );
  }
}
