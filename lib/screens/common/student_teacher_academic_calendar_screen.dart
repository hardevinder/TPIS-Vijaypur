// lib/screens/common/academic_calendar_view_screen.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../services/api_service.dart';

class StudentTeacherAcademicCalendarScreen extends StatefulWidget {
  final String roleLabel;

  const StudentTeacherAcademicCalendarScreen({
    super.key,
    this.roleLabel = 'School',
  });

  @override
  State<StudentTeacherAcademicCalendarScreen> createState() =>
      _StudentTeacherAcademicCalendarScreenState();
}

class _StudentTeacherAcademicCalendarScreenState
    extends State<StudentTeacherAcademicCalendarScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _sessionController = TextEditingController();

  bool _loading = true;
  bool _downloading = false;
  String? _error;
  List<AcademicCalendarModel> _calendars = [];

  static const Color _primary = Color(0xFF2563EB);
  static const Color _purple = Color(0xFF7C3AED);
  static const Color _green = Color(0xFF16A34A);
  static const Color _softBg = Color(0xFFF8FAFC);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _text = Color(0xFF0F172A);
  static const Color _muted = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _loadCalendars();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  Future<void> _loadCalendars() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await AcademicCalendarApi.fetchPublishedCalendars(
        search: _searchController.text,
        academicSession: _sessionController.text,
      );
      if (!mounted) return;
      setState(() => _calendars = rows);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _cleanError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEvents(AcademicCalendarModel calendar) async {
    final id = calendar.id;
    if (id == null) {
      _toast('Calendar ID missing.');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CalendarEventsSheet(calendar: calendar),
    );
  }

  Future<void> _downloadPdf(AcademicCalendarModel calendar) async {
    final id = calendar.id;
    if (id == null) {
      _toast('Calendar ID missing.');
      return;
    }

    setState(() => _downloading = true);
    try {
      final bytes = await AcademicCalendarApi.downloadPdfBytes(id);
      final dir = await getTemporaryDirectory();
      final safeSession = _safeFileName(calendar.academicSession.isEmpty
          ? '${calendar.id}'
          : calendar.academicSession);
      final file = File('${dir.path}/Academic_Calendar_$safeSession.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await OpenFilex.open(file.path);
    } catch (e) {
      _toast(_cleanError(e));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _clearFilters() {
    _searchController.clear();
    _sessionController.clear();
    _loadCalendars();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _cleanError(Object error) {
    var text = error.toString();
    if (text.startsWith('Exception: ')) text = text.substring(11);
    return text;
  }

  String _safeFileName(String value) {
    return value.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
  }

  String _prettyDate(String raw) {
    if (raw.trim().isEmpty) return '-';
    try {
      final parsed = DateTime.parse(raw);
      return DateFormat('dd MMM yyyy').format(parsed);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _softBg,
      appBar: AppBar(
        title: const Text('Academic Calendar'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _loadCalendars,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCalendars,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _heroCard(),
            const SizedBox(height: 14),
            _filterCard(),
            const SizedBox(height: 14),
            if (_loading) ...[
              const SizedBox(height: 120),
              const Center(child: CircularProgressIndicator()),
            ] else if (_error != null) ...[
              _messageCard(
                icon: Icons.error_outline_rounded,
                title: 'Could not load calendar',
                message: _error!,
                actionText: 'Retry',
                onAction: _loadCalendars,
              ),
            ] else if (_calendars.isEmpty) ...[
              _messageCard(
                icon: Icons.event_busy_rounded,
                title: 'No published academic calendar',
                message:
                    'No published calendar is available for the selected filters yet.',
                actionText: 'Clear filters',
                onAction: _clearFilters,
              ),
            ] else ...[
              _summaryStrip(),
              const SizedBox(height: 12),
              ..._calendars.map(_calendarCard),
            ],
          ],
        ),
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_primary, _purple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -24,
            right: -18,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(0.18)),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.roleLabel} Calendar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'View holidays, exams, PTMs, events and academic planning in one place.',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.84),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _loadCalendars(),
            decoration: InputDecoration(
              hintText: 'Search title / remarks',
              prefixIcon: const Icon(Icons.search_rounded),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _sessionController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _loadCalendars(),
                  decoration: InputDecoration(
                    hintText: 'Session e.g. 2026-27',
                    prefixIcon: const Icon(Icons.school_rounded),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _loadCalendars,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Apply'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryStrip() {
    final totalEvents = _calendars.length;
    final sessions = _calendars.map((e) => e.academicSession).toSet().length;

    return Row(
      children: [
        Expanded(
          child: _miniSummary(
            icon: Icons.calendar_today_rounded,
            label: 'Calendars',
            value: '$totalEvents',
            color: _primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _miniSummary(
            icon: Icons.school_rounded,
            label: 'Sessions',
            value: '$sessions',
            color: _green,
          ),
        ),
      ],
    );
  }

  Widget _miniSummary({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: _muted, fontSize: 12)),
                Text(
                  value,
                  style: const TextStyle(
                    color: _text,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarCard(AcademicCalendarModel calendar) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _openEvents(calendar),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_primary, _purple],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.event_available_rounded,
                        color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          calendar.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: _text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          calendar.schoolName.isEmpty
                              ? 'Academic Session ${calendar.academicSession}'
                              : '${calendar.schoolName} • ${calendar.academicSession}',
                          style: const TextStyle(color: _muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _green.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'Published',
                      style: TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _infoPill(
                      Icons.play_circle_outline_rounded,
                      'Start',
                      _prettyDate(calendar.startDate),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _infoPill(
                      Icons.flag_circle_rounded,
                      'End',
                      _prettyDate(calendar.endDate),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _infoPill(
                Icons.work_history_rounded,
                'Working Days',
                calendar.totalWorkingDays == null
                    ? '-'
                    : '${calendar.totalWorkingDays}',
              ),
              if (calendar.remarks.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  calendar.remarks,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, height: 1.35),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openEvents(calendar),
                      icon: const Icon(Icons.list_alt_rounded),
                      label: const Text('Open Calendar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed:
                          _downloading ? null : () => _downloadPdf(calendar),
                      icon: _downloading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded),
                      label: const Text('PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoPill(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _softBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(icon, color: _primary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(fontSize: 11, color: _muted)),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _text,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageCard({
    required IconData icon,
    required String title,
    required String message,
    required String actionText,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Icon(icon, color: _muted, size: 42),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: _text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.35),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(actionText),
          ),
        ],
      ),
    );
  }
}

class AcademicCalendarModel {
  final int? id;
  final String title;
  final String academicSession;
  final String status;
  final String schoolName;
  final String startDate;
  final String endDate;
  final int? totalWorkingDays;
  final String remarks;

  const AcademicCalendarModel({
    required this.id,
    required this.title,
    required this.academicSession,
    required this.status,
    required this.schoolName,
    required this.startDate,
    required this.endDate,
    required this.totalWorkingDays,
    required this.remarks,
  });

  factory AcademicCalendarModel.fromJson(Map<String, dynamic> json) {
    final school = _calendarAsMap(json['school'] ?? json['School']);
    return AcademicCalendarModel(
      id: _calendarInt(json['id'] ?? json['calendar_id']),
      title: _calendarString(
        json['title'] ?? json['name'],
        fallback: 'Academic Calendar',
      ),
      academicSession: _calendarString(
        json['academic_session'] ??
            json['session'] ??
            json['session_name'] ??
            json['academicSession'],
        fallback: '-',
      ),
      status: _calendarStatus(json),
      schoolName: _calendarString(
        json['school_name'] ?? school?['name'] ?? school?['school_name'],
      ),
      startDate: _calendarDate(json['start_date'] ?? json['startDate']),
      endDate: _calendarDate(json['end_date'] ?? json['endDate']),
      totalWorkingDays: _calendarInt(
        json['total_working_days'] ??
            json['working_days'] ??
            json['workingDays'],
      ),
      remarks: _calendarString(json['remarks'] ?? json['description']),
    );
  }

  bool get isPublished {
    final value = status.trim().toLowerCase();
    return value == 'published' || value == 'publish' || value == 'active';
  }
}

class AcademicCalendarEventModel {
  final int? id;
  final String title;
  final String type;
  final String date;
  final String startDate;
  final String endDate;
  final String description;
  final String venue;

  const AcademicCalendarEventModel({
    required this.id,
    required this.title,
    required this.type,
    required this.date,
    required this.startDate,
    required this.endDate,
    required this.description,
    required this.venue,
  });

  factory AcademicCalendarEventModel.fromJson(Map<String, dynamic> json) {
    return AcademicCalendarEventModel(
      id: _calendarInt(json['id'] ?? json['event_id']),
      title: _calendarString(
        json['title'] ??
            json['name'] ??
            json['event_title'] ??
            json['eventTitle'],
        fallback: 'Calendar Event',
      ),
      type: _calendarString(
        json['type'] ?? json['event_type'] ?? json['eventType'],
        fallback: 'OTHER',
      ),
      date: _calendarDate(
        json['date'] ?? json['event_date'] ?? json['eventDate'],
      ),
      startDate: _calendarDate(json['start_date'] ?? json['startDate']),
      endDate: _calendarDate(json['end_date'] ?? json['endDate']),
      description: _calendarString(
        json['description'] ?? json['remarks'] ?? json['note'],
      ),
      venue: _calendarString(json['venue'] ?? json['location']),
    );
  }
}

class AcademicCalendarNoteModel {
  final int? id;
  final String month;
  final String title;
  final String text;
  final String startDate;
  final String endDate;
  final String color;

  const AcademicCalendarNoteModel({
    required this.id,
    required this.month,
    required this.title,
    required this.text,
    required this.startDate,
    required this.endDate,
    required this.color,
  });

  factory AcademicCalendarNoteModel.fromJson(Map<String, dynamic> json) {
    return AcademicCalendarNoteModel(
      id: _calendarInt(json['id'] ?? json['note_id']),
      month: _calendarDate(
        json['note_month'] ?? json['month'] ?? json['month_date'],
      ),
      title: _calendarString(
        json['title'] ?? json['heading'],
        fallback: 'Monthly Note',
      ),
      text: _calendarString(
        json['note_text'] ?? json['text'] ?? json['description'],
      ),
      startDate: _calendarDate(json['start_date'] ?? json['startDate']),
      endDate: _calendarDate(json['end_date'] ?? json['endDate']),
      color: _calendarString(json['color'], fallback: '#2563EB'),
    );
  }

  String get sortDate {
    if (month.isNotEmpty) return month;
    if (startDate.isNotEmpty) return startDate;
    return endDate;
  }

  String get dateRange {
    if (startDate.isEmpty && endDate.isEmpty) return '';
    if (startDate.isEmpty) return endDate;
    if (endDate.isEmpty || endDate == startDate) return startDate;
    return '$startDate to $endDate';
  }
}

class AcademicCalendarApi {
  static const String _base = '/academic-calendars';

  static Future<List<AcademicCalendarModel>> fetchPublishedCalendars({
    String? search,
    String? academicSession,
  }) async {
    final params = <String, String>{
      'status': 'PUBLISHED',
      if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
      if (academicSession != null && academicSession.trim().isNotEmpty)
        'academic_session': academicSession.trim(),
    };
    final query = Uri(queryParameters: params).query;
    final response = await ApiService.rawGet(
      '$_base${query.isEmpty ? '' : '?$query'}',
    );
    _calendarEnsureSuccess(response.statusCode, response.body,
        'Failed to load academic calendars.');

    final mapped = _calendarRows(jsonDecode(response.body))
        .map(AcademicCalendarModel.fromJson)
        .toList();
    final published = mapped.where((item) => item.isPublished).toList();
    return published.isNotEmpty || mapped.isEmpty ? published : mapped;
  }

  static Future<List<AcademicCalendarEventModel>> fetchEvents(
    int calendarId,
  ) async {
    final response = await ApiService.rawGet('$_base/$calendarId/events');
    _calendarEnsureSuccess(
      response.statusCode,
      response.body,
      'Failed to load calendar events.',
    );
    return _calendarRows(jsonDecode(response.body))
        .map(AcademicCalendarEventModel.fromJson)
        .toList();
  }

  static Future<List<AcademicCalendarNoteModel>> fetchNotes(
    int calendarId,
  ) async {
    final response = await ApiService.rawGet('$_base/$calendarId/notes');
    _calendarEnsureSuccess(
      response.statusCode,
      response.body,
      'Failed to load calendar notes.',
    );
    return _calendarRows(jsonDecode(response.body))
        .map(AcademicCalendarNoteModel.fromJson)
        .toList();
  }

  static Future<List<int>> downloadPdfBytes(int calendarId) async {
    final response = await ApiService.rawGet('$_base/$calendarId/pdf');
    _calendarEnsureSuccess(
      response.statusCode,
      response.body,
      'Failed to download calendar PDF.',
    );
    return response.bodyBytes;
  }
}

void _calendarEnsureSuccess(int statusCode, String body, String fallback) {
  if (statusCode == 401) throw Exception('Unauthorized. Please login again.');
  if (statusCode >= 200 && statusCode < 300) return;
  String? serverMessage;
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map) {
      final message = decoded['message'] ?? decoded['error'];
      if (message != null && message.toString().trim().isNotEmpty) {
        serverMessage = message.toString();
      }
    }
  } catch (_) {}
  throw Exception(serverMessage ?? fallback);
}

List<Map<String, dynamic>> _calendarRows(dynamic decoded) {
  if (decoded is List) {
    return decoded
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }
  if (decoded is Map) {
    for (final key in const [
      'data',
      'rows',
      'records',
      'items',
      'calendars',
      'academicCalendars',
      'events',
      'notes',
    ]) {
      final value = decoded[key];
      if (value is List) {
        return value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      }
      if (value is Map) {
        final nested = _calendarRows(value);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return <Map<String, dynamic>>[];
}

String _calendarStatus(Map<String, dynamic> json) {
  final direct = _calendarString(json['status']);
  if (direct.isNotEmpty) return direct;
  final raw = json['is_published'] ??
      json['isPublished'] ??
      json['published'] ??
      json['is_active'] ??
      json['isActive'];
  if (raw is bool) return raw ? 'PUBLISHED' : 'DRAFT';
  final value = '${raw ?? ''}'.trim().toLowerCase();
  return const {'1', 'true', 'yes', 'published'}.contains(value)
      ? 'PUBLISHED'
      : '';
}

Map<String, dynamic>? _calendarAsMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

String _calendarString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

int? _calendarInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}');
}

String _calendarDate(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.length >= 10) return text.substring(0, 10);
  return text;
}

class _CalendarEventsSheet extends StatefulWidget {
  final AcademicCalendarModel calendar;

  const _CalendarEventsSheet({required this.calendar});

  @override
  State<_CalendarEventsSheet> createState() => _CalendarEventsSheetState();
}

class _CalendarEventsSheetState extends State<_CalendarEventsSheet> {
  bool _loading = true;
  String? _error;
  List<AcademicCalendarEventModel> _events = [];
  List<AcademicCalendarNoteModel> _notes = [];
  int _activeTab = 0;

  static const Color _primary = Color(0xFF2563EB);
  static const Color _purple = Color(0xFF7C3AED);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _text = Color(0xFF0F172A);
  static const Color _muted = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.calendar.id;
    if (id == null) {
      setState(() {
        _loading = false;
        _error = 'Calendar ID is missing.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await AcademicCalendarApi.fetchEvents(id);
      List<AcademicCalendarNoteModel> notes = [];
      try {
        notes = await AcademicCalendarApi.fetchNotes(id);
      } catch (_) {
        // Older backends may not expose notes yet. Events should remain usable.
      }

      events.sort((a, b) => _eventSortKey(a).compareTo(_eventSortKey(b)));
      notes.sort((a, b) => a.sortDate.compareTo(b.sortDate));
      if (!mounted) return;
      setState(() {
        _events = events;
        _notes = notes;
      });
    } catch (e) {
      if (!mounted) return;
      var text = e.toString();
      if (text.startsWith('Exception: ')) text = text.substring(11);
      setState(() => _error = text);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _typeColor(String type) {
    switch (type.trim().toUpperCase()) {
      case 'HOLIDAY':
      case 'VACATION':
        return const Color(0xFF16A34A);
      case 'EXAM':
      case 'RESULT':
        return const Color(0xFFDC2626);
      case 'PTM':
      case 'TRAINING':
        return const Color(0xFFD97706);
      case 'ACTIVITY':
      case 'EVENT':
        return const Color(0xFF7C3AED);
      default:
        return _primary;
    }
  }

  String _prettyDate(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return '-';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(clean));
    } catch (_) {
      return clean;
    }
  }

  String _eventSortKey(AcademicCalendarEventModel event) {
    if (event.date.isNotEmpty) return event.date;
    if (event.startDate.isNotEmpty) return event.startDate;
    return event.endDate;
  }

  DateTime? _eventDate(AcademicCalendarEventModel event) {
    final raw = _eventSortKey(event);
    return DateTime.tryParse(raw);
  }

  String _eventRange(AcademicCalendarEventModel event) {
    if (event.date.isNotEmpty) return _prettyDate(event.date);
    if (event.startDate.isEmpty && event.endDate.isEmpty)
      return 'Date to be announced';
    if (event.startDate.isEmpty) return _prettyDate(event.endDate);
    if (event.endDate.isEmpty || event.endDate == event.startDate) {
      return _prettyDate(event.startDate);
    }
    return '${_prettyDate(event.startDate)} – ${_prettyDate(event.endDate)}';
  }

  String _monthLabelForEvent(AcademicCalendarEventModel event) {
    final date = _eventDate(event);
    return date == null ? 'Other Dates' : DateFormat('MMMM yyyy').format(date);
  }

  String _noteMonth(AcademicCalendarNoteModel note) {
    final date = DateTime.tryParse(note.sortDate);
    return date == null
        ? 'Calendar Note'
        : DateFormat('MMMM yyyy').format(date);
  }

  Color _noteColor(String value) {
    final clean = value.trim().replaceFirst('#', '');
    final parsed = int.tryParse(clean, radix: 16);
    if (parsed == null || (clean.length != 6 && clean.length != 8))
      return _primary;
    return Color(clean.length == 6 ? 0xFF000000 | parsed : parsed);
  }

  Widget _tabButton({
    required int index,
    required IconData icon,
    required String label,
    required int count,
  }) {
    final selected = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? _primary : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: selected ? Colors.white : _muted),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  '$label ($count)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : _text,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, controller) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 46,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.calendar.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _text,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${widget.calendar.academicSession} • Published calendar',
                          style: const TextStyle(color: _muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (!_loading && _error == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      _tabButton(
                        index: 0,
                        icon: Icons.event_available_rounded,
                        label: 'Events',
                        count: _events.length,
                      ),
                      _tabButton(
                        index: 1,
                        icon: Icons.sticky_note_2_rounded,
                        label: 'Notes',
                        count: _notes.length,
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 1, color: _border),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline_rounded,
                                    color: _muted, size: 40),
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: _muted),
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: _load,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _activeTab == 0
                          ? _eventsList(controller)
                          : _notesList(controller),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventsList(ScrollController controller) {
    if (_events.isEmpty) {
      return _emptyState(
        controller: controller,
        icon: Icons.event_busy_rounded,
        title: 'No scheduled events',
        message: 'The school has not added events to this calendar yet.',
      );
    }

    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: _events.length,
      itemBuilder: (context, index) {
        final event = _events[index];
        final color = _typeColor(event.type);
        final currentMonth = _monthLabelForEvent(event);
        final previousMonth =
            index == 0 ? '' : _monthLabelForEvent(_events[index - 1]);
        final date = _eventDate(event);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (index == 0 || currentMonth != previousMonth) ...[
              if (index > 0) const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month_rounded,
                        color: _primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      currentMonth,
                      style: const TextStyle(
                        color: _text,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.07),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.11),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          date == null ? '--' : DateFormat('dd').format(date),
                          style: TextStyle(
                            color: color,
                            fontSize: 20,
                            height: 1,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          date == null
                              ? 'DATE'
                              : DateFormat('MMM').format(date).toUpperCase(),
                          style: TextStyle(
                            color: color,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                event.title,
                                style: const TextStyle(
                                  color: _text,
                                  fontSize: 14.5,
                                  height: 1.25,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.11),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                event.type.replaceAll('_', ' '),
                                style: TextStyle(
                                  color: color,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _detailLine(
                          Icons.schedule_rounded,
                          _eventRange(event),
                        ),
                        if (event.venue.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          _detailLine(Icons.location_on_outlined, event.venue),
                        ],
                        if (event.description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            event.description,
                            style: const TextStyle(
                              color: _muted,
                              height: 1.4,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _notesList(ScrollController controller) {
    if (_notes.isEmpty) {
      return _emptyState(
        controller: controller,
        icon: Icons.sticky_note_2_outlined,
        title: 'No monthly notes',
        message: 'There are no additional notes for this academic calendar.',
      );
    }

    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: _notes.length,
      itemBuilder: (context, index) {
        final note = _notes[index];
        final color = _noteColor(note.color);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.07),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.11),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  Icons.push_pin_outlined,
                                  color: color,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _noteMonth(note),
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      note.title,
                                      style: const TextStyle(
                                        color: _text,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (note.dateRange.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _detailLine(
                              Icons.date_range_rounded,
                              note.dateRange.contains(' to ')
                                  ? note.dateRange
                                      .split(' to ')
                                      .map(_prettyDate)
                                      .join(' – ')
                                  : _prettyDate(note.dateRange),
                            ),
                          ],
                          if (note.text.isNotEmpty) ...[
                            const SizedBox(height: 9),
                            Text(
                              note.text,
                              style: const TextStyle(
                                color: _muted,
                                height: 1.45,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _detailLine(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 1),
        Icon(icon, size: 15, color: _muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: _muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyState({
    required ScrollController controller,
    required IconData icon,
    required String title,
    required String message,
  }) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 42),
        Center(
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _primary.withOpacity(0.12),
                  _purple.withOpacity(0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(icon, color: _primary, size: 34),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _text,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, height: 1.4),
        ),
      ],
    );
  }
}
