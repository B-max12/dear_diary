/// Parameter bundle passed from Voice Journal Mode to EntryEditorScreen.
class VoiceEntryExtra {
  const VoiceEntryExtra({
    this.title,
    this.content,
    this.moodNameHint,
    this.moodId,
    this.categoryNameHint,
    this.categoryId,
    this.audioPath,
  });

  final String? title;
  final String? content;
  final String? moodNameHint;
  final String? moodId;
  final String? categoryNameHint;
  final String? categoryId;
  final String? audioPath;
}
