import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/resolved_reflection.dart';
import 'reflection_providers.dart';
import 'session_provider.dart';

/// All reflections, newest first, with resolved content (Task 16).
final reflectionHistoryProvider =
    StreamProvider.autoDispose<List<ResolvedReflection>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(reflectionRepositoryProvider).watchHistory();
});
