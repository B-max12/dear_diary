import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../../services/google/google_auth_service.dart';
import '../../../services/google/google_drive_backup_service.dart';

/// StoryPad-inspired Storage Management screen showing local media,
/// database/backups, clearable cache, and Google Drive quota.
class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  State<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  bool _loading = true;
  int _mediaBytes = 0;
  int _dbAndBackupsBytes = 0;
  int _cacheBytes = 0;
  DriveStorageQuota? _driveQuota;

  @override
  void initState() {
    super.initState();
    _scanStorage();
  }

  Future<void> _scanStorage() async {
    setState(() => _loading = true);
    int media = 0;
    int dbSize = 0;
    int cache = 0;

    try {
      final docs = await getApplicationDocumentsDirectory();
      if (docs.existsSync()) {
        await for (final entity in docs.list(recursive: true)) {
          if (entity is! File) continue;
          final size = await entity.length();
          final p = entity.path.toLowerCase();
          if (p.endsWith('.sqlite') ||
              p.endsWith('.sqlite-wal') ||
              p.endsWith('.json') ||
              p.endsWith('.gz')) {
            dbSize += size;
          } else {
            media += size;
          }
        }
      }
      final temp = await getTemporaryDirectory();
      if (temp.existsSync()) {
        await for (final entity in temp.list(recursive: true)) {
          if (entity is File) cache += await entity.length();
        }
      }
    } catch (_) {}

    DriveStorageQuota? quota;
    if (GoogleAuthService.instance.isSignedIn) {
      quota = await GoogleDriveBackupService.instance.getDriveQuota();
    }

    if (mounted) {
      setState(() {
        _mediaBytes = media;
        _dbAndBackupsBytes = dbSize;
        _cacheBytes = cache;
        _driveQuota = quota;
        _loading = false;
      });
    }
  }

  Future<void> _clearCache() async {
    try {
      final temp = await getTemporaryDirectory();
      if (temp.existsSync()) {
        await for (final entity in temp.list()) {
          try {
            await entity.delete(recursive: true);
          } catch (_) {}
        }
      }
      await _scanStorage();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Temporary cache cleared.')),
        );
      }
    } catch (_) {}
  }

  String _fmt(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _mediaBytes + _dbAndBackupsBytes + _cacheBytes;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage Management'),
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: RefreshIndicator.adaptive(
        onRefresh: _scanStorage,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Text(
                'LOCAL STORAGE',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.perm_media_outlined),
              title: const Text('Photos, Voice & Attachments'),
              trailing: Text(_fmt(_mediaBytes)),
            ),
            ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: const Text('Database & Local Backups'),
              trailing: Text(_fmt(_dbAndBackupsBytes)),
            ),
            ListTile(
              leading: const Icon(Icons.cached_rounded),
              title: const Text('Cache & Ambient Audio'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_cacheBytes > 0)
                    TextButton(
                      onPressed: _clearCache,
                      child: const Text('Clear'),
                    ),
                  Text(_fmt(_cacheBytes)),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              title: Text(
                'Total Local Storage',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              trailing: Text(
                _fmt(total),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_driveQuota != null) ...[
              const Divider(height: 32),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'GOOGLE DRIVE CLOUD QUOTA',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: _driveQuota!.limitBytes > 0
                          ? (_driveQuota!.usageBytes / _driveQuota!.limitBytes)
                              .clamp(0.0, 1.0)
                          : 0.0,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_fmt(_driveQuota!.usageBytes)} used of ${_fmt(_driveQuota!.limitBytes)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

