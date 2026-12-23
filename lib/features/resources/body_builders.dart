import '../../core/util/json.dart';

class BuilderError implements Exception {
  final String message;
  const BuilderError(this.message);
  @override
  String toString() => message;
}

/// Request bodies computed from a record and the page filters, for actions
/// whose web payload is derived rather than typed in.
Map<String, dynamic> buildBody(String name,
    {required Json row,
    required Map<String, String> filters,
    Map<String, String> inputs = const {},
    List<Json> rows = const []}) {
  switch (name) {
    case 'examScheduleBulk':
      return _examScheduleBulk(inputs);
    case 'reorderSchemes':
      return _reorder('schemes', row, rows, inputs['position']);
    case 'filtersBody':
      return {
        for (final e in filters.entries)
          if (e.value.isNotEmpty) e.key: int.tryParse(e.value) ?? e.value
      };
    case 'displayedIds':
      final ids = _ids(rows);
      if (ids.isEmpty) throw const BuilderError('No schedules are displayed.');
      return {'ids': ids};
    case 'displayedStudentIds':
      final ids = _ids(rows);
      if (ids.isEmpty) {
        throw const BuilderError(
            'No students are displayed. Filter by class or section first.');
      }
      return {'student_ids': ids};
    case 'feeReminderApp':
      return _reminderApp(row, filters);
    case 'feeReminderWhatsAppFather':
      return _reminderWhatsApp(row, filters, 'fatherPhone', 'father');
    case 'feeReminderWhatsAppMother':
      return _reminderWhatsApp(row, filters, 'motherPhone', 'mother');
  }
  throw const BuilderError('This action is not supported.');
}

List<int> _ids(List<Json> rows) => [
      for (final r in rows)
        if (J.integer(r, 'id') > 0) J.integer(r, 'id')
    ];

/// Web drag-and-drop: move the record to a 1-based position and send every
/// listed id with its new order.
Map<String, dynamic> _reorder(
    String key, Json row, List<Json> rows, String? position) {
  final pos = int.tryParse(position ?? '');
  if (pos == null || pos < 1) {
    throw BuilderError('Enter a position from 1 to ${rows.length}.');
  }
  final moving = J.integer(row, 'id');
  final ids = _ids(rows);
  if (!ids.remove(moving)) {
    throw const BuilderError('Refresh the list and try again.');
  }
  ids.insert((pos - 1).clamp(0, ids.length), moving);
  return {
    key: [
      for (final (i, id) in ids.indexed) {'id': id, 'serial_order': i + 1}
    ]
  };
}

/// One schedule row per section and subject of the class.
Map<String, dynamic> _examScheduleBulk(Map<String, String> inputs) {
  List<int> ids(String? s) => (s ?? '')
      .split(',')
      .map((e) => int.tryParse(e.trim()))
      .whereType<int>()
      .toList();
  final classId = int.tryParse(inputs['class_id'] ?? '');
  if (classId == null) throw const BuilderError('Choose a class.');
  final subjects = ids(inputs['subject_ids']);
  if (subjects.isEmpty) {
    throw const BuilderError('Choose at least one subject.');
  }
  final sections = ids(inputs['section_ids']);
  return {
    'items': [
      for (final sec in sections.isEmpty ? <int?>[null] : sections)
        for (final sub in subjects)
          {'class_id': classId, 'section_id': sec, 'subject_id': sub}
    ]
  };
}

// Fee reminders, as computed by the web's total-due report.

DateTime? _day(dynamic s) => s is String && s.length >= 10
    ? DateTime.tryParse(s.substring(0, 10))
    : null;

bool _isDue(Json h, DateTime till) {
  final remaining = J.number(h, 'remaining') ?? 0;
  final fine = J.number(h, 'fine') ?? 0;
  if (remaining <= 0 && fine <= 0) return false;
  if (h['isOpeningBalance'] == true) return true;
  final due = _day(h['dueDate']);
  return due != null && !due.isAfter(till);
}

(String, DateTime) _till(Map<String, String> filters) {
  final f = filters['tillDate'] ?? '';
  final text = f.isEmpty ? J.iso(DateTime.now()) : f;
  return (text, _day(text) ?? DateTime.now());
}

String _previousDue(List<Json> heads, DateTime till) {
  DateTime? best;
  var text = '';
  for (final h in heads) {
    if ((J.number(h, 'remaining') ?? 0) <= 0 || h['isOpeningBalance'] == true) {
      continue;
    }
    final due = _day(h['dueDate']);
    if (due == null || due.isAfter(till)) continue;
    if (best == null || due.isAfter(best)) {
      best = due;
      text = h['dueDate'];
    }
  }
  return text;
}

String _grade(Json row) {
  final c = J.str(row, 'className') ?? '', s = J.str(row, 'sectionName') ?? '';
  return s.isEmpty ? (c.isEmpty ? '-' : c) : '$c / $s';
}

Map<String, dynamic> _reminderApp(Json row, Map<String, String> filters) {
  final (text, till) = _till(filters);
  final id = J.str(row, 'studentId|id') ?? '';
  return {
    'studentId': int.tryParse(id) ?? id,
    'admissionNumber': J.str(row, 'admissionNumber') ?? '',
    'session_id': filters['session_id'] ?? '',
    'amount': '${(J.number(row, 'totalDueTillDate') ?? 0).round()}',
    'tillDate': text,
    'dueDate': _previousDue(J.list(row['heads']), till),
    'grade': _grade(row),
  };
}

Map<String, dynamic> _reminderWhatsApp(
    Json row, Map<String, String> filters, String phoneKey, String label) {
  final phone = (J.str(row, phoneKey) ?? '').replaceAll(RegExp(r'\D'), '');
  if (phone.isEmpty) {
    throw BuilderError('This student has no phone number for the $label.');
  }
  final (text, till) = _till(filters);
  final heads = J.list(row['heads']);
  var fine = 0.0;
  for (final h in heads) {
    final f = J.number(h, 'fine') ?? 0;
    if (f > 0 && _isDue(h, till)) fine += f;
  }
  final receipt = J.str(row, 'admissionNumber') ?? '';
  return {
    'to': phone,
    'name': J.str(row, 'name') ?? '',
    'tillDate': text,
    'receiptNo': receipt.isEmpty ? '-' : receipt,
    'amount': '${(J.number(row, 'totalDueTillDate') ?? 0).round()}',
    'fine': '${fine.round()}',
    'dueDate': _previousDue(heads, till),
    'grade': _grade(row),
    'session_id': filters['session_id'] ?? '',
  };
}
