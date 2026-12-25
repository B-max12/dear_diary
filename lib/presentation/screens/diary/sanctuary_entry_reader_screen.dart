import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/document_codec.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_media.dart';
import '../../../domain/entities/mood.dart';
import '../../../services/security/stamp_service.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/favorite_entries_provider.dart';
import '../../providers/media_providers.dart';
import '../../widgets/wax_seal_stamp_badge.dart';

/// Theme-faithful Entry Reader matching the approved Reader panels across
/// Storybook, The Typewriter, Ethereal Glass, Jade Serenity, and My World.
///
/// Retains exact theme framing, drop-cap editorial typography, taped/framed
/// photos, favorite toggle, and Edit button opening the same-theme editor
/// (never falls back to Classic).
class SanctuaryEntryReaderScreen extends ConsumerStatefulWidget {
  const SanctuaryEntryReaderScreen({
    super.key,
    required this.entryId,
    this.forcedThemeId,
  });

  final String entryId;
  final SanctuaryThemeId? forcedThemeId;

  @override
  ConsumerState<SanctuaryEntryReaderScreen> createState() =>
      _SanctuaryEntryReaderScreenState();
}

class _SanctuaryEntryReaderScreenState
    extends ConsumerState<SanctuaryEntryReaderScreen> {
  DiaryEntry? _entry;
  StampData? _stampData;
  final List<DiaryMedia> _photos = <DiaryMedia>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entry =
          await ref.read(diaryRepositoryProvider).getById(widget.entryId);
      if (!mounted) return;
      if (entry == null) {
        setState(() {
          _loading = false;
          _error = 'This entry no longer exists.';
        });
        return;
      }
      final blocks =
          await ref.read(entryBlockRepositoryProvider).getByEntry(entry.id);
      final mediaRepo = ref.read(mediaRepositoryProvider);
      final loaded = <DiaryMedia>[];
      for (final b in blocks) {
        if ((b.blockType == DocumentCodec.blockImage || b.blockType == 'photo') &&
            b.content != null &&
            b.content!.isNotEmpty) {
          final m = await mediaRepo.getById(b.content!);
          if (m != null) loaded.add(m);
        }
      }
      final stamp = await StampService.instance.getEntryStamp(entry.id);
      if (!mounted) return;
      setState(() {
        _entry = entry;
        _stampData = stamp;
        _photos
          ..clear()
          ..addAll(loaded);
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load this entry.';
        });
      }
    }
  }

  Future<void> _openEditor() async {
    await context.push('${RouteNames.diaryEntryPath(widget.entryId)}?mode=edit');
    if (mounted) {
      await _load();
    }
  }

  Future<void> _deleteEntry() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move entry to Trash?'),
        content: const Text('You can restore it anytime from Recently Deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(diaryRepositoryProvider).delete(widget.entryId);
    ref.invalidate(allEntriesProvider);
    ref.invalidate(todayEntriesProvider);
    if (mounted) context.safePop(RouteNames.today);
  }

  bool _isRtlText(String text) =>
      RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]')
          .hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final SanctuaryThemeId activeId =
        widget.forcedThemeId ?? ref.watch(activeSanctuaryIdProvider);
    final SanctuaryThemeId effectiveId =
        activeId == SanctuaryThemeId.classic ? SanctuaryThemeId.storybook : activeId;
    final myWorld = ref.watch(myWorldConfigProvider);
    final def = SanctuaryThemeRegistry.resolve(effectiveId, myWorld: myWorld);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final tokens = def.tokensFor(isNight);
    final reduceBlur = custom.reduceDynamicBlur || custom.effectiveLiteMode;

    final favoriteIds = ref.watch(favoriteEntriesProvider);
    final isFav = favoriteIds.contains(widget.entryId);
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final mood = _entry?.moodId == null
        ? null
        : moods.where((m) => m.id == _entry!.moodId).firstOrNull;

    final topBarBg = switch (def.id) {
      SanctuaryThemeId.typewriter => const Color(0xFF221D17),
      SanctuaryThemeId.etherealGlass =>
        isNight ? const Color(0xFF1B1938) : const Color(0xFF5D538E),
      SanctuaryThemeId.storybook =>
        isNight ? const Color(0xFF201811) : const Color(0xFF3E2A19),
      _ => tokens.background,
    };
    final topBarFg = switch (def.id) {
      SanctuaryThemeId.typewriter ||
      SanctuaryThemeId.etherealGlass ||
      SanctuaryThemeId.storybook =>
        Colors.white,
      _ => tokens.textPrimary,
    };

    return Scaffold(
      key: ValueKey('sanctuary_reader_${def.id.name}'),
      backgroundColor: tokens.background,
      body: Stack(
        children: [
          if (tokens.isGlass)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isNight
                          ? const [Color(0xFF14132C), Color(0xFF221D42), Color(0xFF111226)]
                          : const [Color(0xFF7D74B2), Color(0xFFD5D4F0), Color(0xFFF1EFF9)],
                    ),
                  ),
                ),
              ),
            )
          else
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: isNight ? 0.08 : 0.24,
                  child: Image.asset(
                    def.assets.paperFor(isNight),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),

          Column(
            children: [
              // Top Reader Bar: Back, Favorite, Edit, More
              Container(
                color: topBarBg,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('reader_back_button'),
                          icon: Icon(Icons.arrow_back_rounded, color: topBarFg),
                          tooltip: 'Back',
                          onPressed: () => context.safePop(RouteNames.today),
                        ),
                        const Spacer(),
                        _ReaderCircleAction(
                          key: const Key('reader_favorite_button'),
                          icon: isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          iconColor: isFav ? const Color(0xFFDC2626) : null,
                          tooltip: isFav ? 'Remove favorite' : 'Favorite',
                          onTap: () {
                            AppHaptics.selection();
                            ref
                                .read(favoriteEntriesProvider.notifier)
                                .toggle(widget.entryId);
                          },
                        ),
                        if (_stampData != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: Colors.black.withValues(alpha: 0.25),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 14,
                                  color: topBarFg,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Read-only',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: topBarFg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          const SizedBox(width: 8),
                          _ReaderCircleAction(
                            key: const Key('reader_edit_button'),
                            icon: Icons.edit_outlined,
                            tooltip: 'Edit Entry',
                            onTap: _openEditor,
                          ),
                        ],
                        const SizedBox(width: 8),
                        PopupMenuButton<String>(
                          key: const Key('reader_more_button'),
                          onSelected: (val) {
                            if (val == 'edit') _openEditor();
                            if (val == 'theme') context.push(RouteNames.chooseUi);
                            if (val == 'delete') _deleteEntry();
                          },
                          itemBuilder: (_) => [
                            if (_stampData == null)
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Entry'),
                              ),
                            const PopupMenuItem(
                              value: 'theme',
                              child: Text('Change Theme'),
                            ),
                            if (_stampData == null)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  'Move to Trash',
                                  style: TextStyle(color: Colors.redAccent),
                                ),
                              ),
                          ],
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                            child: const Icon(
                              Icons.more_horiz_rounded,
                              size: 20,
                              color: Color(0xFF2D241E),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ),
              ),

              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null || _entry == null
                        ? Center(
                            child: Text(
                              _error ?? 'Entry not found.',
                              style: TextStyle(color: tokens.textPrimary),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                            child: _wrapReaderCard(
                              tokens: tokens,
                              isNight: isNight,
                              reduceBlur: reduceBlur,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    DiaryDateFormat.longDate(_entry!.entryDate),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    (_entry!.title?.trim().isNotEmpty ?? false)
                                        ? _entry!.title!.trim()
                                        : 'Untitled Memory',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: def.headingFontFamily ?? 'serif',
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      height: 1.18,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                  if (mood != null) ...[
                                    const SizedBox(height: 12),
                                    Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.surfaceSecondary,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: tokens.border,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Image.asset(
                                              def.assets.moodAssetFor(mood.name),
                                              width: 18,
                                              height: 18,
                                              errorBuilder: (_, __, ___) => Text(
                                                mood.icon,
                                                style: const TextStyle(
                                                    fontSize: 13),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              mood.name,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: tokens.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 20),
                                  _buildBodyProse(def, tokens, _entry!.content),
                                  if (_photos.isNotEmpty) ...[
                                    const SizedBox(height: 24),
                                    for (final photo in _photos) ...[
                                      _ReaderPhotoFrame(
                                        media: photo,
                                        def: def,
                                        tokens: tokens,
                                      ),
                                      const SizedBox(height: 14),
                                    ],
                                  ],
                                  if (_stampData != null) ...[
                                    const SizedBox(height: 16),
                                    WaxSealStampBadge(stampData: _stampData!),
                                  ],
                                ],
                              ),
                            ),
                          ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBodyProse(
    SanctuaryThemeDefinition def,
    SanctuaryColorTokens tokens,
    String rawText,
  ) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return Text(
        'Tap the pencil icon to add your thoughts.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontStyle: FontStyle.italic,
          color: tokens.textSecondary,
        ),
      );
    }

    final isRtl = _isRtlText(trimmed);
    final baseStyle = TextStyle(
      fontFamily: def.id == SanctuaryThemeId.typewriter
          ? (def.bodyFontFamily ?? 'Courier')
          : def.bodyFontFamily,
      fontSize: 16,
      height: 1.72,
      color: tokens.textPrimary,
    );

    final lines = trimmed.split('\n');
    final hasRichSyntax = RegExp(
      r'(\*\*[^*]+\*\*|\*[^*]+\*|__[^_]+__|~~[^~]+~~|^#{1,3}\s|^>\s|^[-•]\s|^\d+\.\s|^---$)',
      multiLine: true,
    ).hasMatch(trimmed);

    if (hasRichSyntax) {
      return Column(
        crossAxisAlignment:
            isRtl ? CrossAxisAlignment.end : CrossAxisAlignment.stretch,
        children: [
          for (final rawLine in lines) _buildRichLine(rawLine, def, tokens, baseStyle, isRtl),
        ],
      );
    }

    // Editorial Drop Cap for Latin/LTR plain-prose entries (matches all 5 Reader boards!)
    if (!isRtl && trimmed.length > 2 && RegExp(r'[A-Za-z]').hasMatch(trimmed[0])) {
      final firstChar = trimmed[0];
      final rest = trimmed.substring(1);
      return SelectableText.rich(
        TextSpan(
          children: [
            TextSpan(
              text: firstChar,
              style: TextStyle(
                fontFamily: def.headingFontFamily ?? 'serif',
                fontSize: 38,
                fontWeight: FontWeight.w800,
                height: 0.95,
                color: tokens.textPrimary,
              ),
            ),
            TextSpan(text: rest, style: baseStyle),
          ],
        ),
        textDirection: TextDirection.ltr,
      );
    }

    return SelectableText(
      trimmed,
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      style: baseStyle,
    );
  }

  Widget _buildRichLine(
    String rawLine,
    SanctuaryThemeDefinition def,
    SanctuaryColorTokens tokens,
    TextStyle baseStyle,
    bool isRtl,
  ) {
    final line = rawLine.trimRight();
    if (line.trim().isEmpty) return const SizedBox(height: 10);
    if (line.trim() == '---') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Divider(color: tokens.border.withValues(alpha: 0.7)),
      );
    }
    if (line.startsWith('# ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: SelectableText.rich(
          TextSpan(
            children: _parseInlineSpans(
              line.substring(2),
              baseStyle.copyWith(
                fontFamily: def.headingFontFamily ?? 'serif',
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    if (line.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 3),
        child: SelectableText.rich(
          TextSpan(
            children: _parseInlineSpans(
              line.substring(3),
              baseStyle.copyWith(
                fontFamily: def.headingFontFamily ?? 'serif',
                fontSize: 18.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    if (line.startsWith('> ')) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          border: Border(
            left: isRtl
                ? BorderSide.none
                : BorderSide(color: tokens.primaryAccent, width: 3),
            right: isRtl
                ? BorderSide(color: tokens.primaryAccent, width: 3)
                : BorderSide.none,
          ),
          color: tokens.surfaceSecondary.withValues(alpha: 0.45),
        ),
        child: SelectableText.rich(
          TextSpan(
            children: _parseInlineSpans(
              line.substring(2),
              baseStyle.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SelectableText.rich(
        TextSpan(children: _parseInlineSpans(line, baseStyle)),
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      ),
    );
  }

  List<InlineSpan> _parseInlineSpans(String text, TextStyle style) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'(\*\*(.+?)\*\*|__(.+?)__|~~(.+?)~~|\*(.+?)\*)',
    );
    var cursor = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start), style: style));
      }
      if (m.group(2) != null) {
        spans.add(TextSpan(
          text: m.group(2),
          style: style.copyWith(fontWeight: FontWeight.w800),
        ));
      } else if (m.group(3) != null) {
        spans.add(TextSpan(
          text: m.group(3),
          style: style.copyWith(decoration: TextDecoration.underline),
        ));
      } else if (m.group(4) != null) {
        spans.add(TextSpan(
          text: m.group(4),
          style: style.copyWith(decoration: TextDecoration.lineThrough),
        ));
      } else if (m.group(5) != null) {
        spans.add(TextSpan(
          text: m.group(5),
          style: style.copyWith(fontStyle: FontStyle.italic),
        ));
      }
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: style));
    }
    return spans;
  }

  Widget _wrapReaderCard({
    required SanctuaryColorTokens tokens,
    required bool isNight,
    required bool reduceBlur,
    required Widget child,
  }) {
    final box = Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: BoxDecoration(
        color: tokens.isGlass
            ? (reduceBlur
                ? tokens.surface.withValues(alpha: 0.94)
                : tokens.surface.withValues(alpha: isNight ? 0.64 : 0.78))
            : tokens.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.border.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isNight ? 0.30 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
    if (!tokens.isGlass || reduceBlur) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: box,
      ),
    );
  }
}

class _ReaderCircleAction extends StatelessWidget {
  const _ReaderCircleAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.92),
          ),
          child: Icon(
            icon,
            size: 19,
            color: iconColor ?? const Color(0xFF2D241E),
          ),
        ),
      ),
    );
  }
}

class _ReaderPhotoFrame extends ConsumerWidget {
  const _ReaderPhotoFrame({
    required this.media,
    required this.def,
    required this.tokens,
  });

  final DiaryMedia media;
  final SanctuaryThemeDefinition def;
  final SanctuaryColorTokens tokens;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fileAsync = ref.watch(mediaOriginalFileProvider(media.id));
    final file = fileAsync.value;
    final isTypewriter = def.id == SanctuaryThemeId.typewriter;

    final image = file != null && file.existsSync()
        ? Image.file(file, fit: BoxFit.cover, height: 210, width: double.infinity)
        : Container(
            height: 180,
            color: tokens.surfaceSecondary,
            child: Center(
              child: Icon(Icons.photo_outlined, size: 36, color: tokens.textSecondary),
            ),
          );

    if (isTypewriter) {
      // Vintage taped polaroid treatment matching typewriter.png Reader panel
      return Center(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Transform.rotate(
              angle: -0.025,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 26),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF3E3),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: const Color(0xFFD8C3A0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: image,
                ),
              ),
            ),
            Positioned(
              top: -8,
              child: Container(
                width: 68,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7D3A3).withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: image,
    );
  }
}
