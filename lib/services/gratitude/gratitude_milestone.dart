import 'package:shared_preferences/shared_preferences.dart';

/// Deterministic visual milestone stage derived strictly from the verified
/// Gratitude Jar fill model (`noteCount / maxNotes`) with ZERO early rounding.
enum GratitudeJarStage {
  base(0, 'Growing'),
  lattice25(25, 'Golden Lattice'),
  crowned50(50, 'Crowned Crystal'),
  vineCrown75(75, 'Vine & Leaf Crown'),
  sealed100(100, 'Sealed Keepsake');

  const GratitudeJarStage(this.percent, this.label);
  final int percent;
  final String label;

  bool get hasLattice => percent >= 25;
  bool get hasArchedLidAndCrystal => percent >= 50;
  bool get hasEngravedPlaque => percent >= 50;
  bool get hasVinesAndLeaves => percent >= 75;
}

/// Pure helpers and persisted one-time flourish tracking for Gratitude Jar
/// milestones (Section 07 — 25% / 50% / 75% final design).
abstract final class GratitudeMilestone {
  static const Duration vineFlourishDuration = Duration(milliseconds: 700);
  static const String _flourishPrefix = 'dear_diary.jar_75_flourish.';

  /// Exact verified fill fraction `(noteCount / maxNotes).clamp(0.0, 1.0)`.
  static double computeFillFraction(int noteCount, int maxNotes) {
    if (maxNotes <= 0 || noteCount <= 0) return 0.0;
    return (noteCount / maxNotes).clamp(0.0, 1.0);
  }

  /// Exact integer percentage using floor division — NEVER rounds 74.5% up to 75%.
  static int flooredPercent(int noteCount, int maxNotes) {
    if (maxNotes <= 0 || noteCount <= 0) return 0;
    final pct = (noteCount * 100) ~/ maxNotes;
    return pct.clamp(0, 100);
  }

  /// Derives the visible milestone stage strictly from saved progress without
  /// early floating-point or percentage rounding (e.g., 149/200 -> 50%, 150/200 -> 75%).
  static GratitudeJarStage stageFor(int noteCount, int maxNotes) {
    if (maxNotes <= 0 || noteCount <= 0) return GratitudeJarStage.base;
    final scaled = noteCount * 100;
    if (scaled >= maxNotes * 100) return GratitudeJarStage.sealed100;
    if (scaled >= maxNotes * 75) return GratitudeJarStage.vineCrown75;
    if (scaled >= maxNotes * 50) return GratitudeJarStage.crowned50;
    if (scaled >= maxNotes * 25) return GratitudeJarStage.lattice25;
    return GratitudeJarStage.base;
  }

  /// Sanitizes the permitted display name for the 50%+ engraved plaque.
  /// Returns `null` (so painter renders a clean blank plaque) when no
  /// permitted personal name is available.
  static String? sanitizeEngravingName(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    const genericNames = <String>{
      'my journal',
      'dear diary',
      'guest',
      'user',
      'anonymous',
      'local user',
    };
    if (genericNames.contains(lower)) return null;
    return trimmed;
  }

  static String _prefKey(String jarId) => '$_flourishPrefix$jarId';

  static Future<bool> is75FlourishConsumed(String jarId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefKey(jarId)) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> mark75FlourishConsumed(String jarId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey(jarId), true);
    } catch (_) {}
  }

  /// Evaluates a committed save transition from [previousCount] to [newCount]
  /// for jar cycle [jarId].
  ///
  /// - Only returns `true` (play 700ms vine trace + soft crystal highlight)
  ///   when the committed save genuinely crosses from `< 75%` to `>= 75%`,
  ///   has NEVER been consumed for [jarId], and [reducedMotion] is `false`.
  /// - Marks the flourish consumed once for [jarId] on crossing (even in Lite
  ///   or reduced-motion mode) so restoring, retrying, theme-switching, or
  ///   re-entering never replays the celebration.
  static Future<bool> evaluateCommittedCrossing({
    required String jarId,
    required int previousCount,
    required int newCount,
    required int maxNotes,
    required bool reducedMotion,
  }) async {
    final prevStage = stageFor(previousCount, maxNotes);
    final nextStage = stageFor(newCount, maxNotes);
    if (prevStage.hasVinesAndLeaves || !nextStage.hasVinesAndLeaves) {
      return false;
    }
    final alreadyConsumed = await is75FlourishConsumed(jarId);
    if (alreadyConsumed) return false;
    await mark75FlourishConsumed(jarId);
    return !reducedMotion;
  }
}
