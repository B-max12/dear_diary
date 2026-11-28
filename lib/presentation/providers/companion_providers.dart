import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/companion_profile.dart';

final companionProfileProvider =
    AsyncNotifierProvider<CompanionProfileController, CompanionProfile>(
  CompanionProfileController.new,
);

class CompanionProfileController extends AsyncNotifier<CompanionProfile> {
  @override
  Future<CompanionProfile> build() => CompanionProfile.loadFromPrefs();

  Future<void> updateProfile(CompanionProfile next) async {
    state = AsyncValue.data(next);
    await next.saveToPrefs();
  }

  Future<void> addMemory(String memory) async {
    final trimmed = memory.trim();
    if (trimmed.isEmpty) return;
    final current = state.value ?? const CompanionProfile();
    await updateProfile(
      current.copyWith(customMemories: [...current.customMemories, trimmed]),
    );
  }

  Future<void> removeMemoryAt(int index) async {
    final current = state.value ?? const CompanionProfile();
    if (index < 0 || index >= current.customMemories.length) return;
    final next = List<String>.from(current.customMemories)..removeAt(index);
    await updateProfile(current.copyWith(customMemories: next));
  }
}

