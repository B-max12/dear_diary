import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centralized access to environment configuration.
///
/// RULE: secrets are NEVER hard-coded anywhere in the codebase.
/// In local development, values load from `.env` (gitignored).
/// In Play Store / production builds, inject via `--dart-define`:
///   flutter build appbundle --release \
///     --dart-define=SUPABASE_URL=... \
///     --dart-define=SUPABASE_ANON_KEY=... \
///     --dart-define=GOOGLE_WEB_CLIENT_ID=...
abstract final class Env {
  static const String supabaseUrlKey = 'SUPABASE_URL';
  static const String supabaseAnonKeyKey = 'SUPABASE_ANON_KEY';

  /// Loads env from Flutter assets and from files next to the installed
  /// binary. Dotfiles often exist on disk but are missing from AssetManifest.
  static Future<void> ensureLoaded() async {
    try {
      await dotenv.load(fileName: '.env', isOptional: true);
    } on Object {
      // Fall through to filesystem paths.
    }

    final candidates = <File>[
      File('.env'),
      File('${Directory.current.path}/.env'),
    ];
    try {
      final bundleDir = File(Platform.resolvedExecutable).parent;
      candidates.addAll([
        File('${bundleDir.path}/.env'),
        File('${bundleDir.path}/data/flutter_assets/.env'),
      ]);
    } on Object {
      // Tests / platforms without a real executable path.
    }

    for (final file in candidates) {
      try {
        if (!file.existsSync()) continue;
        final contents = file.readAsStringSync();
        if (contents.trim().isEmpty) continue;
        dotenv.loadFromString(envString: contents, isOptional: true);
        if (_hasCustomSupabase) return;
      } on Object {
        continue;
      }
    }

    if (!dotenv.isInitialized) {
      dotenv.loadFromString(envString: '\n', isOptional: true);
    }
  }

  static bool get _hasCustomSupabase =>
      dotenv.isInitialized &&
      dotenv.env[supabaseUrlKey]?.trim().isNotEmpty == true &&
      dotenv.env[supabaseAnonKeyKey]?.trim().isNotEmpty == true;

  static String get supabaseUrl {
    final fromEnv = dotenv.isInitialized ? dotenv.env[supabaseUrlKey] : null;
    if (fromEnv != null && fromEnv.trim().isNotEmpty) {
      return fromEnv.trim();
    }
    return const String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  }

  static String get supabaseAnonKey {
    final fromEnv = dotenv.isInitialized ? dotenv.env[supabaseAnonKeyKey] : null;
    if (fromEnv != null && fromEnv.trim().isNotEmpty) {
      return fromEnv.trim();
    }
    return const String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  }

  /// Safely retrieves an optional environment variable without throwing.
  static String? maybeGet(String key) {
    if (!dotenv.isInitialized) return null;
    final val = dotenv.env[key];
    if (val == null || val.trim().isEmpty) return null;
    return val.trim();
  }

  /// True when all required values are present and non-empty.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Google OAuth Client ID (Android / Installed) set via .env or --dart-define.
  static String get googleClientId {
    final primary = maybeGet('GOOGLE_CLIENT_ID') ??
        const String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');
    if (primary.isNotEmpty) return primary;
    return googleWebClientId;
  }

  /// Google OAuth Web Client ID (used as serverClientId on Android).
  static String get googleWebClientId {
    final web = maybeGet('GOOGLE_WEB_CLIENT_ID') ??
        const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: '');
    if (web.isNotEmpty) return web;
    return maybeGet('GOOGLE_CLIENT_ID') ??
        const String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');
  }

  /// Google Maps & Routes API Key set via .env or --dart-define.
  static String get googleMapsApiKey {
    return maybeGet('GOOGLE_MAPS_API_KEY') ??
        const String.fromEnvironment('GOOGLE_MAPS_API_KEY', defaultValue: '');
  }
}

