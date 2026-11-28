import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/time_capsule.dart';
import '../../services/time_capsule/time_capsule_service.dart';
import 'diary_providers.dart' show sessionReaderProvider;

final timeCapsuleServiceProvider = Provider<TimeCapsuleService>((ref) {
  return TimeCapsuleService.instance;
});

class TimeCapsulesNotifier extends AsyncNotifier<List<TimeCapsule>> {
  @override
  Future<List<TimeCapsule>> build() async {
    final userId = ref.watch(sessionReaderProvider).currentUserId ?? 'local_user';
    return ref.watch(timeCapsuleServiceProvider).loadCapsules(userId);
  }

  Future<TimeCapsule> createCapsule({
    required String title,
    required String content,
    required DateTime unlockDate,
    int sealColor = 0xFF9C4A3C,
    String sealInitial = 'D',
    String recipient = 'My Future Self',
  }) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    final capsule = await ref.read(timeCapsuleServiceProvider).createCapsule(
          userId: userId,
          title: title,
          content: content,
          unlockDate: unlockDate,
          sealColor: sealColor,
          sealInitial: sealInitial,
          recipient: recipient,
        );
    ref.invalidateSelf();
    return capsule;
  }

  Future<void> markOpened(String id) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(timeCapsuleServiceProvider).markOpened(id, userId);
    ref.invalidateSelf();
  }

  Future<TimeCapsule?> replyToCapsule(String id, String replyContent) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    final updated = await ref
        .read(timeCapsuleServiceProvider)
        .replyToCapsule(id: id, userId: userId, replyContent: replyContent);
    ref.invalidateSelf();
    return updated;
  }

  Future<void> deleteCapsule(String id) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(timeCapsuleServiceProvider).deleteCapsule(id, userId);
    ref.invalidateSelf();
  }
}

final timeCapsulesProvider =
    AsyncNotifierProvider<TimeCapsulesNotifier, List<TimeCapsule>>(
  TimeCapsulesNotifier.new,
);
