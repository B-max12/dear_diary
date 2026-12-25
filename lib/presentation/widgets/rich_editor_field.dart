import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../../core/theme/app_colors.dart';
import 'audio_embed.dart';
import 'document_embed.dart';
import 'lock_embed.dart';
import 'photo_embed.dart';
import 'video_embed.dart';

/// Horizontal divider embed (spec §15). Height is quantized to exactly
/// TWO grid slots so the notebook ruling stays in phase past it.
class DividerEmbed extends CustomBlockEmbed {
  DividerEmbed() : super('divider', 'hr');
}

class DividerEmbedBuilder extends EmbedBuilder {
  DividerEmbedBuilder({this.gap = 32});

  final double gap;

  @override
  String get key => 'divider';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    // Total box = 2 slots; the visible 1px line sits at exactly 1 slot.
    return SizedBox(
      height: gap * 2,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const [Divider(thickness: 1)],
      ),
    );
  }
}

/// flutter_quill DRIFT GUARD (Task 08 convention):
/// Everything below touches quill API only inside THIS file.
DefaultStyles _notebookStyles({
  required Color ink,
  required double fontSize,
  required double gap,
}) {
  final body = TextStyle(
    fontFamily: 'serif',
    fontSize: fontSize,
    height: gap / fontSize, // body line box = exactly ONE ruling slot
    color: ink,
  );

  DefaultTextBlockStyle block(
    TextStyle style, {
    double top = 0,
    double bottom = 0,
  }) {
    return DefaultTextBlockStyle(
      style,
      const HorizontalSpacing(0, 0),
      VerticalSpacing(top, bottom),
      const VerticalSpacing(0, 0),
      const BoxDecoration(),
    );
  }

  // Headings: font scaled so the line box = exactly TWO slots.
  final h1 = body.copyWith(
    fontSize: fontSize * 1.5,
    height: (gap * 2) / (fontSize * 1.5),
  );
  final h2 = body.copyWith(
    fontSize: fontSize * 1.25,
    height: (gap * 2) / (fontSize * 1.25),
  );

  return DefaultStyles(
    paragraph: block(body),
    h1: block(h1, top: gap, bottom: gap),
    h2: block(h2, top: gap, bottom: gap),
    lists: DefaultListBlockStyle(
      body,
      const HorizontalSpacing(0, 0),
      const VerticalSpacing(0, 0),
      const VerticalSpacing(0, 0),
      const BoxDecoration(),
      null,
    ),
  );
}

/// Thin wrapper around flutter_quill's editor (isolated quill surface).
class RichEditorField extends StatelessWidget {
  const RichEditorField({
    super.key,
    required this.controller,
    this.focusNode,
    this.scrollController,
    this.ink = AppColors.ink,
    this.fontSize = 16,
    this.lineGap,
    this.marginX = 72,
    this.paddingTop = 20,
    this.textDirection = TextDirection.ltr,
    this.scrollable = true,
  });

  final QuillController controller;
  final FocusNode? focusNode;
  final ScrollController? scrollController;

  /// Default writing ink (spec §19) — inline color spans may override.
  final Color ink;

  /// Body font size; the ruling gap is derived from it.
  final double fontSize;
  final double? lineGap;

  /// Left margin (vertical line sits at [marginX], text starts after).
  final double marginX;

  /// Top padding — MUST match NotebookPaper.paddingTop for grid phase.
  final double paddingTop;

  /// Layout text direction (LTR for English/Latin/Chinese, RTL for Urdu/Arabic).
  final TextDirection textDirection;

  /// When false, renders non-scrollably inside an outer scroll view (e.g.
  /// sealed read-only entries so the wax seal sits cleanly below the last line).
  final bool scrollable;

  double get effectiveLineGap => lineGap ?? fontSize * 2.0;

  @override
  Widget build(BuildContext context) {
    final gap = effectiveLineGap;
    final isRtl = textDirection == TextDirection.rtl;
    final padding = isRtl
        ? EdgeInsets.fromLTRB(20, paddingTop, marginX + 12, 96)
        : EdgeInsets.fromLTRB(marginX + 12, paddingTop, 20, 96);

    // System text-scaling is clamped INSIDE the editor only: a scaled
    // font would break the ruling grid. Our own S/M/L size setting
    // provides controlled scaling that rescales the grid (assumption 2).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.0,
      child: Directionality(
        textDirection: textDirection,
        child: QuillEditor.basic(
          controller: controller,
          focusNode: focusNode,
          scrollController: scrollable ? scrollController : null,
          config: QuillEditorConfig(
            padding: scrollable
                ? padding
                : EdgeInsets.fromLTRB(
                    isRtl ? 20 : marginX + 12,
                    paddingTop,
                    isRtl ? marginX + 12 : 20,
                    12,
                  ),
            scrollable: scrollable,
            expands: false,
            autoFocus: false,
            showCursor: true,
            enableInteractiveSelection: true,
            enableSelectionToolbar: true,
            embedBuilders: [
              DividerEmbedBuilder(gap: gap),
              DearPhotoEmbedBuilder(gap: gap),
              DearAudioEmbedBuilder(gap: gap),
              DearVideoEmbedBuilder(gap: gap),
              DearDocEmbedBuilder(gap: gap),
              DearLockEmbedBuilder(controller: controller, gap: gap),
            ],
            customStyles: _notebookStyles(
              ink: ink,
              fontSize: fontSize,
              gap: gap,
            ),
          ),
        ),
      ),
    );
  }
}
