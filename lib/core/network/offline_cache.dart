import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Last good responses of a few read-only pages, so they still open without a
/// connection. Fees, health, chat, staff records and anything editable are
/// deliberately not stored. Files are app-private, excluded from backup and
/// removed at sign-out.
class OfflineCache {
  OfflineCache._();

  static const _paths = [
    '/period-class-teacher-subject/',
    '/periods',
    '/circulars',
    '/student-assignments/student',
    '/diaries/student/feed',
    '/academic-calendar',
    '/exam-schedules',
    '/api/learning-resources',
    '/attendance/student/me',
  ];
  static const _maxBytes = 1024 * 1024;
  static const _maxAge = Duration(days: 14);

  /// When not null, what is on screen was saved at this time.
  static final ValueNotifier<DateTime?> showingSaved = ValueNotifier(null);

  static Directory? _dir;
  static Future<void> init() async {
    try {
      _dir = await Directory(
              '${(await getApplicationSupportDirectory()).path}/offline')
          .create(recursive: true);
    } catch (_) {
      _dir = null;
    }
  }

  static bool covers(String method, Uri uri) =>
      method == 'GET' && _paths.any(uri.path.startsWith);

  static String keyFor(Uri uri, String token, String? branch) =>
      '${hash(token)}|${branch ?? ''}|${uri.path}?${uri.query}';

  /// Stable 64-bit FNV-1a, used for file names only.
  static String hash(String s) {
    var h = 0xcbf29ce484222325;
    for (final b in utf8.encode(s)) {
      h = (h ^ b) * 0x100000001b3;
    }
    return h.toUnsigned(64).toRadixString(16);
  }

  static File? _file(String key) =>
      _dir == null ? null : File('${_dir!.path}/${hash(key)}.json');

  static Future<void> put(String key, List<int> body) async {
    if (body.length > _maxBytes) return;
    try {
      await _file(key)?.writeAsString(jsonEncode({
        'key': key,
        'at': DateTime.now().toIso8601String(),
        'body': base64Encode(body)
      }));
    } catch (_) {}
  }

  static Future<(DateTime, Uint8List)?> get(String key) async {
    try {
      final f = _file(key);
      if (f == null || !await f.exists()) return null;
      final j = jsonDecode(await f.readAsString());
      final at = DateTime.parse(j['at']);
      if (j['key'] != key || DateTime.now().difference(at) > _maxAge) {
        return null;
      }
      return (at, base64Decode(j['body']));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    showingSaved.value = null;
    try {
      await _dir?.delete(recursive: true);
    } catch (_) {}
    await init();
  }

  @visibleForTesting
  static set debugDirectory(Directory d) => _dir = d;
}
