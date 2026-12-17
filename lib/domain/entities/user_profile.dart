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
    this.birthDate,
    this.gender,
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
  final DateTime? birthDate;
  final String? gender;

  /// Calculates age as `(years, months)` relative to [referenceDate] (default: now).
  static ({int years, int months}) calculateAge(
    DateTime birthDate, [
    DateTime? referenceDate,
  ]) {
    final now = referenceDate ?? DateTime.now();
    var years = now.year - birthDate.year;
    var months = now.month - birthDate.month;
    if (now.day < birthDate.day) {
      months -= 1;
    }
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    if (years < 0) {
      return (years: 0, months: 0);
    }
    return (years: years, months: months);
  }

  /// Formats age in `YYy MMm` / readable years & months format.
  static String formatAgeYearsMonths(
    DateTime birthDate, [
    DateTime? referenceDate,
  ]) {
    final age = calculateAge(birthDate, referenceDate);
    final yLabel = age.years == 1 ? 'yr' : 'yrs';
    final mLabel = age.months == 1 ? 'mo' : 'mos';
    return '${age.years} $yLabel, ${age.months} $mLabel';
  }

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
    DateTime? birthDate,
    bool clearBirthDate = false,
    String? gender,
    bool clearGender = false,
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
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      gender: clearGender ? null : (gender ?? this.gender),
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
      other.caption == caption &&
      other.birthDate == birthDate &&
      other.gender == gender;

  @override
  int get hashCode => Object.hash(
        id,
        email,
        displayName,
        avatarUrl,
        bio,
        caption,
        birthDate,
        gender,
      );

  @override
  String toString() => 'UserProfile($email, $displayName)';
}
