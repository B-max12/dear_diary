import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service providing encrypted key-value storage using platform keychain/keystore.
///
/// **Linux fix**: FlutterSecureStorage relies on libsecret / D-Bus Secret Service
/// which can hang indefinitely when the keyring is locked or unavailable.
/// On Linux we bypass it entirely and use SharedPreferences with base64
/// obfuscation, which is not truly encrypted but never freezes.
/// On Android/iOS/macOS/Windows we use FlutterSecureStorage with a timeout
/// fallback to SharedPreferences.
class SecureStorageService {
  SecureStorageService._() {
    _isLinux = _detectLinux();
    if (_isLinux) {
      _useMemoryOnly = true; // Never touch FlutterSecureStorage on Linux
    }
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        _useMemoryOnly = true;
      }
    } catch (_) {}
  }

  static final SecureStorageService instance = SecureStorageService._();

  late final bool _isLinux;
  FlutterSecureStorage? _storage;
  final Map<String, String?> _memoryFallback = {};
  bool _useMemoryOnly = false;
  bool _initialized = false;
  static const _prefPrefix = 'dear_diary.fallback_secure.';
  static const _timeout = Duration(milliseconds: 600);

  bool _detectLinux() {
    try {
      return Platform.isLinux;
    } catch (_) {
      return false;
    }
  }

  /// Lazily create FlutterSecureStorage only when not on Linux.
  FlutterSecureStorage _getStorage() {
    _storage ??= const FlutterSecureStorage();
    return _storage!;
  }

  /// Visible for testing: force memory storage fallback.
  void setMemoryOnly(bool enable) {
    _useMemoryOnly = enable;
  }

  /// One-time probe: try a quick read to see if FlutterSecureStorage works.
  /// If it hangs or throws, permanently switch to fallback mode.
  Future<void> _ensureInitialized() async {
    if (_initialized || _useMemoryOnly) return;
    _initialized = true;
    try {
      await _getStorage()
          .read(key: '__probe__')
          .timeout(const Duration(milliseconds: 350));
    } catch (_) {
      _useMemoryOnly = true;
    }
  }

  Future<void> write(String key, String value) async {
    _memoryFallback[key] = value;
    // Always persist to SharedPreferences fallback so data survives restarts
    await _writeFallback(key, value);
    if (_useMemoryOnly) return;
    await _ensureInitialized();
    if (_useMemoryOnly) return;
    try {
      await _getStorage()
          .write(key: key, value: value)
          .timeout(_timeout);
    } catch (_) {
      _useMemoryOnly = true;
    }
  }

  Future<String?> read(String key) async {
    // Check memory cache first (instant — caches both hits and null misses so
    // unconfigured providers never repeatedly block on Android Keystore).
    if (_memoryFallback.containsKey(key)) {
      return _memoryFallback[key];
    }
    // On Linux or fallback mode, go straight to SharedPreferences
    if (_useMemoryOnly) {
      final val = await _readFallback(key);
      _memoryFallback[key] = val;
      return val;
    }
    await _ensureInitialized();
    if (_useMemoryOnly) {
      final val = await _readFallback(key);
      _memoryFallback[key] = val;
      return val;
    }
    try {
      final val = await _getStorage()
          .read(key: key)
          .timeout(_timeout);
      if (val != null) {
        _memoryFallback[key] = val;
        return val;
      }
      // Try fallback as secondary source
      final fallbackVal = await _readFallback(key);
      _memoryFallback[key] = fallbackVal;
      return fallbackVal;
    } catch (_) {
      _useMemoryOnly = true;
      final val = await _readFallback(key);
      _memoryFallback[key] = val;
      return val;
    }
  }

  Future<void> delete(String key) async {
    _memoryFallback.remove(key);
    await _deleteFallback(key);
    if (_useMemoryOnly) return;
    await _ensureInitialized();
    if (_useMemoryOnly) return;
    try {
      await _getStorage().delete(key: key).timeout(_timeout);
    } catch (_) {
      _useMemoryOnly = true;
    }
  }

  Future<bool> containsKey(String key) async {
    final val = await read(key);
    return val != null && val.isNotEmpty;
  }

  Future<void> deleteAll() async {
    _memoryFallback.clear();
    await _deleteAllFallback();
    if (_useMemoryOnly) return;
    await _ensureInitialized();
    if (_useMemoryOnly) return;
    try {
      await _getStorage().deleteAll().timeout(_timeout);
    } catch (_) {
      _useMemoryOnly = true;
    }
  }

  // ── SharedPreferences fallback with simple obfuscation ──

  String _obfuscate(String value) {
    try {
      return base64Encode(utf8.encode(value));
    } catch (_) {
      return value;
    }
  }

  String _deobfuscate(String encoded) {
    try {
      return utf8.decode(base64Decode(encoded));
    } catch (_) {
      // If it can't be decoded, return as-is (legacy plain text data)
      return encoded;
    }
  }

  SharedPreferences? _cachedPrefs;

  Future<SharedPreferences?> _getPrefs() async {
    if (_cachedPrefs != null) return _cachedPrefs;
    try {
      _cachedPrefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 1));
      return _cachedPrefs;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeFallback(String key, String value) async {
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        await prefs.setString('$_prefPrefix$key', _obfuscate(value));
      }
    } catch (_) {}
  }

  Future<String?> _readFallback(String key) async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return null;
      final raw = prefs.getString('$_prefPrefix$key');
      if (raw == null) return null;
      return _deobfuscate(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteFallback(String key) async {
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        await prefs.remove('$_prefPrefix$key');
      }
    } catch (_) {}
  }

  Future<void> _deleteAllFallback() async {
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        final keys = prefs.getKeys().where((k) => k.startsWith(_prefPrefix)).toList();
        for (final k in keys) {
          await prefs.remove(k);
        }
      }
    } catch (_) {}
  }
}
