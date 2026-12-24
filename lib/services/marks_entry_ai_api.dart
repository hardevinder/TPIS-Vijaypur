import 'package:studentapp_new/core/session/session_vault.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class MarksEntryAiApi {
  const MarksEntryAiApi._();

  static Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = SessionVault.token?.trim();
    return {
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static String _error(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final message = decoded['message'] ?? decoded['error'];
        if (message != null && '$message'.trim().isNotEmpty) return '$message';
      }
    } catch (_) {}
    return fallback;
  }

  static Future<Map<String, dynamic>> analyzeScan({
    required String path,
    required dynamic examScheduleId,
    required List<String> selectedComponentIds,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiService.baseUrl}/marks-entry/ai-analyze'),
    );
    request.headers.addAll(await _headers());
    request.fields['exam_schedule_id'] = '$examScheduleId';
    request.fields['selected_component_ids'] = jsonEncode(selectedComponentIds);
    request.files
        .add(await http.MultipartFile.fromPath('marks_document', path));

    final response = await http.Response.fromStream(
      await request.send().timeout(const Duration(seconds: 180)),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_error(response.body, 'Could not analyze marks sheet.'));
    }
    final decoded = jsonDecode(response.body);
    final data =
        decoded is Map && decoded['data'] is Map ? decoded['data'] : decoded;
    return Map<String, dynamic>.from(data as Map);
  }
}
