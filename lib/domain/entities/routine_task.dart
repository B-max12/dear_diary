/// A recurring routine task (spec §31, §32).
class RoutineTask {
  const RoutineTask({
    required this.id,
    required this.userId,
    required this.title,
    required this.startDate,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.timeOfDay,
    this.repeatRule = 'daily',
    this.endDate,
    this.enabled = true,
  });

  final String id;
  final String userId;
  final String title;
  final String? description;

  /// 'HH:mm' 24-hour, optional.
  final String? timeOfDay;

  /// 'daily' | 'weekdays' (Mon–Fri).
  final String repeatRule;

  /// Date-only (ISO semantics — no timezone component).
  final DateTime startDate;
  final DateTime? endDate;

  final bool enabled;

  final DateTime createdAt;
  final DateTime updatedAt;

  RoutineTask copyWith({
    String? title,
    String? description,
    String? timeOfDay,
    String? repeatRule,
    DateTime? startDate,
    DateTime? endDate,
    bool? enabled,
    DateTime? updatedAt,
  }) {
    return RoutineTask(
      id: id,
      userId: userId,
      title: title ?? this.title,
      description: description ?? this.description,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      repeatRule: repeatRule ?? this.repeatRule,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) => other is RoutineTask && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'RoutineTask($title)';
}
