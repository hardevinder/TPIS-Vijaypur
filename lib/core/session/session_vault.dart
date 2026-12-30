import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the bearer token in Android Keystore-backed storage.
///
/// The token is read once at start-up and then served synchronously from
/// memory, so call sites do not need their own storage access. Older versions
/// kept it in plain-text preferences: [init] moves it across and deletes it.
class SessionVault {
  SessionVault._();

  static const _key = 'tpis.authToken';
  static const _legacyKeys = ['authToken', 'token'];
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static String? _token;

  /// Current bearer token, or null when signed out.
  static String? get token => _token;
  static bool get isSignedIn => _token != null;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = _clean(await _read());
    if (_token == null) {
      for (final key in _legacyKeys) {
        final legacy = _clean(prefs.getString(key));
        if (legacy != null) {
          await save(legacy);
          break;
        }
      }
    }
    for (final key in _legacyKeys) {
      await prefs.remove(key);
    }
  }

  static Future<void> save(String token) async {
    _token = _clean(token);
    if (_token == null) return clear();
    try {
      await _storage.write(key: _key, value: _token);
    } catch (e) {
      // Keystore unavailable: keep the session in memory only. The user signs
      // in again next launch; the token is never written in plain text.
      debugPrint('Secure storage write failed: ${e.runtimeType}');
    }
  }

  static Future<void> clear() async {
    _token = null;
    try {
      await _storage.delete(key: _key);
    } catch (e) {
      debugPrint('Secure storage delete failed: ${e.runtimeType}');
    }
  }

  static Future<String?> _read() async {
    // The Keystore can be briefly unavailable just after a restart or an app
    // update, so a failed read is tried again before the session is given up.
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        return await _storage.read(key: _key);
      } catch (e) {
        debugPrint('Secure storage read failed: ${e.runtimeType}');
        if (attempt < 3) {
          await Future<void>.delayed(Duration(milliseconds: 150 * attempt));
        }
      }
    }
    // A restored backup or changed Keystore key makes old data unreadable.
    try {
      await _storage.deleteAll();
    } catch (_) {}
    return null;
  }

  static String? _clean(String? value) {
    final v = value?.trim();
    return v == null || v.isEmpty || v == 'null' ? null : v;
  }

  @visibleForTesting
  static void debugSetToken(String? token) => _token = _clean(token);
}
