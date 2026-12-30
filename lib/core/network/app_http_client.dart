import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../../constants/constants.dart';
import '../session/branch_store.dart';
import 'load_failures.dart';
import 'offline_cache.dart';

/// Raised (once per session) when the server rejects the signed-in user's token.
class SessionEvents {
  SessionEvents._();
  static final _expired = StreamController<void>.broadcast();
  static Stream<void> get expired => _expired.stream;
  static void notifyExpired() => _expired.add(null);
}

/// The single choke point for HTTP. `main` installs it with
/// `http.runWithClient`, so every `http.get/post/...` and `MultipartRequest`
/// in the app goes through it. It adds:
/// - the active branch (`X-Branch-Id`), exactly as the web client does,
/// - a default timeout for requests that set none,
/// - global handling of an expired session (401 on an authenticated request),
/// - a record of failed reads, so no page can pass a failure off as "empty",
/// - debug logging without query strings, bodies or tokens.
///
/// It never retries: a request whose outcome is unknown (for example a fee
/// receipt) must not be sent twice.
class AppHttpClient extends http.BaseClient {
  AppHttpClient([http.Client? inner]) : _inner = inner ?? _shared;

  /// One connection pool for the app. An [IOClient] is created directly
  /// because `http.Client()` would return this class again inside the zone.
  static final http.Client _shared = IOClient();

  /// Set on requests carrying a short-lived scoped token (Student 360), whose
  /// 401 must not end the user's own session. Removed before sending.
  static const scopedTokenHeader = 'x-tpis-scoped-token';

  static final String _apiHost = Uri.parse(Constants.apiBase).host;

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isApi = request.url.host == _apiHost;
    final scoped = request.headers.remove(scopedTokenHeader) != null;
    if (isApi) {
      request.headers.putIfAbsent('X-Client-Platform', () => 'Android');
      final branch = BranchStore.headerValue;
      if (branch != null && !request.url.path.startsWith('/branches')) {
        request.headers.putIfAbsent('X-Branch-Id', () => branch);
      }
    }
    final limit = request is http.MultipartRequest
        ? const Duration(minutes: 3)
        : const Duration(seconds: 45);
    final cacheKey = isApi && OfflineCache.covers(request.method, request.url)
        ? OfflineCache.keyFor(request.url,
            request.headers['Authorization'] ?? '', BranchStore.headerValue)
        : null;
    http.StreamedResponse response;
    try {
      response = await _inner.send(request).timeout(limit);
    } catch (e) {
      final saved = cacheKey == null ? null : await OfflineCache.get(cacheKey);
      if (saved == null) {
        if (isApi) {
          LoadFailures.note(request.method, request.url, failed: true);
        }
        rethrow;
      }
      LoadFailures.clear(); // the saved-data notice already explains it
      OfflineCache.showingSaved.value = saved.$1;
      return _fromSaved(saved.$2, request);
    }
    // The gateway answers these when the school server itself is down. A 500 is
    // a fault worth showing, so it is passed on.
    if (cacheKey != null &&
        const {502, 503, 504}.contains(response.statusCode)) {
      final saved = await OfflineCache.get(cacheKey);
      if (saved != null) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
        LoadFailures.clear();
        OfflineCache.showingSaved.value = saved.$1;
        return _fromSaved(saved.$2, request);
      }
    }
    if (isApi) {
      OfflineCache.showingSaved.value = null;
      LoadFailures.note(request.method, request.url,
          failed: response.statusCode >= 500);
    }
    if (cacheKey != null && response.statusCode == 200) {
      final bytes = await response.stream.toBytes();
      await OfflineCache.put(cacheKey, bytes);
      response = http.StreamedResponse(Stream.value(bytes), 200,
          contentLength: bytes.length,
          request: response.request,
          headers: response.headers,
          reasonPhrase: response.reasonPhrase);
    }
    if (kDebugMode) {
      debugPrint('${request.method} ${request.url.path} → '
          '${response.statusCode}');
    }
    if (isApi && !scoped && isSessionExpiry(response.statusCode, request)) {
      SessionEvents.notifyExpired();
    }
    return response;
  }

  static http.StreamedResponse _fromSaved(
          Uint8List body, http.BaseRequest request) =>
      http.StreamedResponse(Stream.value(body), 200,
          contentLength: body.length,
          request: request,
          headers: const {'content-type': 'application/json; charset=utf-8'});

  @visibleForTesting
  static bool isSessionExpiry(int status, http.BaseRequest request) {
    if (status != 401) return false;
    final auth = request.headers.entries
        .where((e) => e.key.toLowerCase() == 'authorization')
        .map((e) => e.value.trim());
    return auth.any((v) => v.length > 'Bearer '.length);
  }

  @override
  void close() {
    // The shared pool stays open for the next request.
    if (!identical(_inner, _shared)) _inner.close();
  }
}
