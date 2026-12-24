import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

// ------------------------------------------------------ employee attendance

class EmployeeAttendanceRules {
  static final options = [
    RChoice('present', 'Present'),
    RChoice('absent', 'Absent'),
    RChoice('first_half_day_leave', '1st half leave'),
    RChoice('second_half_day_leave', '2nd half leave'),
    RChoice('half_day_without_pay', 'Half day (no pay)'),
    RChoice('short_leave', 'Short leave'),
    RChoice('full_day_leave', 'Full day leave'),
    RChoice('leave', 'Leave'),
    RChoice('medical_leave', 'Medical leave'),
    RChoice('holiday', 'Holiday'),
  ];
  static const _noTime = {
    'absent', 'leave', 'full_day_leave', 'medical_leave', 'holiday' //
  };
  static String normalize(String? v) => (v ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('-', '_')
      .replaceAll(RegExp(r'\s+'), '_');
  static bool isNoTime(String status) => _noTime.contains(normalize(status));

  /// Active employees who had joined by [date].
  static List<Json> eligible(
          List<Json> employees, String date, String department) =>
      [
        for (final e in employees)
          if (J.token(e, 'status') != 'disabled' &&
              (J.str(e, 'joining_date') ?? '')
                      .split('T')
                      .first
                      .compareTo(date) <=
                  0 &&
              (department.isEmpty || J.str(e, 'department.name') == department))
            e
      ];

  static Json payload(String date, Map<String, Json> entries) => {
        'date': date,
        'attendances': [
          for (final e in entries.entries)
            if (normalize(e.value['status']).isNotEmpty)
              {
                'employee_id': idOf(e.key),
                'status': normalize(e.value['status']),
                'remarks': e.value['remarks'] ?? '',
                for (final k in ['in_time', 'out_time'])
                  k: isNoTime(e.value['status']) ||
                          '${e.value[k] ?? ''}'.isEmpty
                      ? null
                      : e.value[k]
              }
        ]
      };
}

class EmployeeAttendancePage extends StatefulWidget {
  const EmployeeAttendancePage({super.key});
  @override
  State<EmployeeAttendancePage> createState() => _EmpAttendanceState();
}

class _EmpAttendanceState extends FlowState<EmployeeAttendancePage> {
  String date = todayIso(), department = '', q = '';
  List<Json> employees = [];
  Map<String, Json> entries = {};
  int version = 0;

  @override
  Future<void> init() async {
    employees = await fetchRows('/employees', const {}, ['employees', 'data']);
    await _records();
  }

  Future<void> _records() async {
    final rows = await fetchRows(
        '/employee-attendance', {'date': date}, ['records', 'data']);
    String time(Json r, String k) {
      final t = J.str(r, k) ?? '';
      return t.length > 5 ? t.substring(0, 5) : t;
    }

    entries = {
      for (final r in rows)
        '${r['employee_id']}': {
          'status': EmployeeAttendanceRules.normalize(J.str(r, 'status')),
          'remarks': J.str(r, 'remarks') ?? '',
          'in_time': time(r, 'in_time'),
          'out_time': time(r, 'out_time')
        }
    };
    version++;
    dirty = false;
  }

  List<Json> get _visible => [
        for (final e
            in EmployeeAttendanceRules.eligible(employees, date, department))
          if (q.isEmpty ||
              '${e['name']} ${e['employee_id']}'.toLowerCase().contains(q))
            e
      ];

  Future<void> _submit() async {
    final untimed = entries.values.any((e) =>
        e['status'] == 'present' &&
        ('${e['in_time'] ?? ''}'.isEmpty || '${e['out_time'] ?? ''}'.isEmpty));
    if (untimed &&
        !await confirm(context,
            title: 'Save without some times?',
            message: 'Some present employees have no in or out time.',
            action: 'Save')) {
      return;
    }
    await run(() async {
      await Api.post('/employee-attendance/mark',
          EmployeeAttendanceRules.payload(date, entries));
      await _records();
    }, done: 'Attendance saved');
  }

  Future<void> _range() async {
    final ids = [for (final e in _visible) e['id']];
    final ok = await openForm(context,
        title: 'Mark a Date Range',
        message: 'Applies to the ${ids.length} employees now listed.',
        submit: 'Mark',
        fields: [
          textField('start_date', 'From', required: true, kind: RKind.date),
          textField('end_date', 'To', required: true, kind: RKind.date),
          textField('status', 'Status',
              required: true,
              kind: RKind.select(EmployeeAttendanceRules.options)),
          textField('remarks', 'Remarks'),
          textField('exclude_sundays', 'Skip Sundays', kind: RKind.flag),
          textField('overwrite_existing', 'Replace existing records',
              kind: RKind.flag),
        ],
        initial: {
          'start_date': date,
          'end_date': date,
          'exclude_sundays': 'true'
        },
        onSubmit: (v, _) => Api.post('/employee-attendance/mark-range', {
              ...v,
              'exclude_sundays': v['exclude_sundays'] == 'true',
              'overwrite_existing': v['overwrite_existing'] == 'true',
              'employee_ids': ids
            }));
    if (ok) await run(_records);
  }

  Future<void> _time(Json e, String k) async {
    final now = TimeOfDay.now();
    final p = '${e[k] ?? ''}'.split(':');
    final t = await showTimePicker(
        context: context,
        initialTime: p.length == 2
            ? TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]))
            : now);
    if (t == null) return;
    setState(() {
      dirty = true;
      e[k] =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final departments = {
      for (final e in employees)
        if (J.str(e, 'department.name') case final String d) d
    }.toList()
      ..sort();
    final visible = _visible;
    return flow(
        'Employee Attendance',
        [
          dateField('Date', date, (v) {
            if (v.isEmpty || v.compareTo(todayIso()) > 0) return;
            date = v;
            run(_records);
          }),
          pick('Department', department, sameChoices(departments),
              (v) => department = v),
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Employee name or ID',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          const SizedBox(height: Space.m),
          Wrap(spacing: Space.s, children: [
            for (final s in const ['present', 'absent', 'holiday'])
              ActionChip(
                  label: Text('All ${J.humanize(s).toLowerCase()}'),
                  onPressed: visible.isEmpty
                      ? null
                      : () => setState(() {
                            dirty = true;
                            for (final e in visible) {
                              (entries['${e['id']}'] ??= {})['status'] = s;
                            }
                          })),
          ]),
          SectionTitle(
              '${visible.length} employees · ${entries.values.where((e) => '${e['status']}'.isNotEmpty).length} marked'),
          for (final e in visible)
            () {
              final x = entries['${e['id']}'] ??= {'status': ''};
              final marked = '${x['status']}'.isNotEmpty;
              return TCard(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      cardTitle(
                          context,
                          J.str(e, 'name') ?? 'Employee',
                          joinText([
                            J.str(e, 'employee_id'),
                            J.str(e, 'department.name')
                          ])),
                      const SizedBox(height: Space.m),
                      pick('Status', x['status'],
                          EmployeeAttendanceRules.options, (v) {
                        dirty = true;
                        x['status'] = v;
                      }),
                      if (marked &&
                          !EmployeeAttendanceRules.isNoTime(x['status']))
                        Wrap(spacing: Space.s, children: [
                          for (final (k, label) in const [
                            ('in_time', 'In'),
                            ('out_time', 'Out')
                          ])
                            ActionChip(
                                avatar: const Icon(Icons.schedule_rounded),
                                label: Text(
                                    '$label ${'${x[k] ?? ''}'.isEmpty ? 'not set' : x[k]}'),
                                onPressed: () => _time(x, k)),
                        ]),
                      if (marked)
                        entry('$version-${e['id']}', 'Remarks',
                            x['remarks'] ?? '', (v) => x['remarks'] = v),
                    ]),
              );
            }(),
        ],
        onRefresh: dirty ? null : init,
        actions: [
          IconButton(
              tooltip: 'Mark a date range',
              onPressed: _range,
              icon: const Icon(Icons.date_range_rounded))
        ],
        bottom: entries.values.any((e) => '${e['status']}'.isNotEmpty)
            ? go('Save attendance', _submit, icon: Icons.save_rounded)
            : null);
  }
}

class EmployeeMonthlyRegisterPage extends StatefulWidget {
  const EmployeeMonthlyRegisterPage({super.key});
  @override
  State<EmployeeMonthlyRegisterPage> createState() => _RegisterState();
}

class _RegisterState extends FlowState<EmployeeMonthlyRegisterPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String department = '', q = '';
  List<RChoice> departments = [];
  Json report = {};

  @override
  Future<void> init() async {
    departments = choicesFrom(
        await fetchRows('/departments', const {}, ['departments', 'data']),
        'name');
    await _load();
  }

  Future<void> _load() async =>
      report = await fetchMap('/employee-attendance/monthly-register', {
        'month': month.month,
        'year': month.year,
        if (department.isNotEmpty) 'department_id': department
      });

  void _move(int by) {
    month = DateTime(month.year, month.month + by);
    run(_load);
  }

  @override
  Widget build(BuildContext context) {
    final days = J.list(report['days']);
    final legend = J.map(report['legend']);
    return flow(
        'Monthly Attendance Register',
        [
          Row(children: [
            IconButton(
                tooltip: 'Previous month',
                onPressed: busy ? null : () => _move(-1),
                icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
                child: Text(
                    MaterialLocalizations.of(context).formatMonthYear(month),
                    textAlign: TextAlign.center,
                    style: context.text.titleMedium)),
            IconButton(
                tooltip: 'Next month',
                onPressed: busy ? null : () => _move(1),
                icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          pick('Department', department, departments, (v) {
            department = v;
            run(_load);
          }),
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Employee, ID or designation',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          Line('Working days', '${J.integer(report, 'working_days')}'),
          for (final e in J.list(report['employees']))
            if (q.isEmpty ||
                '${e['name']} ${e['employee_id']} ${e['designation']}'
                    .toLowerCase()
                    .contains(q))
              Card(
                child: ExpansionTile(
                  title: Text(J.str(e, 'name') ?? 'Employee'),
                  subtitle: Text(joinText([
                    J.str(e, 'employee_id'),
                    'P ${J.integer(e, 'totals.present')}',
                    'A ${J.integer(e, 'totals.absent')}',
                    'L ${J.integer(e, 'totals.leave') + J.integer(e, 'totals.medical_leave')}',
                    'Half ${J.integer(e, 'totals.half_day')}',
                    'Unmarked ${J.integer(e, 'totals.unmarked')}'
                  ])),
                  trailing: Text('${J.integer(e, 'attendance_percentage')}%'),
                  childrenPadding: const EdgeInsets.all(Space.m),
                  children: [
                    Wrap(spacing: 4, runSpacing: 4, children: [
                      for (final d in days)
                        () {
                          final code =
                              '${J.map(e['attendance'])['${d['date']}'] ?? ''}';
                          return Semantics(
                            label:
                                '${d['date']}: ${legend[code] ?? (code.isEmpty ? 'not marked' : code)}',
                            child: ExcludeSemantics(
                              child: Container(
                                width: 40,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                    border: Border.all(
                                        color: context.scheme.outlineVariant),
                                    borderRadius: BorderRadius.circular(6)),
                                child: Column(children: [
                                  Text('${d['day']}',
                                      style: context.text.bodySmall),
                                  Text(code.isEmpty ? '–' : code,
                                      style: context.text.labelLarge),
                                ]),
                              ),
                            ),
                          );
                        }(),
                    ]),
                  ],
                ),
              ),
          if (legend.isNotEmpty) const SectionTitle('Legend'),
          for (final e in legend.entries) Line(e.key, '${e.value}'),
        ],
        onRefresh: _load);
  }
}

// ----------------------------------------------------------------- ID cards

class EmployeeIdCardsPage extends StatefulWidget {
  const EmployeeIdCardsPage({super.key});
  @override
  State<EmployeeIdCardsPage> createState() => _EmpCardState();
}

class _EmpCardState extends FlowState<EmployeeIdCardsPage> {
  static final _fields = [
    RChoice('photo', 'Photo'),
    RChoice('school_logo', 'School logo'),
    RChoice('name', 'Name'),
    RChoice('designation', 'Designation'),
    RChoice('employee_id', 'Employee ID'),
    RChoice('department', 'Department'),
    RChoice('blood_group', 'Blood group'),
    RChoice('phone', 'Phone'),
    RChoice('email', 'Email'),
    RChoice('joining_date', 'Joining date'),
  ];
  List<RChoice> employees = [];
  String employee = '', name = '', designation = '';
  String fields = 'photo,school_logo,name,designation,employee_id,department';

  @override
  Future<void> init() async => employees = [
        for (final e in await fetchRows(
            '/employees', const {}, ['employees', 'data', 'rows']))
          RChoice('${e['id']}',
              joinText([J.str(e, 'name'), J.str(e, 'employee_id')]))
      ]..sort((a, b) => a.label.compareTo(b.label));

  Future<void> _pdf() => run(() async {
        final r = J.map(await Api.post('/api/employee-id-cards/generate-pdf', {
          'employeeId': idOf(employee),
          'selectedFields': fields.split(','),
          'includeSignature': false,
          'authorityName': name,
          'authorityDesignation': designation,
          'primaryColor': '#6f1d2b',
          'accentColor': '#c9a227',
        }));
        final file = J.str(r, 'fileName');
        if (file == null) {
          throw const ApiException('The server did not return a card.');
        }
        final bytes = await Api.bytes('/exports/${Uri.encodeComponent(file)}');
        if (mounted) {
          await showDocument(Navigator.of(context), bytes,
              title: 'Employee ID card');
        }
      });

  @override
  Widget build(BuildContext context) => flow('Employee ID Cards', [
        pick('Employee', employee, employees, (v) => employee = v,
            required: true),
        pick('Fields on the card', fields, _fields, (v) => fields = v,
            multi: true, required: true),
        entry('an', 'Authority name', '', (v) => name = v),
        const SizedBox(height: Space.l),
        entry('ad', 'Authority designation', '', (v) => designation = v),
        const SizedBox(height: Space.l),
        go('Create PDF', employee.isEmpty || fields.isEmpty ? null : _pdf,
            icon: Icons.badge_rounded),
      ]);
}

class StudentIdCardsPage extends StatefulWidget {
  const StudentIdCardsPage({super.key});
  @override
  State<StudentIdCardsPage> createState() => _StudentCardState();
}

class _StudentCardState extends FlowState<StudentIdCardsPage> {
  List<Json> templates = [], students = [];
  List<RChoice> definitions = [], sessions = [], classes = [];
  String template = '', fields = '', session = '', cls = '', q = '';
  Set<String> selected = {};

  void _template(String key) {
    template = key;
    final t = templates.where((t) => J.str(t, 'key') == key).firstOrNull;
    fields = (t?['defaultFields'] as List? ?? const []).join(',');
  }

  @override
  Future<void> init() async {
    final d = await fetchMap('/api/id-cards/student/templates');
    templates = J.list(d['templates']);
    definitions = choicesFrom(J.list(d['fieldDefinitions']), 'label', 'key');
    _template(J.str(templates.firstOrNull ?? {}, 'key') ?? '');
    final s = await fetchRows('/sessions');
    session = activeSession(s);
    sessions = choicesFrom(s, 'name');
    classes = choicesFrom(await fetchRows('/classes'), 'class_name');
  }

  Future<void> _load() async {
    students = await fetchRows('/students/by-session',
        {'session_id': session, 'class_id': cls}, ['students', 'data', 'rows']);
    selected = {};
    if (students.isEmpty) throw const ApiException('No students found.');
  }

  Future<void> _pdf() => run(() async {
        final ids = selected.map(idOf).toList();
        final base = {
          'templateKey': template,
          'selectedFields': fields.split(',')
        };
        final r = J.map(ids.length == 1
            ? await Api.post('/api/id-cards/student/generate-pdf',
                {...base, 'studentId': ids.first})
            : await Api.post('/api/id-cards/student/generate-bulk-pdf',
                {...base, 'studentIds': ids}));
        final url = J.str(r, 'fileUrl');
        if (url == null) {
          throw ApiException(
              J.str(r, 'message') ?? 'The server did not return a file.');
        }
        final u = Uri.parse(url);
        final path = u.path.startsWith('/') ? u.path : '/${u.path}';
        final bytes = await Api.bytes(path);
        if (mounted) {
          await showDocument(Navigator.of(context), bytes,
              title: 'Student ID cards');
        }
      });

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final s in students)
        if (q.isEmpty ||
            '${s['name']} ${s['admission_number']}'.toLowerCase().contains(q))
          s
    ];
    return flow(
        'Student ID Cards',
        [
          pick('Design', template, choicesFrom(templates, 'label', 'key'),
              _template,
              required: true),
          pick('Fields', fields, definitions, (v) => fields = v,
              multi: true, required: true),
          pick('Session', session, sessions, (v) => session = v,
              required: true),
          pick('Class', cls, classes, (v) => cls = v, required: true),
          go('Load students',
              session.isEmpty || cls.isEmpty ? null : () => run(_load)),
          if (students.isNotEmpty) ...[
            const SizedBox(height: Space.l),
            TextField(
                decoration: const InputDecoration(
                    hintText: 'Name or admission no.',
                    prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
            CheckboxListTile(
                title: Text('Select all ${shown.length}'),
                value: shown.isNotEmpty &&
                    shown.every((s) => selected.contains('${s['id']}')),
                onChanged: (on) => setState(() {
                      for (final s in shown) {
                        on!
                            ? selected.add('${s['id']}')
                            : selected.remove('${s['id']}');
                      }
                    })),
          ],
          for (final s in shown)
            CheckboxListTile(
                value: selected.contains('${s['id']}'),
                title: Text(J.str(s, 'name') ?? 'Student'),
                subtitle: Text(J.str(s, 'admission_number') ?? ''),
                onChanged: (on) => setState(() => on!
                    ? selected.add('${s['id']}')
                    : selected.remove('${s['id']}'))),
        ],
        bottom: selected.isEmpty || fields.isEmpty
            ? null
            : go(
                'Create ${selected.length} card${selected.length == 1 ? '' : 's'}',
                _pdf,
                icon: Icons.badge_rounded));
  }
}

// ---------------------------------------------------------- student summary

class StudentSummaryPage extends StatefulWidget {
  const StudentSummaryPage({super.key});
  @override
  State<StudentSummaryPage> createState() => _SummaryState();
}

class _SummaryState extends FlowState<StudentSummaryPage> {
  static const _columns = [
    'admission_number', 'name', 'father_name', 'father_phone', //
    'class_name', 'section_name', 'house_name', 'session_name', 'status'
  ];
  List<RChoice> sessions = [];
  String session = '';
  Json d = {};

  @override
  Future<void> init() async {
    final s = await fetchRows('/sessions', const {}, ['data', 'sessions']);
    session = activeSession(s);
    sessions = choicesFrom(s, 'name');
    await _load();
  }

  Future<void> _load() async => d = await fetchMap('/students/stats/summary', {
        'session_id': session,
        'include_class_house': 1,
        'include_class_gender': 0,
        'include_house_gender': 0,
        'include_class_section': 0
      });

  Future<void> _export(bool excel, [Json extra = const {}]) => run(() async {
        final bytes = await Api.postForBytes(
            excel ? '/students/export-excel' : '/students/export-pdf', {
          'session_id': session,
          'status': 'enabled',
          'columns': _columns,
          'include_siblings_details': false,
          ...extra
        });
        if (mounted) {
          await showDocument(Navigator.of(context), bytes,
              title: 'Student list', fallback: excel ? 'xlsx' : 'pdf');
        }
      });

  @override
  Widget build(BuildContext context) {
    final gender = J.map(d['genderWise']);
    return flow(
        'Student Summary',
        [
          pick('Session', session, sessions, (v) {
            session = v;
            run(_load);
          }, required: true),
          if (d.isNotEmpty) ...[
            TileGrid(children: [
              StatTile(
                  label: 'Students',
                  value: '${J.integer(d, 'totals.students')}',
                  icon: Icons.groups_rounded),
              for (final g in ['Male', 'Female', 'Other', 'Unknown'])
                if (J.integer(gender, g) > 0)
                  StatTile(
                      label: g,
                      value: '${J.integer(gender, g)}',
                      icon: Icons.person_rounded),
            ]),
            const SectionTitle('Houses'),
            for (final h in J.list(d['houseWise']))
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(J.str(h, 'house_name') ?? 'No house'),
                  trailing: Text('${J.integer(h, 'count')}',
                      style: context.text.titleMedium),
                  subtitle: const Text('Tap for the student list'),
                  onTap: h['house_id'] == null
                      ? null
                      : () => _export(false, {'house_id': h['house_id']})),
            const SectionTitle('Classes'),
            for (final c in J.list(d['classWise']))
              Card(
                child: ExpansionTile(
                  title: Text(J.str(c, 'class_name') ?? 'Class'),
                  trailing: Text('${J.integer(c, 'count')}',
                      style: context.text.titleMedium),
                  childrenPadding:
                      const EdgeInsets.symmetric(horizontal: Space.l),
                  children: [
                    for (final h in J.list(d['classHouse']))
                      if ('${h['class_id']}' == '${c['class_id']}' &&
                          J.integer(h, 'count') > 0)
                        Line(J.str(h, 'house_name') ?? 'No house',
                            '${J.integer(h, 'count')}'),
                    TextButton(
                        onPressed: () =>
                            _export(false, {'class_id': c['class_id']}),
                        child: const Text('Class list (PDF)')),
                  ],
                ),
              ),
          ],
        ],
        onRefresh: _load,
        actions: [
          PopupMenuButton<bool>(
              tooltip: 'Export',
              icon: const Icon(Icons.ios_share_rounded),
              onSelected: _export,
              itemBuilder: (_) => const [
                    PopupMenuItem(value: false, child: Text('Export PDF')),
                    PopupMenuItem(value: true, child: Text('Export Excel')),
                  ])
        ]);
  }
}

// ------------------------------------------------------------- portal theme

class PortalThemePage extends StatefulWidget {
  const PortalThemePage({super.key});
  @override
  State<PortalThemePage> createState() => _PortalThemeState();
}

class _PortalThemeState extends FlowState<PortalThemePage> {
  static const _keys = [
    ('primary', 'Primary', '#66131b'),
    ('primaryDark', 'Primary dark', '#470a11'),
    ('accent', 'Accent', '#c49a45'),
    ('sidebarBg', 'Sidebar', '#fcf8f2'),
    ('navbarBg', 'Navbar', '#fffdf9'),
    ('navbarTitle', 'Navbar title', '#66131b'),
    ('navbarSubtitle', 'Navbar subtitle', '#c49a45'),
    ('dashboardBg', 'Dashboard background', '#f6f3ee'),
    ('surface', 'Surface', '#fffdfa'),
    ('text', 'Text', '#261f1d'),
  ];
  static final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');
  dynamic school;
  final theme = <String, String>{};
  int version = 0;

  @override
  Future<void> init() async {
    final d = await fetchMap('/schools/current/profile');
    final row = J.map(d['institution'] ?? d['school'] ?? d);
    school = row['id'];
    final c = J.map(row['theme_config']);
    for (final (k, _, fallback) in _keys) {
      final v = '${c[k] ?? ''}';
      theme[k] = _hex.hasMatch(v) ? v.toLowerCase() : fallback;
    }
    version++;
    dirty = false;
  }

  Future<void> _save(bool reset) async {
    if (theme.values.any((v) => !_hex.hasMatch(v))) {
      return toast(context, 'Use colours like #66131b.', error: true);
    }
    if (!await confirm(context,
        title: reset ? 'Reset to default colours?' : 'Change portal colours?',
        message: 'This changes the web portal for everyone.',
        action: reset ? 'Reset' : 'Save',
        destructive: reset)) {
      return;
    }
    await run(() async {
      await Api.put('/schools/current/theme', {
        'school_id': school,
        if (reset) 'reset': true else 'theme_config': theme
      });
      await init();
    }, done: 'Portal theme updated');
  }

  @override
  Widget build(BuildContext context) => flow(
      'Portal Theme',
      [
        const Text(
            'Colours of the school’s web portal. People see them after reloading the portal.'),
        const SizedBox(height: Space.l),
        if (theme.isNotEmpty)
          for (final (k, label, _) in _keys)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: Row(children: [
                Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: _hex.hasMatch(theme[k]!)
                            ? Color(0xFF000000 |
                                int.parse(theme[k]!.substring(1), radix: 16))
                            : null,
                        border:
                            Border.all(color: context.scheme.outlineVariant),
                        borderRadius: BorderRadius.circular(8))),
                const SizedBox(width: Space.m),
                Expanded(
                    child: entry('$version-$k', label, theme[k]!,
                        (v) => setState(() => theme[k] = v.trim()))),
              ]),
            ),
      ],
      bottom: theme.isEmpty
          ? null
          : Row(children: [
              OutlinedButton(
                  onPressed: busy ? null : () => _save(true),
                  child: const Text('Reset')),
              const SizedBox(width: Space.s),
              Expanded(
                  child: go('Save theme', () => _save(false),
                      icon: Icons.palette_rounded)),
            ]));
}
