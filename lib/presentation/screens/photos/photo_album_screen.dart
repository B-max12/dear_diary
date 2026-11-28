import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../domain/entities/diary_media.dart';
import '../../providers/media_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/photo_viewer.dart';

/// Photo Album (spec §23): grid of thumbnails, newest first.
/// Tap → full-screen viewer with entry details + "View in Diary".
class PhotoAlbumScreen extends ConsumerWidget {
  const PhotoAlbumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photosProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Photos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Photos',
            onPressed: () {
              ref.invalidate(photosProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Photos refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: photos.when(
          loading: () => const AppLoading(),
          error: (_, __) => AppError(
            message: "Couldn't load your photos.",
            onRetry: () => ref.invalidate(photosProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.photo_library_outlined,
                message:
                    'No memories captured yet.\nPhotos you add to entries appear here.',
              );
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 900
                    ? 5
                    : width >= 600
                        ? 4
                        : 3;
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: list.length,
                  itemBuilder: (context, index) =>
                      _PhotoTile(media: list[index]),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({required this.media});

  final DiaryMedia media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb = ref.watch(mediaThumbFileProvider(media.id)).value;

    return InkWell(
      key: ValueKey('photo-tile-${media.id}'),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => PhotoViewerScreen(mediaId: media.id),
        ),
      ),
      borderRadius: BorderRadius.circular(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          child: thumb != null
              ? Image.file(
                  thumb,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (_, __, ___) => const _TilePlaceholder(),
                )
              : const _TilePlaceholder(),
        ),
      ),
    );
  }
}

class _TilePlaceholder extends StatelessWidget {
  const _TilePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.image_outlined, color: Colors.white38),
    );
  }
}
