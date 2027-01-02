import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'google_drive_config.dart';

class UnauthorizedDriveEmailException implements Exception {
  final String message;
  const UnauthorizedDriveEmailException(this.message);
  @override
  String toString() => message;
}

class DriveAuthException implements Exception {
  final String message;
  const DriveAuthException(this.message);
  @override
  String toString() => message;
}

/// Cross-platform Google Drive authentication locked strictly to
/// [GoogleDriveConfig.allowedDriveEmail].
class GoogleDriveAuthService {
  static const String _kAccessToken = 'om_drive_access_token_v1';
  static const String _kRefreshToken = 'om_drive_refresh_token_v1';
  static const String _kExpiryMs = 'om_drive_expiry_ms_v1';
  static const String _kEmail = 'om_drive_email_v1';

  final FlutterSecureStorage _secureStorage;
  final http.Client _http;
  GoogleSignIn? _googleSignIn;

  String? _cachedAccessToken;
  String? _cachedRefreshToken;
  DateTime? _cachedExpiry;
  String? _signedInEmail;
  HttpServer? _activeLoopbackServer;
  bool _signInCancelled = false;

  Future<void> cancelPendingSignIn() async {
    _signInCancelled = true;
    try {
      await _activeLoopbackServer?.close(force: true);
    } catch (_) {}
    _activeLoopbackServer = null;
  }

  GoogleDriveAuthService({
    FlutterSecureStorage? secureStorage,
    http.Client? httpClient,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _http = httpClient ?? http.Client();

  bool get isDesktop =>
      !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String? get signedInEmail => _signedInEmail;

  bool get isSignedIn =>
      _signedInEmail != null &&
      GoogleDriveConfig.isEmailAllowed(_signedInEmail) &&
      (_cachedAccessToken != null || _cachedRefreshToken != null);

  GoogleSignIn _mobileClient() {
    return _googleSignIn ??= GoogleSignIn(
      scopes: GoogleDriveConfig.oauthScopes,
    );
  }

  /// Restores existing session silently (no UI prompt).
  Future<bool> initialize() async {
    try {
      if (isMobile) {
        final client = _mobileClient();
        final account = await client.signInSilently();
        if (account == null) return false;
        if (!GoogleDriveConfig.isEmailAllowed(account.email)) {
          await disconnect();
          return false;
        }
        final auth = await account.authentication;
        _cachedAccessToken = auth.accessToken;
        _signedInEmail = account.email;
        return _cachedAccessToken != null;
      }

      if (isDesktop) {
        _cachedAccessToken = await _safeRead(_kAccessToken);
        _cachedRefreshToken = await _safeRead(_kRefreshToken);
        _signedInEmail = await _safeRead(_kEmail);
        final expStr = await _safeRead(_kExpiryMs);
        if (expStr != null) {
          final ms = int.tryParse(expStr);
          if (ms != null) {
            _cachedExpiry = DateTime.fromMillisecondsSinceEpoch(ms);
          }
        }
        if (_signedInEmail != null &&
            !GoogleDriveConfig.isEmailAllowed(_signedInEmail)) {
          await disconnect();
          return false;
        }
        if (_cachedRefreshToken != null || _cachedAccessToken != null) {
          final token = await getValidAccessToken();
          return token != null;
        }
      }
    } catch (e) {
      debugPrint('GoogleDriveAuthService.initialize warning: $e');
    }
    return false;
  }

  /// Interactive sign-in locked to [GoogleDriveConfig.allowedDriveEmail].
  Future<String> signIn() async {
    if (isMobile) {
      return _signInMobile();
    }
    if (isDesktop) {
      return _signInDesktop();
    }
    throw const DriveAuthException(
      'Google Drive sync is supported on Android, iOS, macOS, and Windows.',
    );
  }

  Future<String> _signInMobile() async {
    final client = _mobileClient();
    final GoogleSignInAccount? account;
    try {
      account = await client.signIn();
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('sign_in_failed') &&
          (msg.contains(': 10:') || msg.contains('Api10') || msg.contains('10:'))) {
        throw const DriveAuthException(
          'Android Google Sign-In configuration mismatch (Error 10). '
          'This APK\'s signing SHA-1 is not registered in Google Cloud Console, '
          'or use the APK signed with the registered keystore (78:3E:B8:...).',
        );
      }
      rethrow;
    }
    if (account == null) {
      throw const DriveAuthException('Google sign-in was cancelled.');
    }
    if (!GoogleDriveConfig.isEmailAllowed(account.email)) {
      await disconnect();
      throw const UnauthorizedDriveEmailException(
        GoogleDriveConfig.unauthorizedEmailError,
      );
    }
    final hasScope = await client.requestScopes([GoogleDriveConfig.driveScope]);
    if (!hasScope) {
      await disconnect();
      throw const DriveAuthException(
        'Google Drive permission (drive.file) was not granted.',
      );
    }
    final auth = await account.authentication;
    if (auth.accessToken == null || auth.accessToken!.isEmpty) {
      throw const DriveAuthException('Failed to obtain Google access token.');
    }
    _cachedAccessToken = auth.accessToken;
    _signedInEmail = account.email;
    return account.email;
  }

  Future<String> _signInDesktop() async {
    if (!GoogleDriveConfig.hasDesktopCredentials) {
      throw const DriveAuthException(
        'Desktop OAuth credentials missing. Launch with '
        '--dart-define=GOOGLE_DESKTOP_CLIENT_ID=... '
        '--dart-define=GOOGLE_DESKTOP_CLIENT_SECRET=...',
      );
    }

    final codeVerifier = _generateCodeVerifier();
    final codeChallenge = _generateCodeChallenge(codeVerifier);
    final state = _generateCodeVerifier(length: 24);

    _signInCancelled = false;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _activeLoopbackServer = server;
    final redirectUri = 'http://127.0.0.1:${server.port}/oauth2callback';

    try {
      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': GoogleDriveConfig.desktopClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': GoogleDriveConfig.oauthScopes.join(' '),
        'access_type': 'offline',
        'prompt': 'consent select_account',
        'login_hint': GoogleDriveConfig.allowedDriveEmail,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'state': state,
      });

      final launched = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const DriveAuthException(
          'Could not open browser for Google sign-in.',
        );
      }

      String? authCode;
      String? authError;

      try {
        await for (final request in server.timeout(const Duration(minutes: 2))) {
          if (request.uri.path == '/oauth2callback') {
            final returnedState = request.uri.queryParameters['state'];
            authError = request.uri.queryParameters['error'];
            authCode = request.uri.queryParameters['code'];

            final ok = authError == null &&
                authCode != null &&
                returnedState == state;
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.html
              ..write(
                ok
                    ? '<html><body style="font-family:sans-serif;padding:40px;text-align:center;">'
                        '<h2>Google Drive Connected</h2>'
                        '<p>You can close this window and return to OM Mavtar Khata Book.</p>'
                        '</body></html>'
                    : '<html><body style="font-family:sans-serif;padding:40px;text-align:center;">'
                        '<h2>Sign-in Cancelled or Failed</h2>'
                        '<p>Please return to OM Mavtar Khata Book.</p>'
                        '</body></html>',
              );
            await request.response.close();
            break;
          } else {
            request.response.statusCode = HttpStatus.notFound;
            await request.response.close();
          }
        }
      } on TimeoutException {
        throw const DriveAuthException(
          'Google sign-in timed out. Please click Connect and complete sign-in in your browser.',
        );
      }

      if (_signInCancelled) {
        throw const DriveAuthException('Google sign-in was cancelled.');
      }

      if (authError != null || authCode == null || authCode.isEmpty) {
        throw DriveAuthException(
          'Google sign-in failed: ${authError ?? "cancelled"}',
        );
      }

      final tokenResp = await _http.post(
        Uri.https('oauth2.googleapis.com', '/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'code': authCode,
          'client_id': GoogleDriveConfig.desktopClientId,
          'client_secret': GoogleDriveConfig.desktopClientSecret,
          'redirect_uri': redirectUri,
          'grant_type': 'authorization_code',
          'code_verifier': codeVerifier,
        },
      );

      if (tokenResp.statusCode != 200) {
        throw DriveAuthException(
          'Token exchange failed (${tokenResp.statusCode}): ${tokenResp.body}',
        );
      }

      final tokenJson =
          Map<String, dynamic>.from(jsonDecode(tokenResp.body) as Map);
      final accessToken = tokenJson['access_token']?.toString();
      final refreshToken = tokenJson['refresh_token']?.toString();
      final grantedScope = (tokenJson['scope'] ?? '').toString();
      final expiresIn = (tokenJson['expires_in'] as num?)?.toInt() ?? 3500;
      if (accessToken == null || accessToken.isEmpty) {
        throw const DriveAuthException('No access token returned by Google.');
      }
      if (!grantedScope.contains(GoogleDriveConfig.driveScope)) {
        await _revokeTokenSilently(accessToken);
        await disconnect();
        throw const DriveAuthException(
          'Google Drive permission (drive.file) was not ticked. Please click Connect again and check the Drive files permission box before clicking Continue.',
        );
      }

      final email = await _fetchUserEmail(accessToken);
      if (!GoogleDriveConfig.isEmailAllowed(email)) {
        await _revokeTokenSilently(accessToken);
        await disconnect();
        throw const UnauthorizedDriveEmailException(
          GoogleDriveConfig.unauthorizedEmailError,
        );
      }

      final expiry =
          DateTime.now().add(Duration(seconds: (expiresIn - 60).clamp(60, 3600)));
      _cachedAccessToken = accessToken;
      _cachedRefreshToken = refreshToken ?? _cachedRefreshToken;
      _cachedExpiry = expiry;
      _signedInEmail = email;

      await _persistDesktopTokens();
      return email;
    } finally {
      _activeLoopbackServer = null;
      try {
        await server.close(force: true);
      } catch (_) {}
    }
  }

  Future<String?> getValidAccessToken() async {
    if (isMobile) {
      final client = _mobileClient();
      final account = client.currentUser ?? await client.signInSilently();
      if (account == null) return null;
      if (!GoogleDriveConfig.isEmailAllowed(account.email)) {
        await disconnect();
        throw const UnauthorizedDriveEmailException(
          GoogleDriveConfig.unauthorizedEmailError,
        );
      }
      final auth = await account.authentication;
      _cachedAccessToken = auth.accessToken;
      _signedInEmail = account.email;
      return _cachedAccessToken;
    }

    if (_cachedAccessToken != null &&
        _cachedExpiry != null &&
        DateTime.now().isBefore(_cachedExpiry!)) {
      return _cachedAccessToken;
    }

    if (_cachedRefreshToken == null ||
        !GoogleDriveConfig.hasDesktopCredentials) {
      _cachedAccessToken = null;
      _signedInEmail = null;
      return null;
    }

    try {
      final resp = await _http.post(
        Uri.https('oauth2.googleapis.com', '/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': GoogleDriveConfig.desktopClientId,
          'client_secret': GoogleDriveConfig.desktopClientSecret,
          'refresh_token': _cachedRefreshToken!,
          'grant_type': 'refresh_token',
        },
      );
      if (resp.statusCode != 200) {
        return null;
      }
      final json = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      final newAccess = json['access_token']?.toString();
      final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3500;
      if (newAccess == null || newAccess.isEmpty) return null;

      _cachedAccessToken = newAccess;
      _cachedExpiry = DateTime.now()
          .add(Duration(seconds: (expiresIn - 60).clamp(60, 3600)));
      await _persistDesktopTokens();
      return _cachedAccessToken;
    } catch (_) {
      return null;
    }
  }

  Future<String> _fetchUserEmail(String accessToken) async {
    final resp = await _http.get(
      Uri.https('www.googleapis.com', '/oauth2/v3/userinfo'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (resp.statusCode != 200) {
      throw DriveAuthException(
        'Unable to verify Google account email (${resp.statusCode}).',
      );
    }
    final json = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    return (json['email'] ?? '').toString().trim();
  }

  Future<String?> _safeRead(String key) async {
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null) return val;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('fallback_$key');
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _secureStorage.write(key: key, value: value);
      return;
    } catch (_) {
      // Ad-hoc signed macOS builds lack Keychain entitlement (-34018); fall back cleanly.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fallback_$key', value);
    } catch (_) {}
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('fallback_$key');
    } catch (_) {}
  }

  Future<void> _persistDesktopTokens() async {
    if (_cachedAccessToken != null) {
      await _safeWrite(_kAccessToken, _cachedAccessToken!);
    }
    if (_cachedRefreshToken != null) {
      await _safeWrite(_kRefreshToken, _cachedRefreshToken!);
    }
    if (_cachedExpiry != null) {
      await _safeWrite(
        _kExpiryMs,
        _cachedExpiry!.millisecondsSinceEpoch.toString(),
      );
    }
    if (_signedInEmail != null) {
      await _safeWrite(_kEmail, _signedInEmail!);
    }
  }

  Future<void> _revokeTokenSilently(String? token) async {
    if (token == null || token.isEmpty) return;
    try {
      await _http.post(
        Uri.https('oauth2.googleapis.com', '/revoke', {'token': token}),
      );
    } catch (_) {}
  }

  /// Cleanly disconnects & clears stored tokens without throwing errors.
  Future<void> disconnect() async {
    try {
      if (isMobile) {
        final client = _mobileClient();
        await client.signOut();
        await client.disconnect();
      } else {
        await _revokeTokenSilently(_cachedRefreshToken ?? _cachedAccessToken);
      }
    } catch (_) {}
    _cachedAccessToken = null;
    _cachedRefreshToken = null;
    _cachedExpiry = null;
    _signedInEmail = null;
    await _safeDelete(_kAccessToken);
    await _safeDelete(_kRefreshToken);
    await _safeDelete(_kExpiryMs);
    await _safeDelete(_kEmail);
  }

  static String _generateCodeVerifier({int length = 64}) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rng = Random.secure();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static String _generateCodeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }
}

