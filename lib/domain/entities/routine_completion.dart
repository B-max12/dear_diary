/// One completion record for a (task, date) pair (spec §33).
/// A single row toggles its [completed] flag — never duplicated.
class RoutineCompletion {
  const RoutineCompletion({
    required this.id,
    required this.userId,
    required this.taskId,
    required this.date,
    required this.completed,
    this.completedAt,
  });

  final String id;
  final String userId;
  final String taskId;

  /// Date-only (ISO semantics).
  final DateTime date;

  final bool completed;
  final DateTime? completedAt;

  @override
  bool operator ==(Object other) =>
      other is RoutineCompletion && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
