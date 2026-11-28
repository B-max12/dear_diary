import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

/// Helper to launch videos with the device's native video player across
/// Android (Intent + FileProvider via OpenFilex), Linux (xdg-open),
/// Windows, macOS, and iOS.
abstract final class VideoLauncher {
  static Future<bool> play(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return false;

    // 1. First priority: OpenFilex (native Intent on Android, QuickLook on iOS)
    try {
      final result = await OpenFilex.open(filePath);
      if (result.type == ResultType.done) {
        return true;
      }
    } catch (_) {}

    // 2. Desktop platforms fallback
    if (Platform.isLinux) {
      try {
        final res = await Process.run('xdg-open', [filePath]);
        if (res.exitCode == 0) return true;
      } catch (_) {}
    } else if (Platform.isMacOS) {
      try {
        final res = await Process.run('open', [filePath]);
        if (res.exitCode == 0) return true;
      } catch (_) {}
    } else if (Platform.isWindows) {
      try {
        final res = await Process.run('start', ['', filePath], runInShell: true);
        if (res.exitCode == 0) return true;
      } catch (_) {}
    }

    // 3. Fallback: url_launcher external application
    try {
      final uri = Uri.file(filePath);
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}

    return false;
  }
}
