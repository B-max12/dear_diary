import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../providers/diary_providers.dart';
import '../providers/diary_screen_providers.dart';
import '../providers/media_providers.dart';
import 'wax_seal_photo.dart';

/// Resolves the entry a photo belongs to (null → deleted / none).
final photoEntryProvider =
    FutureProvider.autoDispose.family<DiaryEntry?, String>((ref, entryId) {
  return ref.watch(diaryRepositoryProvider).getById(entryId);
});

Category? _categoryOf(List<Category> list, String? id) {
  if (id == null) return null;
  for (final category in list) {
    if (category.id == id) return category;
  }
  return null;
}

/// Full-screen photo viewer (spec §20, §23, §24):
/// zoomable original + date / entry / category / caption +
/// "View in Diary" deep link (with ?focusMedia=).
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({super.key, required this.mediaId});

  final String mediaId;

  @override
  ConsumerState<PhotoViewerScreen> createState() =>
      _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  Future<void> _editCaption(String current) async {
    final controller = TextEditingController(text: current);
    final newCaption = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Caption'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration:
              const InputDecoration(hintText: 'Describe this memory…'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newCaption == null) return;
    try {
      await ref
          .read(mediaRepositoryProvider)
          .setCaption(widget.mediaId, newCaption.trim());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the caption.')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this photo?'),
        content:
            const Text('It will be removed from this entry and your album.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(mediaRepositoryProvider).delete(widget.mediaId);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the photo.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaAsync = ref.watch(mediaByIdProvider(widget.mediaId));
    final fileAsync = ref.watch(mediaOriginalFileProvider(widget.mediaId));

    final media = mediaAsync.value;
    final entryId = media?.entryId;
    final entryAsync =
        entryId == null ? null : ref.watch(photoEntryProvider(entryId));
    final entry = entryAsync?.value;

    final categories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];
    final category = _categoryOf(categories, entry?.categoryId);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.4),
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          FutureBuilder<bool>(
            future: WaxSealPhotoService.instance.isSecret(widget.mediaId),
            builder: (ctx, snap) {
              final isSecret = snap.data ?? false;
              return IconButton(
                icon: Icon(
                  isSecret ? Icons.lock : Icons.lock_open_outlined,
                  color: isSecret ? const Color(0xFFFBBF24) : Colors.white,
                ),
                tooltip: isSecret ? 'Protected by Wax Seal' : 'Seal as Secret Photo',
                onPressed: () async {
                  await WaxSealPhotoService.instance.toggleSecret(widget.mediaId);
                  if (mounted) setState(() {});
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── Zoomable original (spec §20) ────────────────────────
          Center(
            child: fileAsync.value != null
                ? WaxSealPhotoOverlay(
                    mediaId: widget.mediaId,
                    child: InteractiveViewer(
                      maxScale: 4,
                      child: Image.file(
                        fileAsync.value!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const _Unavailable(),
                      ),
                    ),
                  )
                : const _Unavailable(),
          ),

          // ── Details (spec §23) ──────────────────────────────────
          if (media != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                color: Colors.black.withValues(alpha: 0.55),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            DiaryDateFormat.longDate(media.createdAt),
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_note,
                              color: Colors.white70, size: 20),
                          tooltip: 'Edit caption',
                          onPressed: () =>
                              _editCaption(media.caption ?? ''),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.white70, size: 20),
                          tooltip: 'Delete photo',
                          onPressed: _delete,
                        ),
                      ],
                    ),
                    if ((media.caption ?? '').trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 6),
                        child: Text(
                          media.caption!,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 15),
                        ),
                      ),
                    if (entry != null) ...[
                      Text(
                        'From "'
                        '${(entry.title ?? '').trim().isEmpty ? 'untitled entry' : entry.title}'
                        '${category != null ? ' · ${category.name}' : ''}"',
                        style:
                            const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 10),
                      // ── View in Diary (spec §24) ─────────────────
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () {
                            context.push(
                              '${RouteNames.diaryEntryPath(entry.id)}'
                              '?focusMedia=${media.id}',
                            );
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.menu_book_outlined,
                              size: 18),
                          label: const Text('View in Diary'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.image_not_supported_outlined,
              size: 44, color: Colors.white54),
          SizedBox(height: 12),
          Text(
            'This photo is not available on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54),
          ),
        ],
      ),
    );
  }
}
