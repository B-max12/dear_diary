/// Tri-state patch field for partial updates:
///  - absent → leave the column unchanged
///  - set    → write [value]
///  - clear  → write NULL
///
/// This solves the old "null means unchanged" problem, which made it
/// impossible to CLEAR a category or mood from an entry.
class FieldPatch<T> {
  const FieldPatch.absent() : this._(false, null);
  const FieldPatch.set(T value) : this._(true, value);
  const FieldPatch.clear() : this._(true, null);
  const FieldPatch._(this.isSet, this.value);

  final bool isSet;
  final T? value;
}

/// Partial update for a diary entry. Only fields whose patch [FieldPatch.isSet]
/// are written; cleared fields are set to null.
class DiaryEntryPatch {
  const DiaryEntryPatch({
    this.entryDate = const FieldPatch.absent(),
    this.title = const FieldPatch.absent(),
    this.categoryId = const FieldPatch.absent(),
    this.moodId = const FieldPatch.absent(),
    this.content = const FieldPatch.absent(),
  });

  final FieldPatch<DateTime> entryDate;
  final FieldPatch<String> title;

  /// Nullable fields — [FieldPatch.clear] sets the column to NULL.
  final FieldPatch<String?> categoryId;
  final FieldPatch<String?> moodId;

  final FieldPatch<String> content;

  /// True when this patch would change nothing.
  bool get isEmpty =>
      !entryDate.isSet &&
      !title.isSet &&
      !categoryId.isSet &&
      !moodId.isSet &&
      !content.isSet;
}
