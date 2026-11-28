/// What the AI wants to do to an entry (spec §49).
enum EditAction {
  append,
  changeTitle,
  changeCategory,
  changeMood,
}

/// Lifecycle status of an AI edit proposal.
enum EditStatus {
  pending,
  applied,
  cancelled,
}

/// A structured edit proposed by the AI that requires user confirmation.
class ProposedEdit {
  const ProposedEdit({
    required this.action,
    required this.entryId,
    required this.entryDate,
    this.entryTitle,
    required this.newValue,
    this.explanation,
  });

  final EditAction action;

  /// The target entry (verified to exist before showing the card).
  final String entryId;

  /// ISO 'yyyy-MM-dd' — shown in the confirmation card.
  final String entryDate;
  final String? entryTitle;

  /// The value to apply (text to append, new title, category/mood name).
  final String newValue;

  /// Brief explanation from the AI.
  final String? explanation;

  /// Human-readable action label.
  String get actionLabel => switch (action) {
        EditAction.append => 'Append text',
        EditAction.changeTitle => 'Change title',
        EditAction.changeCategory => 'Change category',
        EditAction.changeMood => 'Change mood',
      };

  factory ProposedEdit.fromJson(Map<String, dynamic> json) {
    return ProposedEdit(
      action: actionFromString(json['action'] as String? ?? ''),
      entryId: json['entryId'] as String? ?? '',
      entryDate: json['entryDate'] as String? ?? '',
      entryTitle: json['entryTitle'] as String?,
      newValue: json['newValue'] as String? ?? '',
      explanation: json['explanation'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'action': action.name,
        'entryId': entryId,
        'entryDate': entryDate,
        'entryTitle': entryTitle,
        'newValue': newValue,
        'explanation': explanation,
      };

  static EditAction actionFromString(String value) => switch (value) {
        'append' => EditAction.append,
        'change_title' || 'changeTitle' => EditAction.changeTitle,
        'change_category' || 'changeCategory' => EditAction.changeCategory,
        'change_mood' || 'changeMood' => EditAction.changeMood,
        _ => EditAction.append,
      };
}
