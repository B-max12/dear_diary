class ReminderItem {
  const ReminderItem({
    required this.id,
    required this.title,
    this.notes = '',
    required this.scheduledAt,
    this.isCompleted = false,
    this.snoozeCount = 0,
    required this.createdAt,
    this.hasNotified = false,
  });

  final String id;
  final String title;
  final String notes;
  final DateTime scheduledAt;
  final bool isCompleted;
  final int snoozeCount;
  final DateTime createdAt;
  final bool hasNotified;

  ReminderItem copyWith({
    String? id,
    String? title,
    String? notes,
    DateTime? scheduledAt,
    bool? isCompleted,
    int? snoozeCount,
    DateTime? createdAt,
    bool? hasNotified,
  }) {
    return ReminderItem(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isCompleted: isCompleted ?? this.isCompleted,
      snoozeCount: snoozeCount ?? this.snoozeCount,
      createdAt: createdAt ?? this.createdAt,
      hasNotified: hasNotified ?? this.hasNotified,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'scheduledAt': scheduledAt.toIso8601String(),
        'isCompleted': isCompleted,
        'snoozeCount': snoozeCount,
        'createdAt': createdAt.toIso8601String(),
        'hasNotified': hasNotified,
      };

  factory ReminderItem.fromJson(Map<String, dynamic> json) => ReminderItem(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Reminder',
        notes: json['notes'] as String? ?? '',
        scheduledAt: json['scheduledAt'] != null
            ? DateTime.parse(json['scheduledAt'] as String)
            : DateTime.now().add(const Duration(hours: 1)),
        isCompleted: json['isCompleted'] as bool? ?? false,
        snoozeCount: json['snoozeCount'] as int? ?? 0,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        hasNotified: json['hasNotified'] as bool? ?? false,
      );
}
