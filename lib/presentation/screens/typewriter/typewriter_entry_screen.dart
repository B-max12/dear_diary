import 'package:flutter/material.dart';

import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../diary/sanctuary_entry_editor_screen.dart';

/// Typewriter New / Edit Entry screen backed by [SanctuaryEntryEditorScreen]
/// with [SanctuaryThemeId.typewriter] forced so T1–T4 (keyboard reopen,
/// mid-sentence editing, zero Classic fallback, and safe corner bounds) are
/// strictly enforced everywhere Typewriter entries are created or reopened.
class TypewriterEntryScreen extends StatelessWidget {
  const TypewriterEntryScreen({
    super.key,
    this.entryId,
    this.initialDate,
    this.initialMoodId,
    this.initialTitle,
    this.initialContent,
    this.autoFocusKeyboard = false,
  });

  final String? entryId;
  final DateTime? initialDate;
  final String? initialMoodId;
  final String? initialTitle;
  final String? initialContent;
  final bool autoFocusKeyboard;

  @override
  Widget build(BuildContext context) {
    return SanctuaryEntryEditorScreen(
      entryId: entryId,
      forcedThemeId: SanctuaryThemeId.typewriter,
      initialDate: initialDate,
      initialMoodId: initialMoodId,
      initialTitle: initialTitle,
      initialContent: initialContent,
      autoFocusKeyboard: autoFocusKeyboard,
    );
  }
}
