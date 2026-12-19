import 'package:flutter/material.dart';

import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../diary/sanctuary_entry_editor_screen.dart';

/// Legacy enum alias kept for backwards compatibility with callers/tests.
enum CalligraphyTool {
  featherQuill('Feather Quill', '🪶'),
  bambooBrush('Bamboo Brush', '🖌️');

  const CalligraphyTool(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Jade Serenity entry screen backed by [SanctuaryEntryEditorScreen] with
/// [SanctuaryThemeId.jadeSerenity] and the caret-replacing animated pen nib.
class CalligraphyEntryScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SanctuaryEntryEditorScreen(
      entryId: entryId,
      forcedThemeId: SanctuaryThemeId.jadeSerenity,
      initialDate: initialDate,
      initialMoodId: initialMoodId,
      initialTitle: initialTitle,
      initialContent: initialContent,
    );
  }
}
