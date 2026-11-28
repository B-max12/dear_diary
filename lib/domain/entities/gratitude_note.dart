/// A gratitude note dropped into the Gratitude Jar.
class GratitudeNote {
  const GratitudeNote({
    required this.id,
    required this.userId,
    required this.note,
    this.jarId = 'jar_1',
    this.colorCode = 0xFFE5A93C, // Amber Gold
    required this.createdAt,
    this.isOpened = false,
    this.rotation = 0.0,
    this.relativeX = 0.5,
    this.relativeY = 0.5,
  });

  final String id;
  final String userId;
  final String note;
  final String jarId;
  final int colorCode;
  final DateTime createdAt;
  final bool isOpened;
  final double rotation;
  final double relativeX;
  final double relativeY;

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'note': note,
        'jarId': jarId,
        'colorCode': colorCode,
        'createdAt': createdAt.toIso8601String(),
        'isOpened': isOpened,
        'rotation': rotation,
        'relativeX': relativeX,
        'relativeY': relativeY,
      };

  factory GratitudeNote.fromJson(Map<String, dynamic> json) {
    return GratitudeNote(
      id: json['id'] as String,
      userId: json['userId'] as String? ?? '',
      note: json['note'] as String,
      jarId: (json['jarId'] as String?) ?? 'jar_1',
      colorCode: json['colorCode'] as int? ?? 0xFFE5A93C,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isOpened: json['isOpened'] as bool? ?? false,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      relativeX: (json['relativeX'] as num?)?.toDouble() ?? 0.5,
      relativeY: (json['relativeY'] as num?)?.toDouble() ?? 0.5,
    );
  }

  GratitudeNote copyWith({
    String? note,
    String? jarId,
    int? colorCode,
    bool? isOpened,
  }) {
    return GratitudeNote(
      id: id,
      userId: userId,
      note: note ?? this.note,
      jarId: jarId ?? this.jarId,
      colorCode: colorCode ?? this.colorCode,
      createdAt: createdAt,
      isOpened: isOpened ?? this.isOpened,
      rotation: rotation,
      relativeX: relativeX,
      relativeY: relativeY,
    );
  }
}
