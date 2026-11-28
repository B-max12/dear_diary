import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/user_profile.dart';

/// Reusable avatar widget that reliably resolves remote Supabase avatars,
/// local document storage avatars, and SharedPreferences cached paths.
class UserAvatar extends StatefulWidget {
  const UserAvatar({
    super.key,
    required this.user,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
  });

  final UserProfile? user;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  String? _resolvedPath;

  @override
  void initState() {
    super.initState();
    _checkAvatar();
  }

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user?.avatarUrl != widget.user?.avatarUrl ||
        oldWidget.user?.id != widget.user?.id) {
      _checkAvatar();
    }
  }

  Future<void> _checkAvatar() async {
    final user = widget.user;
    if (user == null) {
      if (mounted) setState(() => _resolvedPath = null);
      return;
    }

    if (user.avatarUrl != null && user.avatarUrl!.trim().isNotEmpty) {
      if (mounted) setState(() => _resolvedPath = user.avatarUrl);
      return;
    }

    // Check SharedPreferences cache
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedUrl = prefs.getString('dear_diary.profile.avatar_url_${user.id}');
      if (cachedUrl != null && cachedUrl.trim().isNotEmpty) {
        if (mounted) setState(() => _resolvedPath = cachedUrl);
        return;
      }

      final cachedLocal = prefs.getString('dear_diary.profile.local_avatar_${user.id}');
      if (cachedLocal != null && cachedLocal.trim().isNotEmpty && File(cachedLocal).existsSync()) {
        if (mounted) setState(() => _resolvedPath = cachedLocal);
        return;
      }

      // Check standard document path
      final appDir = await getApplicationDocumentsDirectory();
      final localFile = File('${appDir.path}/avatars/avatar_${user.id}.jpg');
      if (localFile.existsSync()) {
        if (mounted) setState(() => _resolvedPath = localFile.path);
        return;
      }
    } catch (_) {}

    if (mounted) setState(() => _resolvedPath = null);
  }

  ImageProvider? _imageProvider(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return NetworkImage(path);
    }
    try {
      final file = File(path);
      if (file.existsSync()) {
        return FileImage(file);
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = widget.backgroundColor ?? theme.colorScheme.primary.withValues(alpha: 0.15);
    final fg = widget.foregroundColor ?? theme.colorScheme.primary;
    final image = _imageProvider(_resolvedPath);

    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: bg,
      foregroundColor: fg,
      backgroundImage: image,
      child: image == null
          ? Icon(Icons.person, size: widget.radius * 1.1)
          : null,
    );
  }
}
