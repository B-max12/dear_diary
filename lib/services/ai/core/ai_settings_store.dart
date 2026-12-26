import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../security/secure_storage_service.dart';

/// Secure persistence store for AI provider credentials and preferences.
///
/// API keys are stored exclusively in platform-encrypted keychain/keystore via [SecureStorageService].
/// Non-sensitive preferences (active provider, model selection, custom endpoints)
/// are stored in [SharedPreferences].
class AISettingsStore {
  AISettingsStore({SecureStorageService? secureStorage})
      : _secureStorage = secureStorage ?? SecureStorageService.instance;

  final SecureStorageService _secureStorage;
  final Map<String, dynamic> _memoryPrefs = {};
  bool _useMemoryPrefs = false;
  SharedPreferences? _cachedPrefs;

  static bool _dotEnvChecked = false;
  static final Map<String, String> _dotEnvCache = {};

  Future<SharedPreferences> _getPrefs() async {
    return _cachedPrefs ??= await SharedPreferences.getInstance();
  }

  static Map<String, String> _loadDotEnvOnce() {
    if (_dotEnvChecked) return _dotEnvCache;
    _dotEnvChecked = true;
    try {
      // Never do synchronous disk I/O on mobile UI threads.
      if (Platform.isAndroid || Platform.isIOS) return _dotEnvCache;
      final envFile = File('.env');
      if (envFile.existsSync()) {
        for (final line in envFile.readAsLinesSync()) {
          final trimmed = line.trim();
          if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
          final split = trimmed.split('=');
          if (split.length >= 2) {
            final key = split[0].trim().toLowerCase();
            final val = split.sublist(1).join('=').trim();
            if (val.isNotEmpty) _dotEnvCache[key] = val;
          }
        }
      }
    } catch (_) {}
    return _dotEnvCache;
  }

  /// Visible for tests/CLI: force in-memory preference storage.
  void setMemoryOnly(bool enable) {
    _useMemoryPrefs = enable;
    _secureStorage.setMemoryOnly(enable);
  }

  static const String _keyPrefix = 'ai_key_';
  static const String _activeProviderKey = 'ai_active_provider';
  static const String _aiEnabledKey = 'ai_feature_enabled';
  static const String _baseUrlPrefix = 'ai_base_url_';
  static const String _modelPrefix = 'ai_model_';

  // ── Sensitive Credentials ────────────────────────────────────────

  /// Retrieves the decrypted API key for [provider].
  /// Falls back to environment variables in .env if not explicitly stored.
  Future<String?> getApiKey(String provider) async {
    final stored = await _secureStorage.read('$_keyPrefix$provider');
    if (stored != null && stored.trim().isNotEmpty) {
      return stored.trim();
    }

    // Check compile-time --dart-define (production build security)
    final pLower = provider.toLowerCase();
    final defineKey = switch (pLower) {
      'gemini' => const String.fromEnvironment('GEMINI_API_KEY'),
      'openai' => const String.fromEnvironment('OPENAI_API_KEY'),
      'groq' => const String.fromEnvironment('GROQ_API_KEY'),
      'claude' || 'anthropic' => const String.fromEnvironment('ANTHROPIC_API_KEY'),
      'deepseek' => const String.fromEnvironment('DEEPSEEK_API_KEY'),
      'ollama' => const String.fromEnvironment('OLLAMA_API_KEY'),
      _ => '',
    };
    if (defineKey.isNotEmpty) {
      return defineKey;
    }

    if (dotenv.isInitialized) {
      final pUpper = provider.toUpperCase();
      final envKey = dotenv.env[pLower] ??
          dotenv.env[pUpper] ??
          dotenv.env['${pUpper}_API_KEY'] ??
          dotenv.env['${pLower}_api_key'];
      if (envKey != null && envKey.trim().isNotEmpty) {
        return envKey.trim();
      }
    }

    // Direct .env file inspection fallback (cached once; skipped on mobile)
    final envMap = _loadDotEnvOnce();
    final cachedEnv = envMap[pLower] ?? envMap['${pLower}_api_key'];
    if (cachedEnv != null && cachedEnv.isNotEmpty) {
      return cachedEnv;
    }

    return null;
  }

  /// Securely stores or clears the API key for [provider].
  Future<void> setApiKey(String provider, String? key) async {
    final storageKey = '$_keyPrefix$provider';
    if (key == null || key.trim().isEmpty) {
      await _secureStorage.delete(storageKey);
    } else {
      await _secureStorage.write(storageKey, key.trim());
    }
  }

  /// Checks if an API key exists for [provider].
  Future<bool> hasApiKey(String provider) async {
    final key = await getApiKey(provider);
    return key != null && key.isNotEmpty;
  }

  /// Deletes the API key for [provider].
  Future<void> deleteApiKey(String provider) async {
    await _secureStorage.delete('$_keyPrefix$provider');
  }

  // ── Non-sensitive Settings ───────────────────────────────────────

  /// Gets the currently selected active provider identifier (defaults to 'mock').
  Future<String> getActiveProvider() async {
    if (_useMemoryPrefs) {
      return _memoryPrefs[_activeProviderKey] as String? ?? 'mock';
    }
    try {
      final prefs = await _getPrefs();
      return prefs.getString(_activeProviderKey) ?? 'mock';
    } catch (_) {
      _useMemoryPrefs = true;
      return _memoryPrefs[_activeProviderKey] as String? ?? 'mock';
    }
  }

  /// Sets the active provider identifier.
  Future<void> setActiveProvider(String provider) async {
    _memoryPrefs[_activeProviderKey] = provider;
    if (_useMemoryPrefs) return;
    try {
      final prefs = await _getPrefs();
      await prefs.setString(_activeProviderKey, provider);
    } catch (_) {
      _useMemoryPrefs = true;
    }
  }

  /// Gets whether AI features are globally enabled in the app.
  Future<bool> getAiEnabled() async {
    if (_useMemoryPrefs) {
      return _memoryPrefs[_aiEnabledKey] as bool? ?? true;
    }
    try {
      final prefs = await _getPrefs();
      return prefs.getBool(_aiEnabledKey) ?? true;
    } catch (_) {
      _useMemoryPrefs = true;
      return _memoryPrefs[_aiEnabledKey] as bool? ?? true;
    }
  }

  /// Enables or disables AI features globally.
  Future<void> setAiEnabled(bool enabled) async {
    _memoryPrefs[_aiEnabledKey] = enabled;
    if (_useMemoryPrefs) return;
    try {
      final prefs = await _getPrefs();
      await prefs.setBool(_aiEnabledKey, enabled);
    } catch (_) {
      _useMemoryPrefs = true;
    }
  }

  /// Gets custom API base URL for [provider] (e.g. for custom proxies or local models).
  Future<String?> getBaseUrl(String provider) async {
    if (_useMemoryPrefs) {
      return _memoryPrefs['$_baseUrlPrefix$provider'] as String?;
    }
    try {
      final prefs = await _getPrefs();
      return prefs.getString('$_baseUrlPrefix$provider');
    } catch (_) {
      _useMemoryPrefs = true;
      return _memoryPrefs['$_baseUrlPrefix$provider'] as String?;
    }
  }

  /// Sets custom API base URL for [provider].
  Future<void> setBaseUrl(String provider, String? url) async {
    final key = '$_baseUrlPrefix$provider';
    if (url == null || url.trim().isEmpty) {
      _memoryPrefs.remove(key);
    } else {
      _memoryPrefs[key] = url.trim();
    }
    if (_useMemoryPrefs) return;
    try {
      final prefs = await _getPrefs();
      if (url == null || url.trim().isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, url.trim());
      }
    } catch (_) {
      _useMemoryPrefs = true;
    }
  }

  /// Gets model override for [provider], if set by user.
  Future<String?> getModel(String provider) async {
    if (_useMemoryPrefs) {
      return _memoryPrefs['$_modelPrefix$provider'] as String?;
    }
    try {
      final prefs = await _getPrefs();
      return prefs.getString('$_modelPrefix$provider');
    } catch (_) {
      _useMemoryPrefs = true;
      return _memoryPrefs['$_modelPrefix$provider'] as String?;
    }
  }

  /// Sets model override for [provider].
  Future<void> setModel(String provider, String? model) async {
    final key = '$_modelPrefix$provider';
    if (model == null || model.trim().isEmpty) {
      _memoryPrefs.remove(key);
    } else {
      _memoryPrefs[key] = model.trim();
    }
    if (_useMemoryPrefs) return;
    try {
      final prefs = await _getPrefs();
      if (model == null || model.trim().isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, model.trim());
      }
    } catch (_) {
      _useMemoryPrefs = true;
    }
  }

  // ── Utility ──────────────────────────────────────────────────────

  /// Formats an API key for safe UI display (e.g., "sk-a...7x9Q").
  static String maskKey(String? key) {
    if (key == null || key.isEmpty) return '';
    if (key.length <= 8) return '••••••••';
    final start = key.substring(0, 4);
    final end = key.substring(key.length - 4);
    return '$start••••••••$end';
  }
}
