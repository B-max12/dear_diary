/// A proposed deletion shown to the user for confirmation (spec §50).
/// The AI NEVER deletes — this is just a proposal with buttons.
class ProposedDelete {
  const ProposedDelete({
    required this.entryId,
    required this.entryDate,
    this.entryTitle,
    required this.contentPreview,
  });

  final String entryId;

  /// ISO 'yyyy-MM-dd'.
  final String entryDate;
  final String? entryTitle;

  /// First ~100 chars of content (for the confirmation card).
  final String contentPreview;

  factory ProposedDelete.fromJson(Map<String, dynamic> json) =>
      ProposedDelete(
        entryId: json['entryId'] as String? ?? '',
        entryDate: json['entryDate'] as String? ?? '',
        entryTitle: json['entryTitle'] as String?,
        contentPreview: json['contentPreview'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'entryId': entryId,
        'entryDate': entryDate,
        'entryTitle': entryTitle,
        'contentPreview': contentPreview,
      };
}

/// Status of a proposed deletion (lifecycle).
enum DeleteStatus { pending, trashed, cancelled }
