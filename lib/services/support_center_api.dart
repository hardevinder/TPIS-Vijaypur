import 'package:studentapp_new/core/session/session_vault.dart';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class SupportCenterApiException implements Exception {
  final String message;

  const SupportCenterApiException(this.message);

  @override
  String toString() => message;
}

class SupportCenterApi {
  static String get _baseUrl =>
      ApiService.baseUrl.replaceAll(RegExp(r'/+$'), '');

  static Future<String> _token() async {
    final preferences = await SharedPreferences.getInstance();
    final token =
        SessionVault.token;
    if (token == null || token.trim().isEmpty) {
      throw const SupportCenterApiException(
        'Your login session has expired.',
      );
    }
    return token.trim();
  }

  static Future<Map<String, String>> _headers() async => {
        'Accept': 'application/json',
        'Authorization': 'Bearer ${await _token()}',
      };

  static dynamic _decode(http.Response response) {
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = {'message': response.body};
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message =
          data is Map ? (data['message'] ?? data['error'])?.toString() : null;
      throw SupportCenterApiException(
        message?.trim().isNotEmpty == true
            ? message!
            : 'Support request failed (${response.statusCode}).',
      );
    }
    return data;
  }

  static Future<List<Map<String, dynamic>>> tickets({String? status}) async {
    final uri = Uri.parse('$_baseUrl/api/support/tickets').replace(
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final response = await http
        .get(uri, headers: await _headers())
        .timeout(const Duration(seconds: 25));
    final data = _decode(response);
    final rows = data is Map ? data['tickets'] : null;
    if (rows is! List) return <Map<String, dynamic>>[];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static Future<Map<String, dynamic>> ticket(String ticketNumber) async {
    final encodedNumber = Uri.encodeComponent(ticketNumber);
    final response = await http
        .get(
          Uri.parse('$_baseUrl/api/support/tickets/$encodedNumber'),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 25));
    return _ticketFrom(_decode(response));
  }

  static Future<Map<String, dynamic>> create({
    required String subject,
    required String description,
    required String category,
    String module = '',
    String priority = 'medium',
    bool sendPriority = true,
    List<String> filePaths = const [],
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/api/support/tickets'),
    );
    request.headers.addAll(await _headers());
    request.fields.addAll({
      'subject': subject,
      'description': description,
      'category': category,
      'module': module,
      'appType': 'mobile',
      if (sendPriority) 'priority': priority,
    });
    await _attachFiles(request, filePaths);
    return _sendMultipart(request);
  }

  static Future<Map<String, dynamic>> reply(
    String ticketNumber, {
    String message = '',
    List<String> filePaths = const [],
  }) async {
    final encodedNumber = Uri.encodeComponent(ticketNumber);
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/api/support/tickets/$encodedNumber/messages'),
    );
    request.headers.addAll(await _headers());
    request.fields['message'] = message;
    await _attachFiles(request, filePaths);
    return _sendMultipart(request);
  }

  static Future<Map<String, dynamic>> reopen(String ticketNumber) async {
    final encodedNumber = Uri.encodeComponent(ticketNumber);
    final headers = await _headers();
    headers['Content-Type'] = 'application/json';
    final response = await http
        .post(
          Uri.parse(
            '$_baseUrl/api/support/tickets/$encodedNumber/reopen',
          ),
          headers: headers,
          body: jsonEncode({'reason': 'Issue still requires attention.'}),
        )
        .timeout(const Duration(seconds: 25));
    return _ticketFrom(_decode(response));
  }

  static Future<void> _attachFiles(
    http.MultipartRequest request,
    List<String> filePaths,
  ) async {
    for (final path in filePaths.take(5)) {
      if (await File(path).exists()) {
        request.files.add(
          await http.MultipartFile.fromPath('attachments', path),
        );
      }
    }
  }

  static Future<Map<String, dynamic>> _sendMultipart(
    http.MultipartRequest request,
  ) async {
    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    return _ticketFrom(_decode(response));
  }

  static Map<String, dynamic> _ticketFrom(dynamic data) {
    return data is Map && data['ticket'] is Map
        ? Map<String, dynamic>.from(data['ticket'] as Map)
        : <String, dynamic>{};
  }
}
