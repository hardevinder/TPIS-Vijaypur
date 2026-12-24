import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/catalog/catalog_masters.dart' as m;
import '../resources/resource_api.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

const _save = Icons.save_rounded;

// -------------------------------------------------------- co-scholastic entry

class CoScholasticEntryPage extends StatefulWidget {
  const CoScholasticEntryPage({super.key});
  @override
  State<CoScholasticEntryPage> createState() => _CoScholasticState();
}

class _CoScholasticState extends FlowState<CoScholasticEntryPage> {
  List<RChoice> sessions = [], rooms = [], terms = [], grades = [];
  String session = '', room = '', term = '';
  List<Json> students = [], areas = [];
  Map<String, String> values = {};
  bool locked = false, loaded = false;

  (String, String) get _ids {
    final p = room.split('|');
    return (p.first, p.length > 1 ? p[1] : '');
  }

  @override
  Future<void> init() async {
    final all = await fetchRows('/sessions');
    session = activeSession(all);
    sessions = choicesFrom(all, 'name');
    final r = await Future.wait([
      ResourceApi.options(m.terms),
      ResourceApi.options(const RSource(
          path: '/co-scholastic-grades',
          label: 'grade|name',
          keys: ['grades', 'data'])),
    ]);
    terms = r[0];
    grades = r[1];
    rooms = [
      for (final a
          in await fetchRows('/coscholastic-evaluations/assigned-classes'))
        RChoice('${a['class_id']}|${a['section_id']}',
            '${a['class_name'] ?? a['class_id']} - ${a['section_name'] ?? a['section_id']}')
    ];
  }

  Json get _scope => {
        'session_id': session,
        'class_id': _ids.$1,
        'section_id': _ids.$2,
        'term_id': term
      };

  Future<void> _load() async {
    final d = await fetchMap('/coscholastic-evaluations', _scope);
    students = J.list(d['students']);
    areas = J.list(d['areas']);
    final existing = J.list(d['existingEvaluations']);
    values = {
      for (final e in existing)
        '${e['student_id']}_${e['co_scholastic_area_id']}':
            J.str(e, 'grade_id') ?? ''
    };
    locked = existing.any((e) => J.truthy(e['locked']));
    loaded = true;
    dirty = false;
  }

  Future<void> _submit() async {
    final rows = [
      for (final s in students)
        for (final a in areas)
          if ((values['${s['id']}_${a['id']}'] ?? '').isNotEmpty)
            {
              'student_id': s['id'],
              'co_scholastic_area_id': a['id'],
              'grade_id': idOf(values['${s['id']}_${a['id']}']),
              for (final e in _scope.entries) e.key: idOf('${e.value}')
            }
    ];
    if (rows.isEmpty) throw const ApiException('Choose at least one grade.');
    await Api.post('/coscholastic-evaluations/save', {'evaluations': rows});
    dirty = false;
  }

  @override
  Widget build(BuildContext context) => flow(
      'Co-Scholastic Entry',
      [
        pick('Session', session, sessions, (v) => session = v, required: true),
        pick('Class & section', room, rooms, (v) => room = v, required: true),
        pick('Term', term, terms, (v) => term = v, required: true),
        go(
            'Load students',
            [session, room, term].any((e) => e.isEmpty)
                ? null
                : () => run(_load)),
        if (locked)
          const Padding(
              padding: EdgeInsets.only(top: Space.m),
              child: StatusPill('Locked for this term', tone: Tone.warning)),
        if (loaded && (students.isEmpty || areas.isEmpty))
          EmptyState(
              title: students.isEmpty
                  ? 'No students found'
                  : 'No co-scholastic areas mapped for this class'),
        for (final s in students) ...[
          SectionTitle(J.str(s, 'name|student_name') ?? 'Student'),
          for (final a in areas)
            IgnorePointer(
              ignoring: locked,
              child: pick(J.str(a, 'name|area_name') ?? 'Area',
                  values['${s['id']}_${a['id']}'] ?? '', grades, (v) {
                dirty = true;
                values['${s['id']}_${a['id']}'] = v;
              }),
            ),
        ],
      ],
      bottom: students.isEmpty || locked
          ? null
          : Row(children: [
              Expanded(
                  child: go(
                      'Save grades', () => run(_submit, done: 'Grades saved'),
                      icon: _save)),
              const SizedBox(width: Space.s),
              OutlinedButton.icon(
                  onPressed: busy || dirty
                      ? null
                      : () async {
                          if (await confirm(context,
                              title: 'Lock evaluations?',
                              message:
                                  'Grades for this class and term can no longer be changed.',
                              action: 'Lock',
                              destructive: true)) {
                            await run(() async {
                              await Api.post('/coscholastic-evaluations/lock', {
                                for (final e in _scope.entries)
                                  e.key: idOf('${e.value}')
                              });
                              locked = true;
                            }, done: 'Evaluations locked');
                          }
                        },
                  icon: const Icon(Icons.lock_rounded),
                  label: const Text('Lock')),
            ]));
}

// ------------------------------------------------------------ student remarks

class StudentRemarksPage extends StatefulWidget {
  const StudentRemarksPage({super.key});
  @override
  State<StudentRemarksPage> createState() => _RemarksState();
}

class _RemarksState extends FlowState<StudentRemarksPage> {
  List<RChoice> sessions = [], classes = [], sections = [], terms = [];
  List<RChoice> declarations = [];
  String session = '', cls = '', section = '', term = '';
  List<Json>? students;
  Map<String, Json> values = {};
  int version = 0;

  @override
  Future<void> init() async {
    terms = await ResourceApi.options(m.terms);
    final meta = await fetchMap('/student-remarks', {'meta': '1'});
    sessions = choicesFrom(J.list(meta['sessions']), 'name|session_name');
    session = activeSession(J.list(meta['sessions']));
    classes =
        choicesFrom(J.list(meta['classes']), 'class_name|name', 'id|class_id');
    declarations = [
      for (final o in (meta['resultDeclarationOptions'] as List? ?? const []))
        if (o is Map)
          RChoice('${o['value']}', '${o['label'] ?? o['value']}')
        else
          RChoice('$o', '$o')
    ];
  }

  Future<void> _sections() async {
    final meta =
        await fetchMap('/student-remarks', {'meta': '1', 'class_id': cls});
    sections = choicesFrom(
        J.list(meta['studentSections']), 'section_name|name', 'id|section_id');
  }

  Future<void> _load() async {
    final d = await fetchMap('/student-remarks', {
      'session_id': session,
      'class_id': cls,
      'term_id': term,
      if (section.isNotEmpty) 'section_id': section
    });
    students = J.list(d['students']);
    values = {
      for (final e in J.list(d['existingRemarks']))
        '${e['student_id']}': {
          'remark': J.str(e, 'remark') ?? '',
          'result_declaration': J.str(e, 'result_declaration') ?? '',
          'result_declaration_date': J.str(e, 'result_declaration_date') ?? '',
        }
    };
    version++;
    dirty = false;
  }

  Json _of(Json s) => values['${s['id']}'] ??= {};

  @override
  Widget build(BuildContext context) => flow(
      'Student Remarks Entry',
      [
        pick('Session', session, sessions, (v) => session = v, required: true),
        pick('Class', cls, classes, (v) {
          cls = v;
          section = '';
          if (v.isNotEmpty) run(_sections);
        }, required: true),
        pick('Section', section, sections, (v) => section = v),
        pick('Term', term, terms, (v) => term = v, required: true),
        go(
            'Load students',
            [session, cls, term].any((e) => e.isEmpty)
                ? null
                : () => run(_load)),
        if (students?.isEmpty ?? false)
          const EmptyState(title: 'No students found'),
        for (final s in students ?? const <Json>[]) ...[
          SectionTitle(J.str(s, 'name|student_name') ?? 'Student'),
          entry('$version-${s['id']}', 'Remark', _of(s)['remark'] ?? '',
              (v) => _of(s)['remark'] = v,
              lines: 4),
          const SizedBox(height: Space.m),
          if (declarations.isNotEmpty)
            pick('Result declaration', _of(s)['result_declaration'] ?? '',
                declarations, (v) {
              dirty = true;
              _of(s)['result_declaration'] = v;
            }),
        ],
      ],
      bottom: students?.isNotEmpty ?? false
          ? go(
              'Save remarks',
              () => run(() async {
                    await Api.post('/student-remarks', {
                      'remarks': [
                        for (final s in students!)
                          {
                            'student_id': s['id'],
                            'session_id': idOf(session),
                            'class_id': idOf(cls),
                            'section_id': s['section_id'],
                            'term_id': idOf(term),
                            'remark': '',
                            'result_declaration': '',
                            'result_declaration_date': '',
                            ..._of(s)
                          }
                      ]
                    });
                    dirty = false;
                  }, done: 'Remarks saved'),
              icon: _save)
          : null);
}

// ------------------------------------------------- report card attendance

/// Reads one term's rows from either response shape of `/attendance-entry`.
Map<String, Json> attendanceTerm(Json root, int term) {
  final data = J.map(root['dataMap']);
  final raw = data.isEmpty ? J.map(root['attendanceMap']) : data;
  return {
    for (final e in raw.entries)
      if (!e.key.contains('_') || e.key.split('_').last == '$term')
        e.key.split('_').first: {
          'total': J.str(J.map(e.value),
                  'total_days|totalDays|total|total_days_term') ??
              '',
          'present': J.str(J.map(e.value),
                  'present_days|presentDays|present|present_days_term') ??
              '',
          'max': J.str(J.map(e.value),
                  'max_attendance|maxAttendance|max|max_attendance_term') ??
              '',
        }
  };
}

String? attendanceProblem(Json t, int term) {
  final total = t['total'] ?? '', present = t['present'] ?? '';
  final max = t['max'] ?? '';
  if ('$total$present$max'.isEmpty) return null;
  final n = double.tryParse(total);
  if (n == null) return 'Enter total days for term $term.';
  for (final (v, label) in [
    (present, 'Present days'),
    (max, 'Max attendance')
  ]) {
    if (v.isEmpty) continue;
    final x = double.tryParse(v);
    if (x == null || x > n) {
      return '$label must be between 0 and total days for term $term.';
    }
  }
  return null;
}

class ReportCardAttendancePage extends StatefulWidget {
  const ReportCardAttendancePage({super.key});
  @override
  State<ReportCardAttendancePage> createState() => _RcAttendanceState();
}

class _RcAttendanceState extends FlowState<ReportCardAttendancePage> {
  List<Json> classes = [], sections = [], incharges = [];
  bool admin = false;
  String cls = '', section = '';
  List<Json>? students;
  Map<int, Map<String, Json>> terms = {1: {}, 2: {}};
  final Set<String> changed = {};
  int version = 0;

  List<RChoice> get _sections {
    final allowed = {
      for (final i in incharges)
        if ('${i['classId']}' == cls) '${i['sectionId']}'
    };
    return choicesFrom([
      for (final s in sections)
        if (admin || incharges.isEmpty || allowed.contains('${s['id']}')) s
    ], 'section_name');
  }

  @override
  Future<void> init() async {
    final d = await fetchMap('/attendance-entry/allowed');
    admin = J.truthy(d['isAdmin']);
    classes = J.list(d['classes']);
    sections = J.list(d['sections']);
    incharges = J.list(d['incharges']);
  }

  Future<void> _load() async {
    final r = await Future.wait([
      for (final t in [1, 2])
        fetchMap('/attendance-entry',
            {'class_id': cls, 'section_id': section, 'term_id': t})
    ]);
    students = J.list(r[0]['students']);
    if (students!.isEmpty) students = J.list(r[1]['students']);
    terms = {1: attendanceTerm(r[0], 1), 2: attendanceTerm(r[1], 2)};
    changed.clear();
    dirty = false;
    version++;
  }

  Json _of(int term, String id) => terms[term]![id] ??= {};

  Future<void> _submit() async {
    for (final id in changed) {
      for (final t in [1, 2]) {
        final p = attendanceProblem(_of(t, id), t);
        if (p != null) {
          final s = students!.firstWhere((s) => '${s['id']}' == id);
          throw ApiException('${s['name']}: $p');
        }
      }
    }
    for (final t in [1, 2]) {
      await Api.post('/attendance-entry/save', {
        'class_id': idOf(cls),
        'section_id': idOf(section),
        'term_id': t,
        'rows': [
          for (final id in changed)
            {
              'student_id': idOf(id),
              'total_days': num.tryParse(_of(t, id)['total'] ?? ''),
              'present_days': num.tryParse(_of(t, id)['present'] ?? ''),
              'max_attendance': num.tryParse(_of(t, id)['max'] ?? ''),
            }
        ]
      });
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) => flow(
      'Report Card Attendance',
      [
        pick('Class', cls, choicesFrom(classes, 'class_name'), (v) {
          cls = v;
          section = '';
        }, required: true),
        pick('Section', section, _sections, (v) => section = v, required: true),
        go('Load students',
            cls.isEmpty || section.isEmpty ? null : () => run(_load)),
        if (students?.isEmpty ?? false)
          const EmptyState(title: 'No students in this class and section'),
        for (final s in students ?? const <Json>[]) ...[
          SectionTitle(J.str(s, 'name') ?? 'Student'),
          for (final t in [1, 2])
            Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: Row(children: [
                SizedBox(width: 56, child: Text('Term $t')),
                for (final (key, label) in const [
                  ('total', 'Total'),
                  ('present', 'Present'),
                  ('max', 'Max')
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: Space.s),
                      child: entry('$version-${s['id']}-$t-$key', label,
                          _of(t, '${s['id']}')[key] ?? '', (v) {
                        _of(t, '${s['id']}')[key] = v;
                        if (changed.add('${s['id']}')) setState(() {});
                      }, number: true),
                    ),
                  ),
              ]),
            ),
        ],
      ],
      bottom: changed.isEmpty
          ? null
          : go('Save ${changed.length} changed',
              () => run(_submit, done: 'Attendance saved'),
              icon: _save));
}

// ----------------------------------------------------- report card health

class ReportCardHealthPage extends StatefulWidget {
  const ReportCardHealthPage({super.key});
  @override
  State<ReportCardHealthPage> createState() => _RcHealthState();
}

class _RcHealthState extends FlowState<ReportCardHealthPage> {
  static const _fields = [
    ('working_days', 'Working days', true),
    ('present_days', 'Present days', true),
    ('height', 'Height', false),
    ('weight', 'Weight', false),
    ('dental_checkup', 'Dental check-up', false),
    ('vision', 'Vision', false),
    ('blood_group_snapshot', 'Blood group', false),
  ];
  List<RChoice> sessions = [], sections = [];
  List<Json> tree = [];
  String session = '', cls = '', section = '', exam = '';
  List<Json>? rows;
  Map<String, Json> values = {};
  bool canEdit = true;
  int version = 0;

  @override
  Future<void> init() async {
    final r = await Future.wait([
      fetchRows('/sessions'),
      fetchRows('/exams/class-exam-subjects'),
    ]);
    session = activeSession(r[0]);
    sessions = choicesFrom(r[0], 'name');
    tree = r[1];
    sections = await ResourceApi.options(m.sections);
  }

  Future<void> _load() async {
    final d = await fetchMap('/report-card-health', {
      'session_id': session,
      'class_id': cls,
      'section_id': section,
      'exam_id': exam
    });
    rows = J.rows(d, const ['rows', 'data']);
    canEdit = d['can_edit'] != false;
    values = {
      for (final r in rows!)
        '${r['student_id']}': {
          for (final (k, _, _) in _fields) k: J.str(r, k) ?? '',
          if (J.str(r, 'blood_group_snapshot') == null)
            'blood_group_snapshot': J.str(r, 'profile_blood_group') ?? '',
          'assessment_date':
              (J.str(r, 'assessment_date') ?? todayIso()).split('T').first,
        }
    };
    version++;
    dirty = false;
  }

  @override
  Widget build(BuildContext context) {
    final exams = J.list(
        tree.where((c) => J.str(c, 'class_id') == cls).firstOrNull?['exams']);
    return flow(
        'Report Card Health',
        [
          pick('Session', session, sessions, (v) => session = v,
              required: true),
          pick('Class', cls, choicesFrom(tree, 'class_name', 'class_id'), (v) {
            cls = v;
            exam = '';
          }, required: true),
          pick('Section', section, sections, (v) => section = v,
              required: true),
          pick('Exam', exam, choicesFrom(exams, 'exam_name', 'exam_id'),
              (v) => exam = v,
              required: true),
          go(
              'Load students',
              [session, cls, section, exam].any((e) => e.isEmpty)
                  ? null
                  : () => run(_load)),
          if (!canEdit)
            const StatusPill('Locked for editing', tone: Tone.warning),
          if (rows?.isEmpty ?? false)
            const EmptyState(title: 'No students found'),
          for (final r in rows ?? const <Json>[]) ...[
            SectionTitle(J.str(r, 'name|student_name') ?? 'Student'),
            TileGrid(minWidth: 130, children: [
              for (final (k, label, number) in _fields)
                entry(
                    '$version-${r['student_id']}-$k',
                    label,
                    values['${r['student_id']}']![k] ?? '',
                    (v) => values['${r['student_id']}']![k] = v,
                    number: number,
                    enabled: canEdit),
            ]),
          ],
        ],
        bottom: (rows?.isNotEmpty ?? false) && canEdit
            ? go(
                'Save all',
                () => run(() async {
                      await Api.post('/report-card-health/bulk-save', {
                        'session_id': session,
                        'class_id': cls,
                        'section_id': section,
                        'exam_id': exam,
                        'rows': [
                          for (final e in values.entries)
                            {
                              ...e.value,
                              'student_id': idOf(e.key),
                              'working_days':
                                  num.tryParse(e.value['working_days'] ?? ''),
                              'present_days':
                                  num.tryParse(e.value['present_days'] ?? ''),
                            }
                        ]
                      });
                      await _load();
                    }, done: 'Health details saved'),
                icon: _save)
            : null);
  }
}

// ---------------------------------------------------- promotion decisions

class PromotionDecisionPage extends StatefulWidget {
  const PromotionDecisionPage({super.key});
  @override
  State<PromotionDecisionPage> createState() => _PromotionState();
}

/// Null when a promoted student has no target class.
List<Json>? promotionPayload(
    List<Json> students, Map<String, Json> decisions, Json scope) {
  final out = <Json>[];
  for (final s in students) {
    final d = decisions['${s['id']}'] ?? const {};
    final promoted = d['status'] == 'PROMOTED';
    final to = '${d['to'] ?? ''}';
    if (promoted && to.isEmpty) return null;
    out.add({
      'student_id': s['id'],
      ...scope,
      'promotion_status': d['status'],
      'promoted_to_class_id': promoted ? to : null,
      'promotion_date': d['date'],
      'remarks': d['remarks'] ?? '',
    });
  }
  return out;
}

class _PromotionState extends FlowState<PromotionDecisionPage> {
  static final _statuses = [
    RChoice('PROMOTED', 'Promoted'),
    RChoice('NOT_PROMOTED', 'Not promoted')
  ];
  List<Json> rooms = [];
  List<RChoice> sessions = [], classes = [], terms = [];
  String session = '', cls = '', section = '', term = '';
  String bulkStatus = 'PROMOTED', bulkClass = '';
  List<Json>? students;
  Map<String, Json> decisions = {};

  @override
  Future<void> init() async {
    terms = await ResourceApi.options(
        const RSource(path: '/terms', label: 'name', keys: ['terms', 'data']));
    final meta = await fetchMap('/student-promotion-decisions', {'meta': '1'});
    rooms = J.list(meta['classSections']);
    var s = J.list(meta['sessions']);
    if (s.isEmpty) s = await fetchRows('/sessions');
    session = activeSession(s);
    sessions = choicesFrom(s, 'name');
    classes = choicesFrom(J.list(meta['classes']), 'class_name|name');
  }

  List<RChoice> _unique(String id, String label, [bool ofClass = false]) => {
        for (final r in rooms)
          if (!ofClass || '${r['class_id']}' == cls)
            '${r[id]}': RChoice('${r[id]}', '${r[label]}')
      }.values.toList();

  Json get _scope => {
        'session_id': session,
        'class_id': cls,
        'section_id': section,
        'term_id': term
      };

  Future<void> _load() async {
    final d = await fetchMap('/student-promotion-decisions', _scope);
    students = J.list(d['students']);
    final all = choicesFrom(J.list(d['classes']), 'class_name|name');
    if (all.isNotEmpty) classes = all;
    final existing = {
      for (final e in J.list(d['existingDecisions'])) '${e['student_id']}': e
    };
    decisions = {
      for (final s in students!)
        '${s['id']}': () {
          final e = existing['${s['id']}'] ?? const <String, dynamic>{};
          return {
            'status': J.str(e, 'promotion_status') ?? 'PROMOTED',
            'to': J.str(e, 'promoted_to_class_id') ?? '',
            'date': (J.str(e, 'promotion_date') ?? todayIso()).split('T').first,
            'remarks': J.str(e, 'remarks') ?? '',
          };
        }()
    };
    dirty = false;
  }

  Future<void> _submit() async {
    final rows = promotionPayload(students!, decisions, _scope);
    if (rows == null) {
      throw const ApiException(
          'Choose the next class for every promoted student.');
    }
    await Api.post('/student-promotion-decisions', {'decisions': rows});
    await _load();
  }

  @override
  Widget build(BuildContext context) => flow(
      'Promotion Decisions',
      [
        pick('Session', session, sessions, (v) => session = v, required: true),
        pick('Class', cls,
            rooms.isEmpty ? classes : _unique('class_id', 'class_name'), (v) {
          cls = v;
          section = '';
        }, required: true),
        pick('Section', section, _unique('section_id', 'section_name', true),
            (v) => section = v,
            required: true),
        pick('Term', term, terms, (v) => term = v, required: true),
        go(
            'Load students',
            [session, cls, section, term].any((e) => e.isEmpty)
                ? null
                : () => run(_load)),
        if (students?.isEmpty ?? false)
          const EmptyState(title: 'No students found'),
        if (students?.isNotEmpty ?? false) ...[
          const SectionTitle('Set for everyone'),
          pick('Status', bulkStatus, _statuses, (v) => bulkStatus = v,
              required: true),
          if (bulkStatus == 'PROMOTED')
            pick('Promote to', bulkClass, classes, (v) => bulkClass = v),
          OutlinedButton(
              onPressed: bulkStatus == 'PROMOTED' && bulkClass.isEmpty
                  ? null
                  : () => setState(() {
                        dirty = true;
                        for (final d in decisions.values) {
                          d['status'] = bulkStatus;
                          d['to'] = bulkStatus == 'PROMOTED' ? bulkClass : '';
                        }
                      }),
              child: Text('Apply to all ${students!.length} students')),
          for (final s in students!) ...[
            SectionTitle(
                '${J.str(s, 'name') ?? 'Student'} · ${J.str(s, 'admission_number') ?? ''}'),
            pick('Status', decisions['${s['id']}']!['status'], _statuses, (v) {
              dirty = true;
              decisions['${s['id']}']!['status'] = v;
            }, required: true),
            if (decisions['${s['id']}']!['status'] == 'PROMOTED')
              pick('Promote to', decisions['${s['id']}']!['to'], classes, (v) {
                dirty = true;
                decisions['${s['id']}']!['to'] = v;
              }, required: true),
          ],
        ],
      ],
      bottom: students?.isNotEmpty ?? false
          ? go('Save decisions', () => run(_submit, done: 'Decisions saved'),
              icon: _save)
          : null);
}

// ------------------------------------------------------ assignment marking

class AssignmentMarkingPage extends StatefulWidget {
  const AssignmentMarkingPage({super.key});
  @override
  State<AssignmentMarkingPage> createState() => _MarkingState();
}

class _MarkingState extends FlowState<AssignmentMarkingPage> {
  static final _statuses = plainChoices(['pending', 'submitted', 'graded']);
  List<RChoice>? assignments;
  String assignment = '';
  List<Json> students = [];
  Map<String, Json> edits = {};
  int version = 0;

  @override
  Future<void> init() async {
    final rows =
        await fetchRows('/student-assignments', const {}, ['assignments']);
    assignments = {
      for (final r in rows)
        if (J.str(r, 'Assignment.id') case final String id)
          id: RChoice(id, J.str(r, 'Assignment.title') ?? 'Assignment')
    }.values.toList();
  }

  Future<void> _load() async {
    students = J
        .list((await fetchMap('/student-assignments/$assignment'))['students']);
    edits = {};
    dirty = false;
    version++;
  }

  Future<void> _submit() async {
    for (final e in edits.entries.toList()) {
      await Api.put('/student-assignments/${e.key}', e.value);
      edits.remove(e.key);
    }
    await _load();
  }

  Future<void> _bulk(Json fields) async {
    await Api.put('/student-assignments/bulk-update', {
      'ids': [for (final s in students) s['id']],
      'fields': fields
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) => flow(
      'Assignment Marking',
      [
        pick('Assignment', assignment, assignments ?? [], (v) {
          assignment = v;
          run(_load);
        }, required: true),
        if (assignments?.isEmpty ?? false)
          const EmptyState(
              title: 'No assignments yet',
              message: 'Assign one to students first.'),
        if (students.isNotEmpty)
          Wrap(spacing: Space.s, children: [
            ActionChip(
                label: const Text('Mark all graded'),
                onPressed: dirty
                    ? null
                    : () => run(() => _bulk({'status': 'graded'}),
                        done: 'All marked graded')),
            ActionChip(
                label: const Text('Remark “Reviewed” for all'),
                onPressed: dirty
                    ? null
                    : () => run(() => _bulk({'remarks': 'Reviewed'}),
                        done: 'Remark added')),
          ]),
        for (final s in students) ...[
          SectionTitle(J.str(s, 'Student.name') ?? 'Student'),
          pick(
              'Status',
              edits['${s['id']}']?['status'] ?? J.str(s, 'status') ?? 'pending',
              _statuses, (v) {
            dirty = true;
            (edits['${s['id']}'] ??= {})['status'] = v;
          }, required: true),
          Row(children: [
            for (final (k, label, flex) in const [
              ('grade', 'Grade', 1),
              ('remarks', 'Remarks', 2)
            ])
              Expanded(
                flex: flex,
                child: Padding(
                  padding: const EdgeInsets.only(right: Space.s),
                  child: entry(
                      '$version-${s['id']}-$k', label, J.str(s, k) ?? '', (v) {
                    final first = edits.isEmpty;
                    (edits['${s['id']}'] ??= {})[k] = v;
                    if (first) setState(() {});
                  }),
                ),
              ),
          ]),
        ],
      ],
      bottom: edits.isEmpty
          ? null
          : go('Save marking', () => run(_submit, done: 'Marking saved'),
              icon: _save));
}
