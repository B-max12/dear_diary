/// A letter written to the user's future self, sealed until [unlockDate].
class TimeCapsule {
  const TimeCapsule({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.unlockDate,
    this.isOpened = false,
    this.sealColor = 0xFF9C4A3C, // Wax seal red default
    this.sealInitial = 'D',
    this.recipient = 'My Future Self',
    this.replyContent,
    this.replyDate,
  });

  final String id;
  final String userId;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime unlockDate;
  final bool isOpened;
  final int sealColor;
  final String sealInitial;
  final String recipient;
  final String? replyContent;
  final DateTime? replyDate;

  bool get isUnlockable => DateTime.now().isAfter(unlockDate);

  Duration get timeRemaining {
    final now = DateTime.now();
    if (now.isAfter(unlockDate)) return Duration.zero;
    return unlockDate.difference(now);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'title': title,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'unlockDate': unlockDate.toIso8601String(),
        'isOpened': isOpened,
        'sealColor': sealColor,
        'sealInitial': sealInitial,
        'recipient': recipient,
        'replyContent': replyContent,
        'replyDate': replyDate?.toIso8601String(),
      };

  factory TimeCapsule.fromJson(Map<String, dynamic> json) {
    return TimeCapsule(
      id: json['id'] as String,
      userId: json['userId'] as String? ?? '',
      title: json['title'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      unlockDate: DateTime.parse(json['unlockDate'] as String),
      isOpened: json['isOpened'] as bool? ?? false,
      sealColor: json['sealColor'] as int? ?? 0xFF9C4A3C,
      sealInitial: json['sealInitial'] as String? ?? 'D',
      recipient: json['recipient'] as String? ?? 'My Future Self',
      replyContent: json['replyContent'] as String?,
      replyDate: json['replyDate'] != null ? DateTime.parse(json['replyDate'] as String) : null,
    );
  }

  TimeCapsule copyWith({
    String? title,
    String? content,
    DateTime? unlockDate,
    bool? isOpened,
    int? sealColor,
    String? sealInitial,
    String? recipient,
    String? replyContent,
    DateTime? replyDate,
  }) {
    return TimeCapsule(
      id: id,
      userId: userId,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt,
      unlockDate: unlockDate ?? this.unlockDate,
      isOpened: isOpened ?? this.isOpened,
      sealColor: sealColor ?? this.sealColor,
      sealInitial: sealInitial ?? this.sealInitial,
      recipient: recipient ?? this.recipient,
      replyContent: replyContent ?? this.replyContent,
      replyDate: replyDate ?? this.replyDate,
    );
  }
}
