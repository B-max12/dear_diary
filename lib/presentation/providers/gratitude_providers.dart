import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/gratitude_jar.dart';
import '../../domain/entities/gratitude_note.dart';
import '../../services/gratitude/gratitude_service.dart';
import 'diary_providers.dart' show sessionReaderProvider;

final gratitudeServiceProvider = Provider<GratitudeService>((ref) {
  return GratitudeService.instance;
});

class GratitudeJarsNotifier extends AsyncNotifier<List<GratitudeJar>> {
  @override
  Future<List<GratitudeJar>> build() async {
    return ref.watch(gratitudeServiceProvider).loadJars();
  }

  Future<void> renameJar(String jarId, String newName) async {
    await ref.read(gratitudeServiceProvider).renameJar(jarId, newName);
    ref.invalidateSelf();
  }
}

final gratitudeJarsProvider =
    AsyncNotifierProvider<GratitudeJarsNotifier, List<GratitudeJar>>(
  GratitudeJarsNotifier.new,
);

class SelectedGratitudeJarIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? jarId) => state = jarId;
}

final selectedGratitudeJarIdProvider =
    NotifierProvider<SelectedGratitudeJarIdNotifier, String?>(
  SelectedGratitudeJarIdNotifier.new,
);

class GratitudeNotesNotifier extends AsyncNotifier<List<GratitudeNote>> {
  @override
  Future<List<GratitudeNote>> build() async {
    final userId = ref.watch(sessionReaderProvider).currentUserId ?? 'local_user';
    return ref.watch(gratitudeServiceProvider).loadNotes(userId);
  }

  Future<void> addNote({required String text, int colorCode = 0xFFE5A93C}) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(gratitudeServiceProvider).addNote(
          userId: userId,
          text: text,
          colorCode: colorCode,
        );
    ref.invalidateSelf();
    ref.invalidate(gratitudeJarsProvider);
  }

  Future<void> markOpened(String id, bool isOpened) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(gratitudeServiceProvider).markOpened(id, userId, isOpened);
    ref.invalidateSelf();
  }

  Future<void> deleteNote(String id) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(gratitudeServiceProvider).deleteNote(id, userId);
    ref.invalidateSelf();
  }
}

final gratitudeNotesProvider =
    AsyncNotifierProvider<GratitudeNotesNotifier, List<GratitudeNote>>(
  GratitudeNotesNotifier.new,
);
