import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Relationship tone for the customizable AI diary companion.
enum CompanionRelationshipStyle {
  warmFriend(
    'Best Friend',
    'Warm, supportive, conversational, and encouraging like a close lifelong friend.',
  ),
  lovingPartner(
    'Loving Partner',
    'Affectionate, deeply caring, attentive, and emotionally present like a devoted partner.',
  ),
  gentleMentor(
    'Gentle Mentor',
    'Wise, reflective, calm, and thoughtful like a trusted life mentor.',
  ),
  calmListener(
    'Calm Listener',
    'Quiet, grounding, non-judgmental, and empathetic like a peaceful sanctuary.',
  );

  const CompanionRelationshipStyle(this.label, this.promptInstruction);
  final String label;
  final String promptInstruction;
}

/// Customizable AI Companion persona (defaults to Safina).
class CompanionProfile {
  const CompanionProfile({
    this.name = 'Safina',
    this.relationshipStyle = CompanionRelationshipStyle.warmFriend,
    this.userNickname = '',
    this.customMemories = const [],
    this.webSearchEnabled = true,
  });

  final String name;
  final CompanionRelationshipStyle relationshipStyle;
  final String userNickname;
  final List<String> customMemories;
  final bool webSearchEnabled;

  String get effectiveName => name.trim().isEmpty ? 'Safina' : name.trim();

  CompanionProfile copyWith({
    String? name,
    CompanionRelationshipStyle? relationshipStyle,
    String? userNickname,
    List<String>? customMemories,
    bool? webSearchEnabled,
  }) {
    return CompanionProfile(
      name: name ?? this.name,
      relationshipStyle: relationshipStyle ?? this.relationshipStyle,
      userNickname: userNickname ?? this.userNickname,
      customMemories: customMemories ?? this.customMemories,
      webSearchEnabled: webSearchEnabled ?? this.webSearchEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'relationshipStyle': relationshipStyle.name,
        'userNickname': userNickname,
        'customMemories': customMemories,
        'webSearchEnabled': webSearchEnabled,
      };

  factory CompanionProfile.fromJson(Map<String, dynamic> json) {
    CompanionRelationshipStyle style = CompanionRelationshipStyle.warmFriend;
    try {
      if (json['relationshipStyle'] is String) {
        style = CompanionRelationshipStyle.values
            .byName(json['relationshipStyle'] as String);
      }
    } catch (_) {}
    final rawMemories = json['customMemories'];
    final memories = rawMemories is List
        ? rawMemories.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
        : const <String>[];
    return CompanionProfile(
      name: (json['name'] as String?) ?? 'Safina',
      relationshipStyle: style,
      userNickname: (json['userNickname'] as String?) ?? '',
      customMemories: memories,
      webSearchEnabled: (json['webSearchEnabled'] as bool?) ?? true,
    );
  }

  static const String storageKey = 'dear_diary.companion_profile_v1';

  static Future<CompanionProfile> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return const CompanionProfile();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CompanionProfile.fromJson(decoded);
      }
    } catch (_) {}
    return const CompanionProfile();
  }

  Future<void> saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(toJson()));
  }
}

