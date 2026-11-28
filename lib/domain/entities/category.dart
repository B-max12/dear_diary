/// A diary category (spec §10).
class Category {
  const Category({
    required this.id,
    required this.userId,
    required this.name,
    this.icon,
    this.color,
    this.isDefault = false,
  });

  final String id;
  final String userId;
  final String name;
  final String? icon;
  final String? color;
  final bool isDefault;

  @override
  bool operator ==(Object other) => other is Category && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Category($name)';
}
