import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/app_uuid.dart';
import '../../domain/entities/user_profile.dart';
import 'bootstrap_provider.dart';

final localProfileStoreProvider = Provider((ref) => LocalProfileStore());
final sessionProvider = StreamProvider<UserProfile?>((ref) async* {
  yield await ref.watch(localProfileStoreProvider).load();
});

final appLaunchProvider = FutureProvider<void>((ref) async {
  await ref.watch(bootstrapProvider.future);
  await ref.watch(sessionProvider.future);
});

/// Retain the active owner's record IDs when upgrading an existing install.
class LocalProfileStore {
  static const _key = 'dear_diary.local_profile';

  Future<UserProfile> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null) return _decode(jsonDecode(saved) as Map<String, dynamic>);
    UserProfile? previous;
    final legacyKeys = prefs.getKeys().where((k) => k.startsWith('sb-') && k.endsWith('-auth-token')).toList();
    if (legacyKeys.length == 1) {
      try {
        final session = jsonDecode(prefs.getString(legacyKeys.single) ?? '{}');
        final user = session['user'];
        if (user is Map && AppUuid.isValid(user['id'] as String?)) {
          previous = _decode({...?user['user_metadata'] as Map<String, dynamic>?, 'id': user['id']});
        }
      } on FormatException { /* Invalid legacy session. Start a local journal. */ }
    }
    final profile = previous ?? UserProfile(id: AppUuid.generate(), email: '', displayName: 'My journal');
    await updateProfile(profile);
    for (final key in legacyKeys) {
      await prefs.remove(key);
    }
    return profile;
  }

  UserProfile _decode(Map<String, dynamic> data) => UserProfile(
    id: data['id'] as String,
    email: '',
    displayName: data['display_name'] as String? ?? 'My journal',
    avatarUrl: data['avatar_url'] as String?,
    bio: data['bio'] as String?,
    caption: data['caption'] as String?,
    location: data['location'] as String?,
    writingStyle: data['writing_style'] as String?,
    birthDate: data['birth_date'] is String
        ? DateTime.tryParse(data['birth_date'] as String)
        : null,
    gender: data['gender'] as String?,
  );

  Future<void> updateProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    final success = await prefs.setString(_key, jsonEncode({
      'id': profile.id,
      'display_name': profile.displayName,
      'avatar_url': profile.avatarUrl,
      'bio': profile.bio,
      'caption': profile.caption,
      'location': profile.location,
      'writing_style': profile.writingStyle,
      'birth_date': profile.birthDate?.toIso8601String(),
      'gender': profile.gender,
    }));
    if (!success) throw StateError('Could not save local journal profile.');
  }

  Future<String> saveAvatar({required String fileName, required Uint8List bytes}) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
