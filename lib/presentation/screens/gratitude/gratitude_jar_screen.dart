import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/gratitude_jar.dart';
import '../../../domain/entities/gratitude_note.dart';
import '../../../services/gratitude/gratitude_milestone.dart';
import '../../providers/customization_providers.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/gratitude_jar_painter.dart';

/// Screen hosting the interactive 2D/3D Gratitude Jar and micro-add modal.
class GratitudeJarScreen extends ConsumerStatefulWidget {
  const GratitudeJarScreen({super.key});

  @override
  ConsumerState<GratitudeJarScreen> createState() => _GratitudeJarScreenState();
}

class _GratitudeJarScreenState extends ConsumerState<GratitudeJarScreen>
    with TickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _jarBounce;
  late final AnimationController _dropController;
  late final AnimationController _ambientController;
  late final AnimationController _shakeController;
  late final AnimationController _vineFlourishController;

  bool _isDropping = false;
  bool _isFlourishing75 = false;
  int _shakeSeed = 1;
  int _droppingColorCode = 0xFFE5A93C;
  String _droppingNotePreview = '';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _jarBounce = Tween<double>(begin: -3.5, end: 3.5).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
    _dropController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1950),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _vineFlourishController = AnimationController(
      vsync: this,
      duration: GratitudeMilestone.vineFlourishDuration,
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _dropController.dispose();
    _ambientController.dispose();
    _shakeController.dispose();
    _vineFlourishController.dispose();
    super.dispose();
  }

  Future<void> _shakeJar() async {
    HapticFeedback.mediumImpact();
    setState(() => _shakeSeed += 1);
    await _shakeController.forward(from: 0.0);
  }

  Future<void> _pickAndUnrollRandomNote(List<GratitudeNote> notes) async {
    if (notes.isEmpty) return;
    await _shakeJar();
    if (!mounted) return;
    final chosen = notes[math.Random().nextInt(notes.length)];
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final paperTint = Color.lerp(
          Color(chosen.colorCode),
          isDark ? const Color(0xFF26201A) : const Color(0xFFFFFAF0),
          0.72,
        )!;
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: paperTint,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.8),
                width: 1.6,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('✨ Unrolled Blessing ✨',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    )),
                const SizedBox(height: 16),
                Text(
                  '“${chosen.note}”',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 19,
                    height: 1.45,
                    fontStyle: FontStyle.italic,
                    color: isDark ? Colors.white : const Color(0xFF2D241E),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  DiaryDateFormat.longDate(chosen.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.brown[600],
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Return to Jar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  double get _lidOpenProgress {
    if (!_isDropping) return 0.0;
    final t = _dropController.value;
    if (t < 0.22) return 0.0;
    if (t < 0.45) return ((t - 0.22) / 0.23).clamp(0.0, 1.0);
    if (t < 0.78) return 1.0;
    return (1.0 - ((t - 0.78) / 0.22)).clamp(0.0, 1.0);
  }

  /// Plays the drop-and-settle visual animation AFTER durable storage has
  /// already confirmed the note is safely written to disk.
  ///
  /// In Lite or reduced-motion mode, skips motion while preserving the exact
  /// same durable save confirmation path.
  Future<void> _playDropVisual({
    required String text,
    required int colorCode,
    required bool reducedMotion,
  }) async {
    if (!mounted) return;
    if (reducedMotion) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Note saved and sealed in your jar.'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isDropping = true;
      _droppingColorCode = colorCode;
      _droppingNotePreview = text;
    });
    _dropController.reset();
    try {
      await _dropController.forward();
    } catch (_) {}
    if (mounted) {
      setState(() => _isDropping = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Note rolled, dropped & sealed in your jar.'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notesAsync = ref.watch(gratitudeNotesProvider);
    final activeSanctuaryId = ref.watch(activeSanctuaryIdProvider);
    final activeSanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) || custom.effectiveLiteMode;
    final tokens = activeSanctuaryDef.tokensFor(isDark);
    final useSanctuary = activeSanctuaryId.usesSanctuaryChrome;

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(),
        title: Text(
          switch (activeSanctuaryId) {
            SanctuaryThemeId.typewriter => 'Apothecary Jar',
            SanctuaryThemeId.etherealGlass => 'Crystal Gratitude Dome',
            SanctuaryThemeId.jadeSerenity => 'Celadon Gratitude Vessel',
            _ => 'Gratitude Jar',
          },
          style: TextStyle(
            fontFamily: activeSanctuaryDef.headingFontFamily ?? 'serif',
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Gratitude Notes',
            onPressed: () {
              ref.invalidate(gratitudeNotesProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Gratitude notes refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'About Gratitude Jar',
            onPressed: () => _showAboutDialog(context),
          ),
        ],
      ),
      body: notesAsync.when(
        loading: () => const Center(child: AppLoading()),
        error: (e, _) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Could not load your gratitude notes. Pull down to retry.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'serif', fontSize: 15),
            ),
          ),
        ),
        data: (allNotes) {
          final jars = ref.watch(gratitudeJarsProvider).value ??
              [
                GratitudeJar(
                  id: 'jar_1',
                  name: 'Jar #1',
                  startDate: DateTime.now(),
                ),
              ];
          final activeJar = jars.firstWhere(
            (j) => !j.isCompleted,
            orElse: () => jars.last,
          );
          final selectedId = ref.watch(selectedGratitudeJarIdProvider);
          final currentJar = jars.firstWhere(
            (j) => j.id == selectedId,
            orElse: () => activeJar,
          );
          final notes = allNotes.where((n) => n.jarId == currentJar.id).toList();
          final shelfJars = jars.where((j) => j.id != currentJar.id).toList();
          final stage =
              GratitudeMilestone.stageFor(notes.length, currentJar.maxNotes);
          final pct =
              GratitudeMilestone.flooredPercent(notes.length, currentJar.maxNotes);
          final permittedName = GratitudeMilestone.sanitizeEngravingName(
            ref.watch(sessionProvider).value?.displayName,
          );

          return SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _promptRenameJar(context, currentJar),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currentJar.name,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.edit_outlined, size: 15),
                      ],
                    ),
                  ),
                ),
                Text(
                  '${notes.length} / ${currentJar.maxNotes} blessings ($pct%) · '
                  '${DiaryDateFormat.shortDate(currentJar.startDate)}'
                  '${currentJar.endDate != null ? " → ${DiaryDateFormat.shortDate(currentJar.endDate!)}" : " → Present"}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  key: const Key('jar_milestone_badge'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: (useSanctuary
                            ? tokens.primaryAccent
                            : const Color(0xFFD4AF37))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (useSanctuary
                              ? tokens.primaryAccent
                              : const Color(0xFFD4AF37))
                          .withValues(alpha: 0.42),
                    ),
                  ),
                  child: Text(
                    'Stage ${stage.percent}% · ${stage.label}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: useSanctuary
                          ? tokens.textPrimary
                          : (isDark ? const Color(0xFFF6D98A) : const Color(0xFF7B5314)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Animated Mason Jar + Side Shelf of Archived/Other Jars
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Center(
                          child: AnimatedBuilder(
                            animation: Listenable.merge([
                              _jarBounce,
                              _dropController,
                              _ambientController,
                              _shakeController,
                              _vineFlourishController,
                            ]),
                            builder: (context, child) {
                              final wobble = math.sin(
                                    _shakeController.value * math.pi * 6,
                                  ) *
                                  (1.0 - _shakeController.value) *
                                  0.08;
                              final vineProgress = _isFlourishing75
                                  ? Curves.easeOutCubic
                                      .transform(_vineFlourishController.value)
                                  : 1.0;
                              final crystalHighlight = _isFlourishing75
                                  ? _vineFlourishController.value
                                  : 0.0;
                              return Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  Transform.translate(
                                    offset: Offset(
                                      0,
                                      reducedMotion ? 0 : _jarBounce.value,
                                    ),
                                    child: Transform.rotate(
                                      angle: reducedMotion ? 0 : wobble,
                                      child: GestureDetector(
                                        onTap: () =>
                                            _showNotesSheet(context, notes),
                                        onHorizontalDragEnd: (_) => _shakeJar(),
                                        child: CustomPaint(
                                          key: const Key('gratitude_jar_canvas'),
                                          size: const Size(256, 356),
                                          painter: GratitudeJarPainter(
                                            notes: notes,
                                            maxNotes: currentJar.maxNotes,
                                            isDark: isDark,
                                            lidOpenProgress: _lidOpenProgress,
                                            ambientPhase: reducedMotion
                                                ? 0.0
                                                : _ambientController.value,
                                            shakeProgress: reducedMotion
                                                ? 0.0
                                                : _shakeController.value,
                                            shakeSeed: _shakeSeed,
                                            jarTitle: currentJar.name,
                                            engravedName: permittedName,
                                            vineGrowthProgress: vineProgress,
                                            crystalHighlightProgress:
                                                crystalHighlight,
                                            sanctuaryId: activeSanctuaryId,
                                            droppingProgress: _isDropping
                                                ? _dropController.value
                                                : null,
                                            droppingColorCode:
                                                _droppingColorCode,
                                            accentOverride:
                                                tokens.primaryAccent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_isDropping)
                                    _buildRollingScrollOverlay(
                                      _dropController.value,
                                      isDark,
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      if (shelfJars.isNotEmpty)
                        Container(
                          width: 112,
                          margin: const EdgeInsets.only(right: 10, top: 8, bottom: 8),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : Colors.brown.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? Colors.white12 : Colors.brown.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Jar Shelf',
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.grey[300] : Colors.brown[700],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: ListView.separated(
                                  itemCount: shelfJars.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                                  itemBuilder: (context, idx) {
                                    final sj = shelfJars[idx];
                                    final sjCount =
                                        allNotes.where((n) => n.jarId == sj.id).length;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => ref
                                          .read(selectedGratitudeJarIdProvider.notifier)
                                          .select(sj.id),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(10),
                                          color: isDark
                                              ? Colors.black26
                                              : Colors.white.withValues(alpha: 0.7),
                                        ),
                                        child: Column(
                                          children: [
                                            Icon(
                                              sj.isCompleted
                                                  ? Icons.inventory_2_rounded
                                                  : Icons.local_florist_outlined,
                                              size: 24,
                                              color: sj.isCompleted
                                                  ? const Color(0xFFB45309)
                                                  : Theme.of(context).colorScheme.primary,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              sj.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              '$sjCount/${sj.maxNotes}',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey,
                                              ),
                                            ),
                                            Text(
                                              DiaryDateFormat.shortDate(sj.startDate),
                                              style: const TextStyle(
                                                fontSize: 9,
                                                color: Colors.grey,
                                              ),
                                            ),
                                            if (sj.endDate != null)
                                              Text(
                                                '→ ${DiaryDateFormat.shortDate(sj.endDate!)}',
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Interactive Shake & Random Unroll Strip
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.vibration_rounded, size: 16),
                        label: const Text('Shake Jar'),
                        onPressed: notes.isEmpty ? null : _shakeJar,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('Pick a Blessing'),
                        onPressed: notes.isEmpty
                            ? null
                            : () => _pickAndUnrollRandomNote(notes),
                      ),
                    ],
                  ),
                ),

                // Action Controls
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('Unpack Jar'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: notes.isEmpty
                              ? null
                              : () => _showNotesSheet(context, notes),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Drop a Note'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _showAddNoteDialog(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static const List<(int, String, Color, Color)> _jarPaperStyles = [
    (0xFFE5A93C, 'Antique Scroll', Color(0xFFF6E7C8), Color(0xFFC8A978)),
    (0xFF6A8E7F, 'Sage Vellum', Color(0xFFE8F1EC), Color(0xFF94B5A5)),
    (0xFFEC4899, 'Rose Stationery', Color(0xFFFCEEF3), Color(0xFFD9A3B8)),
    (0xFF3B82F6, 'Celestial Slip', Color(0xFFEBF3FC), Color(0xFF9BB8DC)),
    (0xFF8B5CF6, 'Lavender Note', Color(0xFFF2EDFC), Color(0xFFB5A3DC)),
  ];

  static (Color, Color) _paperColorsForCode(int colorCode) {
    for (final s in _jarPaperStyles) {
      if (s.$1 == colorCode) return (s.$3, s.$4);
    }
    return (const Color(0xFFF6E7C8), const Color(0xFFC8A978));
  }

  void _showAddNoteDialog(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context) ||
        ref.read(appCustomizationsProvider).effectiveLiteMode;
    bool shouldPlay75Flourish = false;

    showModalBottomSheet<({String text, int colorCode})>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddGratitudeNoteSheet(
        onSave: (text, colorCode) async {
          final jarsBefore = ref.read(gratitudeJarsProvider).value ?? const <GratitudeJar>[];
          final activeBefore = jarsBefore.isNotEmpty
              ? jarsBefore.firstWhere((j) => !j.isCompleted, orElse: () => jarsBefore.last)
              : GratitudeJar(id: 'jar_1', name: 'Jar #1', startDate: DateTime.now());
          final notesBefore = (ref.read(gratitudeNotesProvider).value ?? const <GratitudeNote>[])
              .where((n) => n.jarId == activeBefore.id)
              .length;

          // Durable storage commit happens BEFORE evaluating any stage transition.
          // If addNote throws, this returns via exception and never advances the stage.
          await ref.read(gratitudeNotesProvider.notifier).addNote(
                text: text,
                colorCode: colorCode,
              );
          ref.read(selectedGratitudeJarIdProvider.notifier).select(null);

          shouldPlay75Flourish =
              await GratitudeMilestone.evaluateCommittedCrossing(
            jarId: activeBefore.id,
            previousCount: notesBefore,
            newCount: notesBefore + 1,
            maxNotes: activeBefore.maxNotes,
            reducedMotion: reducedMotion,
          );
        },
      ),
    ).then((saved) async {
      if (saved != null && mounted) {
        await _playDropVisual(
          text: saved.text,
          colorCode: saved.colorCode,
          reducedMotion: reducedMotion,
        );
        if (shouldPlay75Flourish && mounted) {
          setState(() => _isFlourishing75 = true);
          _vineFlourishController.reset();
          try {
            await _vineFlourishController.forward();
          } catch (_) {}
          if (mounted) {
            setState(() => _isFlourishing75 = false);
          }
        }
      }
    });
  }

  void _showNotesSheet(BuildContext context, List<GratitudeNote> notes) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your Jar of Blessings (${notes.length})',
                        style: const TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: notes.length,
                    itemBuilder: (ctx, i) {
                      final note = notes[i];
                      final (paperFill, paperBorder) =
                          _paperColorsForCode(note.colorCode);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: CustomPaint(
                          painter: _ScrollSheetPainter(
                            paperColor: paperFill,
                            borderColor: paperBorder,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 16, 18, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      DateFormatters.entryHeader(note.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF5C4330),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: Color(0xFF5C4330),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () async {
                                        await ref
                                            .read(gratitudeNotesProvider.notifier)
                                            .deleteNote(note.id);
                                        if (ctx.mounted) Navigator.pop(ctx);
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  note.note,
                                  style: const TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 15.5,
                                    color: Color(0xFF2B1D12),
                                    fontWeight: FontWeight.w600,
                                    height: 1.55,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('About the Gratitude Jar', style: TextStyle(fontFamily: 'serif')),
        content: const Text(
          'The Gratitude Jar is your sanctuary for micro-moments of joy. Whenever something good happens (a kind word, a serene sunset, a small triumph), drop a paper slip into your jar.\n\n'
          'At the end of the month, or whenever your spirit feels heavy, open the jar to remind yourself of how full your life truly is.',
          style: TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Widget _buildRollingScrollOverlay(double t, bool isDark) {
    // Phase 1 (0.0–0.36): Card curls into a compact scroll above jar mouth;
    // Phase 2 (0.36+): Drawn inside GratitudeJarPainter behind the front rim!
    if (t >= 0.38) return const SizedBox.shrink();
    final rollProgress = (t / 0.35).clamp(0.0, 1.0);
    final fadeProgress = t < 0.32 ? 1.0 : (1.0 - ((t - 0.32) / 0.06)).clamp(0.0, 1.0);

    final width = 160.0 - (116.0 * rollProgress);
    final height = 74.0 - (56.0 * rollProgress);
    final yOffset = -165.0 + (75.0 * Curves.easeInQuad.transform(rollProgress));

    return Positioned(
      top: 150 + yOffset,
      child: Opacity(
        opacity: fadeProgress,
        child: Transform.rotate(
          angle: rollProgress * 0.25,
          child: Container(
            width: width,
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _paperColorsForCode(_droppingColorCode).$1,
              borderRadius: BorderRadius.circular(rollProgress > 0.6 ? 12 : 8),
              border: Border.all(
                color: _paperColorsForCode(_droppingColorCode).$2,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: rollProgress < 0.55
                ? Text(
                    _droppingNotePreview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 11,
                      color: isDark ? Colors.black87 : const Color(0xFF3A2E2A),
                    ),
                  )
                : Center(
                    child: Container(
                      width: 6,
                      height: height,
                      color: const Color(0xFF991B1B), // Red wax/ribbon tie
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _promptRenameJar(BuildContext context, GratitudeJar jar) async {
    final controller = TextEditingController(text: jar.name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name This Jar'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g., 2026 Blessings'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName != null && nextName.trim().isNotEmpty) {
      await ref.read(gratitudeJarsProvider.notifier).renameJar(jar.id, nextName);
    }
  }
}

/// Custom-painted parchment scroll page with rolled top/bottom cylinders and
/// horizontal ruling lines so the user writes directly on the scroll page.
class _ScrollSheetPainter extends CustomPainter {
  const _ScrollSheetPainter({
    required this.paperColor,
    required this.borderColor,
    this.compact = false,
  });

  final Color paperColor;
  final Color borderColor;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final rollHeight = compact ? 5.0 : 10.0;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, rollHeight * 0.6, size.width - 8, size.height - rollHeight * 1.2),
      const Radius.circular(8),
    );

    // Shadow
    canvas.drawRRect(
      bodyRect.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Parchment body
    canvas.drawRRect(bodyRect, Paint()..color = paperColor);
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 1.5 : 1.2,
    );

    // Ruling lines inside the scroll sheet
    final linePaint = Paint()
      ..color = borderColor.withValues(alpha: 0.35)
      ..strokeWidth = 0.9;
    final step = compact ? 10.0 : 28.0;
    final startY = compact ? 12.0 : 44.0;
    for (double y = startY; y < size.height - rollHeight - 8; y += step) {
      canvas.drawLine(
        Offset(compact ? 10 : 22, y),
        Offset(size.width - (compact ? 10 : 22), y),
        linePaint,
      );
    }

    // Top & Bottom rolled scroll cylinders
    final rollShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(paperColor, Colors.white, 0.35)!,
        paperColor,
        Color.lerp(paperColor, borderColor, 0.65)!,
      ],
    );
    final topRoll = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, rollHeight),
      Radius.circular(rollHeight / 2),
    );
    final bottomRoll = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height - rollHeight, size.width, rollHeight),
      Radius.circular(rollHeight / 2),
    );
    canvas.drawRRect(
      topRoll,
      Paint()..shader = rollShader.createShader(topRoll.outerRect),
    );
    canvas.drawRRect(
      topRoll,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawRRect(
      bottomRoll,
      Paint()..shader = rollShader.createShader(bottomRoll.outerRect),
    );
    canvas.drawRRect(
      bottomRoll,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _ScrollSheetPainter oldDelegate) =>
      oldDelegate.paperColor != paperColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.compact != compact;
}

/// Dedicated stateful modal sheet owning its own [TextEditingController] so
/// disposal runs strictly AFTER the closing transition completes, while
/// single-flight durable persistence guarantees zero double-pop / crash exits.
class _AddGratitudeNoteSheet extends StatefulWidget {
  const _AddGratitudeNoteSheet({required this.onSave});

  final Future<void> Function(String text, int colorCode) onSave;

  @override
  State<_AddGratitudeNoteSheet> createState() => _AddGratitudeNoteSheetState();
}

class _AddGratitudeNoteSheetState extends State<_AddGratitudeNoteSheet> {
  late final TextEditingController _controller;
  int _selectedColor = _GratitudeJarScreenState._jarPaperStyles.first.$1;
  bool _submitting = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _submitting = true;
      _saveError = null;
    });

    try {
      // Durable persistence FIRST, completely independent of drop animation.
      await widget.onSave(text, _selectedColor);
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop((text: text, colorCode: _selectedColor));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _saveError =
              'Could not save note locally. Your draft is still here — tap to retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (paperFill, paperBorder) =
        _GratitudeJarScreenState._paperColorsForCode(_selectedColor);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Write on Your Blessing Scroll',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Saved locally first — then curled and dropped gently into your vessel.',
              style: TextStyle(fontSize: 12.5, color: Colors.grey),
            ),
            if (_saveError != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
                ),
                child: Text(
                  _saveError!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            CustomPaint(
              painter: _ScrollSheetPainter(
                paperColor: paperFill,
                borderColor: paperBorder,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLines: 4,
                  maxLength: 200,
                  cursorColor: const Color(0xFF3E2411),
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 16,
                    color: Color(0xFF2B1D12),
                    fontWeight: FontWeight.w600,
                    height: 1.75,
                  ),
                  decoration: const InputDecoration(
                    filled: false,
                    fillColor: Colors.transparent,
                    hintText:
                        'Write your grateful memory right on this scroll...',
                    hintStyle: TextStyle(
                      color: Color(0xFF7A624D),
                      fontFamily: 'serif',
                      height: 1.75,
                    ),
                    counterStyle: TextStyle(
                      color: Color(0xFF5C4330),
                      fontWeight: FontWeight.w600,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Scroll Page Tone:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _GratitudeJarScreenState._jarPaperStyles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (ctx, idx) {
                  final opt = _GratitudeJarScreenState._jarPaperStyles[idx];
                  final isSelected = opt.$1 == _selectedColor;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = opt.$1),
                    child: SizedBox(
                      width: 74,
                      child: Column(
                        children: [
                          CustomPaint(
                            size: const Size(64, 40),
                            painter: _ScrollSheetPainter(
                              paperColor: opt.$3,
                              borderColor: isSelected
                                  ? const Color(0xFFB45309)
                                  : opt.$4,
                              compact: true,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            opt.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('jar_roll_and_drop_button'),
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Roll & Drop into Jar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
