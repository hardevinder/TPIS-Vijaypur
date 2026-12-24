import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';

import '../../constants/constants.dart';
import '../session/session_vault.dart';

/// An API failure with a message that is safe to show to the user.
class ApiException implements Exception {
  final String message;
  final int? status;

  /// Server error code, for example `RBAC_FORBIDDEN`.
  final String? code;

  /// True when a write may or may not have reached the server.
  final bool uncertain;

  const ApiException(this.message,
      {this.status, this.code, this.uncertain = false});

  bool get isForbidden => status == 403;
  bool get isOffline => status == null;

  @override
  String toString() => message;
}

class ApiFile {
  final String field;
  final String name;
  final Uint8List bytes;
  const ApiFile(this.field, this.name, this.bytes);
}

/// Small typed wrapper used by all new features.
class Api {
  Api._();

  static Uri uri(String path, [Map<String, dynamic>? query]) {
    final base = Uri.parse('${Constants.apiBase}$path');
    final merged = <String, String>{...base.queryParameters};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) merged[k] = '$v';
    });
    return base.replace(queryParameters: merged.isEmpty ? null : merged);
  }

  static Map<String, String> headers({String? token, bool json = false}) {
    final t = token ?? SessionVault.token;
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  static Future<dynamic> get(String path, [Map<String, dynamic>? query]) =>
      send('GET', path, query: query);
  static Future<dynamic> post(String path, [Object? body]) =>
      send('POST', path, body: body ?? const {});
  static Future<dynamic> put(String path, [Object? body]) =>
      send('PUT', path, body: body ?? const {});
  static Future<dynamic> patch(String path, [Object? body]) =>
      send('PATCH', path, body: body ?? const {});
  static Future<dynamic> delete(String path, [Object? body]) =>
      send('DELETE', path, body: body);

  static Future<dynamic> send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    List<ApiFile>? files,
    Map<String, String>? extraHeaders,
  }) async {
    final response = await _raw(method, path,
        query: query, body: body, files: files, extraHeaders: extraHeaders);
    return _decode(response);
  }

  /// Downloads a document (PDF, image, spreadsheet).
  static Future<Uint8List> bytes(String path,
      [Map<String, dynamic>? query]) async {
    final response = await _raw('GET', path, query: query);
    if (response.bodyBytes.isEmpty) {
      throw const ApiException('The server returned an empty document.');
    }
    return response.bodyBytes;
  }

  /// Downloads a document that the server builds from a request body.
  static Future<Uint8List> postForBytes(String path, Object body) async {
    final response = await _raw('POST', path, body: body);
    if (response.bodyBytes.isEmpty) {
      throw const ApiException('The server returned an empty document.');
    }
    return response.bodyBytes;
  }

  static Future<http.Response> _raw(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    List<ApiFile>? files,
    Map<String, String>? extraHeaders,
  }) async {
    final target = uri(path, query);
    final write = method != 'GET';
    late http.BaseRequest request;
    if (files != null) {
      final multipart = http.MultipartRequest(method, target)
        ..headers.addAll(headers());
      if (body is Map) {
        body.forEach((k, v) {
          if (v == null) return;
          multipart.fields['$k'] = v is List || v is Map ? jsonEncode(v) : '$v';
        });
      }
      for (final f in files) {
        final type = lookupMimeType(f.name, headerBytes: f.bytes) ??
            'application/octet-stream';
        multipart.files.add(http.MultipartFile.fromBytes(f.field, f.bytes,
            filename: f.name, contentType: MediaType.parse(type)));
      }
      request = multipart;
    } else {
      final plain = http.Request(method, target)
        ..headers.addAll(headers(json: body != null));
      if (body != null) plain.body = jsonEncode(body);
      request = plain;
    }
    if (extraHeaders != null) request.headers.addAll(extraHeaders);

    http.Response response;
    final client = http.Client();
    try {
      response = await http.Response.fromStream(await client.send(request));
    } on TimeoutException {
      throw ApiException(
          write
              ? 'The server did not answer in time. Check whether the change was saved before trying again.'
              : 'The server took too long to answer. Please try again.',
          uncertain: write);
    } on SocketException {
      throw const ApiException(
          'No connection to the school server. Check your internet and try again.');
    } on http.ClientException {
      throw ApiException(
          write
              ? 'The connection was interrupted. Check whether the change was saved before trying again.'
              : 'The connection was interrupted. Please try again.',
          uncertain: write);
    } finally {
      client.close();
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    throw errorFrom(response.statusCode, response.body);
  }

  static dynamic _decode(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const ApiException('The server sent an unreadable response.');
    }
  }

  /// Maps an error response to a friendly message. Server internals such as
  /// SQL or HTML error pages are never shown.
  static ApiException errorFrom(int status, String body) {
    String? message;
    String? code;
    try {
      final j = jsonDecode(body);
      if (j is Map) {
        final m = j['message'] ?? j['error'] ?? j['msg'];
        if (m is String) message = m.trim();
        if (m is Map && m['message'] is String) message = m['message'];
        code = j['code']?.toString();
      }
    } catch (_) {}
    if (message != null &&
        (message.isEmpty ||
            message.length > 300 ||
            RegExp(r'(SELECT |INSERT |ER_|Sequelize|<html|at .*\.js)')
                .hasMatch(message))) {
      message = null;
    }
    if (code == 'RBAC_FORBIDDEN') {
      message = 'Your administrator has withdrawn this permission.';
    }
    return ApiException(
      message ??
          switch (status) {
            400 || 422 => 'Some of the details are not valid.',
            401 => 'Your session has expired. Please sign in again.',
            403 => 'You do not have permission to do this.',
            404 => 'This record or service is not available.',
            409 => 'This conflicts with an existing record.',
            413 => 'The file is too large.',
            429 => 'Too many requests. Please wait a moment.',
            >= 500 =>
              'The school server had a problem. Please try again later.',
            _ => 'Something went wrong ($status).',
          },
      status: status,
      code: code,
    );
  }
}

/// Text for any error caught in a screen.
String friendlyError(Object error) => error is ApiException
    ? error.message
    : error is TimeoutException
        ? 'The server took too long to answer. Please try again.'
        : error is SocketException
            ? 'No connection to the school server.'
            : 'Something went wrong. Please try again.';
