import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/media_providers.dart';
import 'photo_viewer.dart';

/// Document embed: inline `dear-photo` (Task 10).
///
/// ✅ flutter_quill 11.x ke liye: `Embeddable` extend karein,
/// `type` getter override karein, `super()` mein kuch pass na karein.
class DearPhotoEmbed extends Embeddable {
  const DearPhotoEmbed(this.mediaId) : super('dear-photo', mediaId);

  /// Media ID jo embed ke andar store hoti hai.
  final String mediaId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DearPhotoEmbed &&
          runtimeType == other.runtimeType &&
          mediaId == other.mediaId;

  @override
  int get hashCode => mediaId.hashCode;

  @override
  String toString() => 'DearPhotoEmbed($mediaId)';
}

/// ⚠️ flutter_quill drift guard: inline embed mein data
/// `embedContext.node.value` se nikalta hai (custom object).
/// Agar aap ke resolved version mein naam different ho, to sirf
/// yeh EK line adjust karein.
class DearPhotoEmbedBuilder extends EmbedBuilder {
  DearPhotoEmbedBuilder({this.gap = 20});

  /// Inline chip ki height control karta hai.
  /// (Notebook grid phase ke liye `gap` ko slot height ka multiple rakhein.)
  final double gap;

  @override
  String get key => 'dear-photo';

  /// 👈 Inline embed ke liye ZAROORI — Quill ko batata hai ke embed
  /// text ke saath inline rakha jaye, nayi line na le.
  bool get wantsInline => true;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final value = embedContext.node.value;
    final mediaId = value is DearPhotoEmbed
        ? value.mediaId
        : (value.data as String? ?? '');
    return _CompactPhotoBlock(mediaId: mediaId, gap: gap);
  }
}

/// Compact inline [📷 PHOTO] block (spec §20): bold label + small
/// thumbnail — NEVER a full-size image in the page. Tap → full-screen
/// viewer; close → back to this compact block.
class _CompactPhotoBlock extends ConsumerWidget {
  const _CompactPhotoBlock({required this.mediaId, required this.gap});

  final String mediaId;
  final double gap;

  void _open(BuildContext context, WidgetRef ref) {
    final media = ref.read(mediaByIdProvider(mediaId)).value;
    if (media == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PhotoViewerScreen(mediaId: mediaId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final media = ref.watch(mediaByIdProvider(mediaId)).value;
    final thumb = ref.watch(mediaThumbFileProvider(mediaId)).value;

    final chipHeight = gap + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: media == null ? null : () => _open(context, ref),
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: theme.dividerColor, width: 1),
            color: theme.colorScheme.surface,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (thumb != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.file(
                    thumb,
                    width: 34,
                    height: chipHeight - 4,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => SizedBox(
                      width: 34,
                      height: chipHeight - 4,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        size: 14,
                      ),
                    ),
                  ),
                )
              else
                SizedBox(
                  width: 34,
                  height: chipHeight - 4,
                  child: const Icon(
                    Icons.photo_size_select_actual,
                    size: 14,
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                media == null ? '📷 PHOTO (REMOVED)' : '📷 PHOTO',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}