import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/local/files/media_file_service.dart';
import '../providers/media_providers.dart';
import '../providers/sync_providers.dart';

/// Document embed: inline `dear-doc` supporting PDF, DOCX, XLSX, PPTX, TXT, CSV, JSON, ODT, etc.
class DearDocEmbed extends Embeddable {
  DearDocEmbed({
    required this.filePath,
    required this.fileName,
    required this.fileExtension,
    required this.fileSizeBytes,
    this.mediaId,
    this.storagePath,
    this.localPath,
  }) : super(
          'dear-doc',
          jsonEncode({
            // Durable cloud reference in 'path' when available, fallback to local filePath
            'path': storagePath ?? filePath,
            'name': fileName,
            'ext': fileExtension.toLowerCase().replaceAll('.', ''),
            'size': fileSizeBytes,
            if (mediaId != null) 'mediaId': mediaId,
            if (storagePath != null) 'storagePath': storagePath,
            if (localPath != null || filePath.isNotEmpty)
              'localPath': localPath ?? filePath,
          }),
        );

  final String filePath;
  final String fileName;
  final String fileExtension;
  final int fileSizeBytes;
  final String? mediaId;
  final String? storagePath;
  final String? localPath;

  factory DearDocEmbed.fromData(dynamic data) {
    if (data is Map<String, dynamic>) {
      return DearDocEmbed(
        filePath: data['path'] as String? ?? '',
        fileName: data['name'] as String? ?? 'Document',
        fileExtension: data['ext'] as String? ?? 'doc',
        fileSizeBytes: (data['size'] as num?)?.toInt() ?? 0,
        mediaId: data['mediaId'] as String?,
        storagePath: data['storagePath'] as String?,
        localPath: data['localPath'] as String?,
      );
    }
    if (data is String) {
      try {
        final map = jsonDecode(data) as Map<String, dynamic>;
        return DearDocEmbed(
          filePath: map['path'] as String? ?? '',
          fileName: map['name'] as String? ?? 'Document',
          fileExtension: map['ext'] as String? ?? 'doc',
          fileSizeBytes: (map['size'] as num?)?.toInt() ?? 0,
          mediaId: map['mediaId'] as String?,
          storagePath: map['storagePath'] as String?,
          localPath: map['localPath'] as String?,
        );
      } catch (_) {
        // Fallback for pipe-separated format
        final parts = data.split('|');
        return DearDocEmbed(
          filePath: parts.isNotEmpty ? parts[0] : '',
          fileName: parts.length > 1 ? parts[1] : 'Document',
          fileExtension: parts.length > 2 ? parts[2] : 'doc',
          fileSizeBytes: parts.length > 3 ? int.tryParse(parts[3]) ?? 0 : 0,
        );
      }
    }
    return DearDocEmbed(
      filePath: '',
      fileName: 'Document',
      fileExtension: 'doc',
      fileSizeBytes: 0,
    );
  }
}

/// EmbedBuilder for `dear-doc`.
class DearDocEmbedBuilder extends EmbedBuilder {
  DearDocEmbedBuilder({this.gap = 20});

  final double gap;

  @override
  String get key => 'dear-doc';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final value = embedContext.node.value;
    final DearDocEmbed embed = value is DearDocEmbed
        ? value
        : DearDocEmbed.fromData(value.data);

    return _DocumentEmbedCard(embed: embed);
  }
}

class _DocumentEmbedCard extends ConsumerStatefulWidget {
  const _DocumentEmbedCard({required this.embed});

  final DearDocEmbed embed;

  @override
  ConsumerState<_DocumentEmbedCard> createState() => _DocumentEmbedCardState();
}

class _DocumentEmbedCardState extends ConsumerState<_DocumentEmbedCard> {
  bool _isOpening = false;
  String? _statusMessage;

  String get _fileName => widget.embed.fileName;
  String get _fileExt => widget.embed.fileExtension.toLowerCase();
  int get _fileSize => widget.embed.fileSizeBytes;

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  IconData _getIconForExt(String ext) {
    return switch (ext) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'doc' || 'docx' || 'odt' || 'rtf' => Icons.description_outlined,
      'xls' || 'xlsx' || 'csv' || 'ods' => Icons.table_chart_outlined,
      'ppt' || 'pptx' || 'odp' => Icons.slideshow_outlined,
      'json' || 'xml' || 'html' || 'js' => Icons.code_outlined,
      'txt' || 'log' || 'md' => Icons.article_outlined,
      'zip' || 'tar' || 'gz' || '7z' => Icons.folder_zip_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  Color _getColorForExt(String ext) {
    return switch (ext) {
      'pdf' => Colors.red.shade700,
      'doc' || 'docx' || 'odt' || 'rtf' => Colors.blue.shade700,
      'xls' || 'xlsx' || 'csv' || 'ods' => Colors.green.shade700,
      'ppt' || 'pptx' || 'odp' => Colors.deepOrange.shade700,
      'json' || 'xml' || 'html' || 'js' => Colors.purple.shade700,
      'txt' || 'log' || 'md' => Colors.blueGrey.shade700,
      'zip' || 'tar' || 'gz' || '7z' => Colors.amber.shade800,
      _ => Colors.teal.shade700,
    };
  }

  Future<void> _openDocument() async {
    if (_isOpening) return;
    setState(() {
      _isOpening = true;
      _statusMessage = null;
    });

    try {
      File? targetFile;

      // 1. Fast local cache lookup
      final localCandidate = widget.embed.localPath;
      if (localCandidate != null && localCandidate.isNotEmpty) {
        final f = File(localCandidate);
        if (await f.exists()) {
          targetFile = f;
        }
      }

      // 2. Check filePath if it points directly to an existing local file
      if (targetFile == null && widget.embed.filePath.isNotEmpty) {
        final f = File(widget.embed.filePath);
        if (await f.exists()) {
          targetFile = f;
        }
      }

      // 3. Check mediaDirectory by mediaId if available
      final mediaId = widget.embed.mediaId;
      if (targetFile == null && mediaId != null && mediaId.isNotEmpty) {
        try {
          final mediaDir = await ref.read(mediaDirectoryProvider.future);
          final f = MediaFileService.documentFileIn(
            mediaDir,
            mediaId,
            extension: _fileExt,
          );
          if (await f.exists()) {
            targetFile = f;
          }
        } catch (_) {}
      }

      // 4. Fallback: Download from cloud Supabase Storage if missing locally
      if (targetFile == null) {
        var cloudPath = widget.embed.storagePath;

        // If storagePath not set directly, check if filePath looks like storagePath
        if (cloudPath == null || cloudPath.isEmpty) {
          final pathStr = widget.embed.filePath;
          if (pathStr.contains('/documents/') &&
              !pathStr.startsWith('/data/') &&
              !pathStr.startsWith('/home/') &&
              !pathStr.startsWith('C:\\')) {
            cloudPath = pathStr;
          }
        }

        // Query media row if we have mediaId but no storagePath
        if ((cloudPath == null || cloudPath.isEmpty) &&
            mediaId != null &&
            mediaId.isNotEmpty) {
          try {
            final media =
                await ref.read(mediaRepositoryProvider).getById(mediaId);
            if (media != null && media.storagePath.isNotEmpty) {
              cloudPath = media.storagePath;
            }
          } catch (_) {}
        }

        if (cloudPath != null && cloudPath.isNotEmpty) {
          print(
              '[DocumentEmbed] Document missing on device. Downloading from Supabase Storage "$cloudPath"...');
          if (mounted) {
            setState(() => _statusMessage = 'Downloading...');
          }
          final cloud = ref.read(cloudDataSourceProvider);
          final bytes = await cloud.downloadFile(cloudPath);
          if (bytes != null && bytes.isNotEmpty) {
            final mediaDir = await ref.read(mediaDirectoryProvider.future);
            final saveFile = mediaId != null && mediaId.isNotEmpty
                ? MediaFileService.documentFileIn(mediaDir, mediaId,
                    extension: _fileExt)
                : File('${mediaDir.path}/${widget.embed.fileName}');
            await saveFile.writeAsBytes(bytes);
            targetFile = saveFile;
            print(
                '[DocumentEmbed] Download complete and saved to ${saveFile.path} (${bytes.length} bytes)');
          } else {
            print(
                '[DocumentEmbed] Cloud download returned null or empty bytes for "$cloudPath"');
          }
        }
      }

      if (targetFile == null || !await targetFile.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Document file not found locally or in cloud storage.')),
          );
        }
        return;
      }

      final openPath = targetFile.path;
      print('[DocumentEmbed] Opening document: $openPath');

      // Try open_filex first
      final result = await OpenFilex.open(openPath);
      if (result.type == ResultType.done) return;

      // Platform specific native fallbacks
      if (Platform.isLinux) {
        await Process.run('xdg-open', [openPath]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [openPath]);
      } else if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', openPath]);
      } else {
        // On mobile (Android / iOS), share the file so any document reader can open it
        try {
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(openPath)],
              text: _fileName,
            ),
          );
        } catch (_) {
          final uri = Uri.file(openPath);
          await launchUrl(uri);
        }
      }
    } catch (e, st) {
      print('[DocumentEmbed] Error opening document: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open document: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isOpening = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _shareDocument() async {
    try {
      File? targetFile;
      final localCandidate = widget.embed.localPath;
      if (localCandidate != null && localCandidate.isNotEmpty) {
        final f = File(localCandidate);
        if (await f.exists()) targetFile = f;
      }
      if (targetFile == null && widget.embed.filePath.isNotEmpty) {
        final f = File(widget.embed.filePath);
        if (await f.exists()) targetFile = f;
      }
      if (targetFile == null) {
        await _openDocument();
        return;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(targetFile.path)],
          text: _fileName,
        ),
      );
    } catch (e) {
      debugPrint('[DocumentEmbed] Share error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extColor = _getColorForExt(_fileExt);
    final extIcon = _getIconForExt(_fileExt);
    final formattedSize = _formatSize(_fileSize);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      constraints: const BoxConstraints(maxWidth: 420),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: extColor.withValues(alpha: 0.35), width: 1.2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openDocument,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Icon Avatar
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: extColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: _isOpening
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: extColor),
                          )
                        : Icon(extIcon, color: extColor, size: 26),
                  ),
                ),
                const SizedBox(width: 14),

                // Name, Extension & Size
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _fileName,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: extColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _fileExt.toUpperCase(),
                              style: TextStyle(
                                color: extColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _statusMessage ?? formattedSize,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _statusMessage != null
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: _statusMessage != null
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),

                // Share / Export Button
                IconButton(
                  icon: const Icon(Icons.share_outlined, size: 18),
                  tooltip: 'Share Document',
                  visualDensity: VisualDensity.compact,
                  onPressed: _shareDocument,
                ),

                // Action Open Button
                IconButton(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  tooltip: 'Open Document',
                  visualDensity: VisualDensity.compact,
                  onPressed: _openDocument,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
