/// A user's profile — the domain representation, independent of Supabase (Task 33).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    this.avatarUrl,
    this.bio,
    this.caption,
    this.location,
    this.preferredTheme,
    this.writingStyle,
    this.defaultMood,
    this.defaultCategory,
  });

  final String id;
  final String email;
  final String displayName;
  final String? avatarUrl;
  final String? bio;
  final String? caption;
  final String? location;
  final String? preferredTheme;
  final String? writingStyle;
  final String? defaultMood;
  final String? defaultCategory;

  UserProfile copyWith({
    String? id,
    String? email,
    String? displayName,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? bio,
    String? caption,
    String? location,
    String? preferredTheme,
    String? writingStyle,
    String? defaultMood,
    String? defaultCategory,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      bio: bio ?? this.bio,
      caption: caption ?? this.caption,
      location: location ?? this.location,
      preferredTheme: preferredTheme ?? this.preferredTheme,
      writingStyle: writingStyle ?? this.writingStyle,
      defaultMood: defaultMood ?? this.defaultMood,
      defaultCategory: defaultCategory ?? this.defaultCategory,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.id == id &&
      other.email == email &&
      other.displayName == displayName &&
      other.avatarUrl == avatarUrl &&
      other.bio == bio &&
      other.caption == caption;

  @override
  int get hashCode => Object.hash(id, email, displayName, avatarUrl, bio, caption);

  @override
  String toString() => 'UserProfile($email, $displayName)';
}
