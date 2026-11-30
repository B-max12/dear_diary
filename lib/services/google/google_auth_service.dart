import 'dart:async';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/googleapis_auth.dart' as gapis;
import '../../core/config/env.dart';

/// Centralized service for Google Authentication and Google APIs authorization.
class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _accessTokenKey = 'dear_diary.google.provider_token';
  static const String _refreshTokenKey = 'dear_diary.google.provider_refresh_token';
  static const String _tokenSavedAtKey = 'dear_diary.google.provider_token_saved_at';

  static const List<String> identityScopes = [
    'email',
    'profile',
  ];

  static const List<String> calendarScopes = [
    'https://www.googleapis.com/auth/calendar',
    'https://www.googleapis.com/auth/calendar.events',
  ];

  static const List<String> gmailScopes = [
    'https://www.googleapis.com/auth/gmail.readonly',
    'https://www.googleapis.com/auth/gmail.send',
  ];

  static const List<String> peopleScopes = [
    'https://www.googleapis.com/auth/contacts.readonly',
  ];

  static const List<String> driveScopes = [
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  /// Non-sensitive scopes requested at initial login so any Gmail account
  /// can sign in without triggering unverified sensitive-scope blocks.
  static const List<String> loginScopes = [
    ...identityScopes,
  ];

  static final List<String> signInScopes = [
    ...identityScopes,
    ...calendarScopes,
    ...driveScopes,
  ];

  static final List<String> allScopes = [
    ...identityScopes,
    ...calendarScopes,
    ...gmailScopes,
    ...peopleScopes,
    ...driveScopes,
  ];

  static bool get isSupportedPlatform =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  bool _initialized = false;
  GoogleSignInAccount? _currentUser;

  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null;

  /// Stream of Google authentication events
  Stream<GoogleSignInAccount?> get userStream =>
      GoogleSignIn.instance.authenticationEvents.map((event) {
        if (event is GoogleSignInAuthenticationEventSignIn) {
          _currentUser = event.user;
          return event.user;
        } else if (event is GoogleSignInAuthenticationEventSignOut) {
          _currentUser = null;
          return null;
        }
        return _currentUser;
      });

  /// Ensures GoogleSignIn is initialized once.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      if (isAndroid) {
        // google_sign_in_android (v7+) requires serverClientId when
        // google-services.json (default_web_client_id) is not present.
        final serverClientId = Env.googleWebClientId;
        if (serverClientId.isEmpty) {
          throw StateError(
            'Google Drive sign-in is not configured in this build '
            '(missing GOOGLE_WEB_CLIENT_ID). Build with --dart-define-from-file=.env '
            'or install the official GitHub Release APK.',
          );
        }
        await GoogleSignIn.instance.initialize(
          serverClientId: serverClientId,
        );
      } else {
        final clientId = Env.googleClientId;
        await GoogleSignIn.instance.initialize(
          clientId: clientId.isNotEmpty ? clientId : null,
        );
      }
      _initialized = true;

      // Try lightweight restore of previous sign-in
      final accountFuture = GoogleSignIn.instance.attemptLightweightAuthentication();
      if (accountFuture != null) {
        _currentUser = await accountFuture;
      }
    } catch (e) {
      debugPrint('[GoogleAuthService] Initialization warning: $e');
      _initialized = true;
    }
  }

  /// Triggers interactive Google sign-in with the specified scope hints.
  /// Defaults to [loginScopes] (`email`, `profile`) for incremental auth.
  Future<GoogleSignInAccount?> signIn({
    List<String>? scopes,
    bool forceAccountPicker = false,
  }) async {
    if (!isSupportedPlatform) {
      throw UnsupportedError(
        'Google Sign-In is supported on Android, iOS, and Web.',
      );
    }
    await initialize();
    try {
      if (forceAccountPicker) {
        try {
          await GoogleSignIn.instance.disconnect();
        } catch (_) {
          await GoogleSignIn.instance.signOut();
        }
        _currentUser = null;
      }
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      // On Android (google_sign_in v7+ / Credential Manager), authenticate()
      // should only request basic identity scopes; sensitive scopes like
      // drive.appdata are requested via authorizationClient.authorizeScopes().
      final requestedScopes = isAndroid ? loginScopes : (scopes ?? loginScopes);
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: requestedScopes,
      );
      _currentUser = account;
      return account;
    } catch (e) {
      debugPrint('[GoogleAuthService] Sign-in error: $e');
      rethrow;
    }
  }

  /// Persists Google OAuth provider tokens securely for seamless API calls.
  Future<void> saveProviderTokens({
    String? accessToken,
    String? refreshToken,
  }) async {
    try {
      if (accessToken != null && accessToken.isNotEmpty) {
        await _secureStorage.write(key: _accessTokenKey, value: accessToken);
        await _secureStorage.write(
          key: _tokenSavedAtKey,
          value: DateTime.now().toUtc().toIso8601String(),
        );
      }
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
      }
    } catch (e) {
      debugPrint('[GoogleAuthService] Failed saving provider tokens: $e');
    }
  }

  /// Returns the securely stored Google access/provider token, if fresh or present.
  Future<String?> getStoredAccessToken() async {
    try {
      return await _secureStorage.read(key: _accessTokenKey);
    } catch (_) {
      return null;
    }
  }

  /// Clears stored provider tokens on sign-out.
  Future<void> clearStoredTokens() async {
    try {
      await _secureStorage.delete(key: _accessTokenKey);
      await _secureStorage.delete(key: _refreshTokenKey);
      await _secureStorage.delete(key: _tokenSavedAtKey);
    } catch (_) {}
  }

  /// Signs out from Google.
  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
      _currentUser = null;
      await clearStoredTokens();
    } catch (e) {
      debugPrint('[GoogleAuthService] Sign-out error: $e');
    }
  }

  /// Obtains an authenticated HTTP client for Google APIs with the given scopes.
  Future<gapis.AuthClient?> getAuthClient({List<String>? scopes}) async {
    await initialize();
    var user = _currentUser;
    final targetScopes = scopes ?? allScopes;

    if (user == null) {
      user = await signIn(scopes: targetScopes);
      if (user == null) return null;
    }

    try {
      var auth = await user.authorizationClient.authorizationForScopes(
        targetScopes,
      );
      auth ??= await user.authorizationClient.authorizeScopes(targetScopes);
      await saveProviderTokens(accessToken: auth.accessToken);
      return auth.authClient(scopes: targetScopes);
    } catch (e) {
      debugPrint('[GoogleAuthService] Error obtaining AuthClient: $e');
      return null;
    }
  }
}
