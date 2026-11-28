/// A mood (spec §8). [icon] is an emoji.
class Mood {
  const Mood({
    required this.id,
    required this.userId,
    required this.name,
    required this.icon,
    this.isDefault = false,
  });

  final String id;
  final String userId;
  final String name;
  final String icon;
  final bool isDefault;

  @override
  bool operator ==(Object other) => other is Mood && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Mood($name)';
}
