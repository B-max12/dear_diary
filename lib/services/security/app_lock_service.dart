import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'secure_storage_service.dart';

/// Supported App Lock authentication methods.
enum AppLockType {
  /// 4-digit numeric PIN
  pin,

  /// Word / Alphanumeric passphrase
  password,

  /// Android-style 3x3 dot pattern
  pattern,
}

/// Service managing App Lock, Multi-Method authentication (PIN, Word, Pattern, Biometrics),
/// inline lock credentials, and exponential lockout.
/// Uses cryptographically secure random salt + iterative HMAC-SHA512 stored in hardware-backed SecureStorage.
class AppLockService {
  static const String _legacyPinHashKey = 'dear_diary.security.pin_hash';
  static const String _pinHashV2Key = 'dear_diary.security.pin_hash_v2';
  static const String _pinSaltV2Key = 'dear_diary.security.pin_salt_v2';
  static const String _enabledKey = 'dear_diary.security.app_lock_enabled';
  static const String _attemptCountKey = 'dear_diary.security.attempt_count';
  static const String _lastAttemptKey = 'dear_diary.security.last_attempt_timestamp';

  static const String _lockTypeKey = 'dear_diary.security.lock_type';
  static const String _biometricEnabledKey = 'dear_diary.security.biometric_enabled';

  static const String _inlineHashKey = 'dear_diary.security.inline_lock_hash';
  static const String _inlineSaltKey = 'dear_diary.security.inline_lock_salt';

  static const int _hashIterations = 100000;

  static bool _isPickerBypassActive = false;
  static bool _isBiometricAuthenticating = false;
  static DateTime? _lastUnlockedAt;

  /// True when an external file picker, camera, or system modal is currently active.
  static bool get isPickerBypassActive => _isPickerBypassActive;

  /// True when any system authentication or picker is bypassing the app lock.
  static bool get isBypassActive => _isPickerBypassActive || _isBiometricAuthenticating;

  /// True if the user successfully unlocked within the last 4 seconds.
  /// Prevents Android activity dismissal / resume bounce-locks.
  static bool get isRecentlyUnlocked {
    if (_lastUnlockedAt == null) return false;
    return DateTime.now().difference(_lastUnlockedAt!).inMilliseconds < 4000;
  }

  /// Marks the current moment as freshly unlocked.
  static void markUnlocked() {
    _lastUnlockedAt = DateTime.now();
  }

  /// Explicitly sets the picker bypass flag.
  static void setPickerBypass(bool active) {
    _isPickerBypassActive = active;
  }

  /// Runs an asynchronous action while temporarily suppressing app lock on resume.
  static Future<T> runWithPickerBypass<T>(Future<T> Function() action) async {
    _isPickerBypassActive = true;
    try {
      return await action();
    } finally {
      Future.delayed(const Duration(milliseconds: 1500), () {
        _isPickerBypassActive = false;
      });
    }
  }

  static AppLockType? _cachedLockType;
  static bool? _cachedIsEnabled;

  /// Cached active lock type (available synchronously once initialized).
  static AppLockType get cachedLockType => _cachedLockType ?? AppLockType.pin;

  /// Cached active lock enabled state.
  static bool get cachedIsEnabled => _cachedIsEnabled ?? false;

  /// Fast startup pre-cache of lock status to prevent UI flicker and route bounce.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_enabledKey);
      if (enabled != null) {
        _cachedIsEnabled = enabled;
      } else {
        final secureStorage = SecureStorageService.instance;
        final hash = await secureStorage.read(_pinHashV2Key);
        _cachedIsEnabled = hash != null;
      }

      final name = prefs.getString(_lockTypeKey);
      if (name != null) {
        _cachedLockType = switch (name) {
          'password' => AppLockType.password,
          'pattern' => AppLockType.pattern,
          _ => AppLockType.pin,
        };
      } else if (_cachedIsEnabled == true) {
        // Fallback: check if lock is active but lock type wasn't saved
        _cachedLockType = AppLockType.pin;
      }
    } catch (_) {}
  }

  // ── Lock Type Configuration ────────────────────────────────

  /// Retrieves active lock type (default: PIN).
  static Future<AppLockType> getLockType() async {
    if (_cachedLockType != null) return _cachedLockType!;
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_lockTypeKey);
    final type = switch (name) {
      'password' => AppLockType.password,
      'pattern' => AppLockType.pattern,
      _ => AppLockType.pin,
    };
    _cachedLockType = type;
    return type;
  }

  /// Sets the active lock type.
  static Future<void> setLockType(AppLockType type) async {
    _cachedLockType = type;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lockTypeKey, type.name);
  }

  // ── Biometric Authentication ───────────────────────────────

  /// Whether biometric unlock is enabled by user.
  static Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_biometricEnabledKey) ?? false;
  }

  /// Enables or disables biometric unlock.
  static Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricEnabledKey, enabled);
  }

  /// Checks whether device hardware supports biometrics.
  static Future<bool> canCheckBiometrics() async {
    try {
      final auth = LocalAuthentication();
      final canCheck = await auth.canCheckBiometrics;
      final isSupported = await auth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  /// Prompts native device biometrics (fingerprint / face).
  static Future<bool> authenticateBiometric({
    String localizedReason = 'Please authenticate to unlock Dear Diary',
  }) async {
    _isBiometricAuthenticating = true;
    try {
      final auth = LocalAuthentication();
      final authenticated = await auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (authenticated) {
        markUnlocked();
      }
      return authenticated;
    } catch (_) {
      return false;
    } finally {
      // Keep guard active during Android lifecycle resume after dialog dismisses
      Future.delayed(const Duration(milliseconds: 2500), () {
        _isBiometricAuthenticating = false;
      });
    }
  }

  // ── Secret / PIN Management ───────────────────────────────

  /// Sets a secret credential (PIN, password text, or pattern representation)
  /// with HMAC-SHA512 and random salt in hardware SecureStorage.
  static Future<void> setSecret(String secret, {AppLockType type = AppLockType.pin}) async {
    final saltBytes = _generateRandomSalt();
    final hash = _hashWithSalt(secret, saltBytes);

    final secureStorage = SecureStorageService.instance;
    await secureStorage.write(_pinHashV2Key, hash);
    await secureStorage.write(_pinSaltV2Key, base64Encode(saltBytes));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    await prefs.setString(_lockTypeKey, type.name);
    await prefs.remove(_legacyPinHashKey);
    await _resetAttempts();

    _cachedIsEnabled = true;
    _cachedLockType = type;
  }

  /// Sets a 4-digit PIN (backwards compatible).
  static Future<void> setPin(String pin) => setSecret(pin, type: AppLockType.pin);

  /// Verifies a secret against the stored hash.
  static Future<bool> verifySecret(String secret) async {
    if (await _isLockedOut()) return false;

    final secureStorage = SecureStorageService.instance;
    final storedHash = await secureStorage.read(_pinHashV2Key);
    final storedSalt = await secureStorage.read(_pinSaltV2Key);

    if (storedHash != null && storedSalt != null) {
      final saltBytes = base64Decode(storedSalt);
      final inputHash = _hashWithSalt(secret, saltBytes);
      final correct = inputHash == storedHash;

      if (correct) {
        await _resetAttempts();
        return true;
      } else {
        await _recordFailedAttempt();
        return false;
      }
    }

    // Check legacy plain SHA-256 hash in SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final legacyHash = prefs.getString(_legacyPinHashKey);
    if (legacyHash != null) {
      final inputLegacyHash = _legacyHash(secret);
      if (inputLegacyHash == legacyHash) {
        await setSecret(secret, type: AppLockType.pin);
        return true;
      } else {
        await _recordFailedAttempt();
        return false;
      }
    }

    return true;
  }

  /// Verifies PIN against stored hash (backwards compatible).
  static Future<bool> verifyPin(String pin) => verifySecret(pin);

  /// Removes the lock and disables app lock.
  static Future<void> removePin() async {
    final secureStorage = SecureStorageService.instance;
    await secureStorage.delete(_pinHashV2Key);
    await secureStorage.delete(_pinSaltV2Key);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyPinHashKey);
    await prefs.setBool(_enabledKey, false);
    await _resetAttempts();

    _cachedIsEnabled = false;
  }

  /// Whether App Lock is active.
  static Future<bool> isEnabled() async {
    if (_cachedIsEnabled != null) return _cachedIsEnabled!;

    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_enabledKey);
    if (enabled != null) {
      _cachedIsEnabled = enabled;
      return enabled;
    }

    final secureStorage = SecureStorageService.instance;
    final hash = await secureStorage.read(_pinHashV2Key);
    final active = hash != null;
    _cachedIsEnabled = active;
    return active;
  }

  // ── Inline Lock Credentials (Req 12) ───────────────────────

  /// Sets a custom password specifically for inline locks.
  static Future<void> setInlinePassword(String password) async {
    final saltBytes = _generateRandomSalt();
    final hash = _hashWithSalt(password, saltBytes);

    final secureStorage = SecureStorageService.instance;
    await secureStorage.write(_inlineHashKey, hash);
    await secureStorage.write(_inlineSaltKey, base64Encode(saltBytes));
  }

  /// Verifies an inline password (or falls back to primary App Lock secret if none set).
  static Future<bool> verifyInlinePassword(String password) async {
    final secureStorage = SecureStorageService.instance;
    final storedHash = await secureStorage.read(_inlineHashKey);
    final storedSalt = await secureStorage.read(_inlineSaltKey);

    if (storedHash != null && storedSalt != null) {
      final saltBytes = base64Decode(storedSalt);
      final inputHash = _hashWithSalt(password, saltBytes);
      return inputHash == storedHash;
    }

    // If no custom inline password, verify against app lock credential
    return verifySecret(password);
  }

  /// Checks if a custom inline lock password has been configured.
  static Future<bool> hasCustomInlinePassword() async {
    final secureStorage = SecureStorageService.instance;
    final hash = await secureStorage.read(_inlineHashKey);
    return hash != null;
  }

  // ── Lockout Management ────────────────────────────────────

  static Future<bool> isLockedOut() => _isLockedOut();

  static Future<int> lockoutSecondsRemaining() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_attemptCountKey) ?? 0;
    if (count < 5) return 0;
    final lastAttempt = prefs.getInt(_lastAttemptKey) ?? 0;
    final elapsed = DateTime.now().millisecondsSinceEpoch - lastAttempt;
    final lockoutMs = _lockoutDurationMs(count);
    final remaining = lockoutMs - elapsed;
    return remaining > 0 ? (remaining / 1000).ceil() : 0;
  }

  // ── Private ───────────────────────────────────────────────

  static List<int> _generateRandomSalt() {
    final rnd = Random.secure();
    return List<int>.generate(16, (_) => rnd.nextInt(256));
  }

  static String _hashWithSalt(String secret, List<int> saltBytes) {
    final hmac = Hmac(sha512, saltBytes);
    List<int> current = hmac.convert(utf8.encode(secret)).bytes;
    for (int i = 1; i < _hashIterations; i++) {
      current = hmac.convert(current).bytes;
    }
    return base64Encode(current);
  }

  static String _legacyHash(String pin) {
    return sha256.convert(utf8.encode('dear_diary_app_lock_$pin')).toString();
  }

  static Future<bool> _isLockedOut() async {
    return await lockoutSecondsRemaining() > 0;
  }

  static Future<void> _recordFailedAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt(_attemptCountKey) ?? 0) + 1;
    await prefs.setInt(_attemptCountKey, count);
    await prefs.setInt(_lastAttemptKey, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> _resetAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_attemptCountKey);
    await prefs.remove(_lastAttemptKey);
  }

  static int _lockoutDurationMs(int attemptCount) => switch (attemptCount) {
        >= 5 => 16000,
        4 => 8000,
        3 => 4000,
        2 => 2000,
        _ => 1000,
      };
}
