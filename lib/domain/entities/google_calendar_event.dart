class GoogleCalendarEvent {
  const GoogleCalendarEvent({
    required this.id,
    required this.title,
    this.description,
    this.location,
    required this.startTime,
    required this.endTime,
    this.isAllDay = false,
    this.htmlLink,
  });

  final String id;
  final String title;
  final String? description;
  final String? location;
  final DateTime startTime;
  final DateTime endTime;
  final bool isAllDay;
  final String? htmlLink;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'location': location,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'isAllDay': isAllDay,
      'htmlLink': htmlLink,
    };
  }

  factory GoogleCalendarEvent.fromMap(Map<String, dynamic> map) {
    return GoogleCalendarEvent(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Untitled Event',
      description: map['description'] as String?,
      location: map['location'] as String?,
      startTime: DateTime.tryParse(map['startTime'] as String? ?? '') ?? DateTime.now(),
      endTime: DateTime.tryParse(map['endTime'] as String? ?? '') ?? DateTime.now().add(const Duration(hours: 1)),
      isAllDay: map['isAllDay'] as bool? ?? false,
      htmlLink: map['htmlLink'] as String?,
    );
  }
}
