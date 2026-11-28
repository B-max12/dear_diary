/// A Gratitude Jar container holding up to [maxNotes] (200) blessings.
/// When full, it seals with [endDate] and moves to the side shelf while
/// a new empty jar begins.
class GratitudeJar {
  const GratitudeJar({
    required this.id,
    required this.name,
    required this.startDate,
    this.endDate,
    this.maxNotes = 200,
    this.isCompleted = false,
  });

  static const int defaultMaxNotes = 200;

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime? endDate;
  final int maxNotes;
  final bool isCompleted;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'maxNotes': maxNotes,
        'isCompleted': isCompleted,
      };

  factory GratitudeJar.fromJson(Map<String, dynamic> json) {
    return GratitudeJar(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? 'Gratitude Jar',
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'] as String)
          : null,
      maxNotes: (json['maxNotes'] as int?) ?? defaultMaxNotes,
      isCompleted: (json['isCompleted'] as bool?) ?? false,
    );
  }

  GratitudeJar copyWith({
    String? name,
    DateTime? endDate,
    bool? isCompleted,
  }) {
    return GratitudeJar(
      id: id,
      name: name ?? this.name,
      startDate: startDate,
      endDate: endDate ?? this.endDate,
      maxNotes: maxNotes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

