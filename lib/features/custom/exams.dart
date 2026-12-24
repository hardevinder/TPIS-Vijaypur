import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_form.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

// ------------------------------------------------------------ exam seating

class ExamSeatingPage extends StatefulWidget {
  const ExamSeatingPage({super.key});
  @override
  State<ExamSeatingPage> createState() => _SeatingState();
}

class _SeatingState extends FlowState<ExamSeatingPage> {
  List<Json>? plans;

  @override
  Future<void> init() async => plans =
      await fetchRows('/exam-seating/plans', const {}, ['plans', 'data']);

  Future<void> _create() async {
    late List<List<Json>> r;
    if (!await run(() async => r = await Future.wait([
          fetchRows('/exams', const {}, ['exams', 'data']),
          fetchRows('/sessions', const {}, ['sessions', 'data'])
        ]))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: 'New Seating Plan',
        fields: [
          textField('name', 'Plan name', required: true),
          textField('exam_id', 'Exam',
              required: true, kind: RKind.select(choicesFrom(r[0], 'name'))),
          textField('session_id', 'Session',
              required: true, kind: RKind.select(choicesFrom(r[1], 'name'))),
          textField('exam_date', 'Date', required: true, kind: RKind.date),
          RField(
              key: 'start_time',
              label: 'Starts',
              required: true,
              placeholder: 'HH:MM, 24-hour'),
          RField(
              key: 'end_time',
              label: 'Ends',
              required: true,
              placeholder: 'HH:MM, 24-hour'),
          textField('allocation_mode', 'Seat order',
              required: true, kind: RKind.select(_modes)),
          textField('mix_classes', 'Mix classes in a room', kind: RKind.flag),
        ],
        initial: {
          'session_id': activeSession(r[1]),
          'exam_date': todayIso(),
          'allocation_mode': 'roll_number',
          'mix_classes': 'true'
        },
        onSubmit: (v, _) => Api.post('/exam-seating/plans', {
              ...v,
              'exam_id': idOf(v['exam_id']),
              'session_id': idOf(v['session_id']),
              'mix_classes': v['mix_classes'] == 'true'
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Exam Seating',
      [
        if (plans?.isEmpty ?? false)
          const EmptyState(
              title: 'No seating plans',
              message:
                  'Create a plan, choose rooms, seat students, then assign invigilators.'),
        for (final p in plans ?? const <Json>[])
          TCard(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _SeatingPlan('${p['id']}')));
                await run(init);
              },
              child: cardTitle(
                  context,
                  J.str(p, 'name') ?? 'Plan',
                  joinText([
                    J.str(p, 'exam.name|Exam.name'),
                    J.day(p['exam_date'], fallback: ''),
                    J.str(p, 'start_time')
                  ]),
                  status: J.str(p, 'status'))),
      ],
      onRefresh: init,
      floating: FloatingActionButton.extended(
          onPressed: busy ? null : _create,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New plan')));
}

final _modes = [
  RChoice('roll_number', 'Roll number'),
  RChoice('admission_number', 'Admission number'),
  RChoice('name', 'Name')
];

class _SeatingPlan extends StatefulWidget {
  final String id;
  const _SeatingPlan(this.id);
  @override
  State<_SeatingPlan> createState() => _SeatingPlanState();
}

class _SeatingPlanState extends FlowState<_SeatingPlan> {
  Json plan = {}, summary = {};
  List<Json> seats = [], groups = [], rooms = [], employees = [];
  final selections = <String, Json>{};
  String get _base => '/exam-seating/plans/${widget.id}';
  bool get _published => J.token(plan, 'status') == 'published';

  @override
  Future<void> init() async {
    final d = await fetchMap(_base);
    plan = d['plan'] is Map ? J.map(d['plan']) : d;
    seats = J.list(d['seats'] ?? plan['seats']);
    summary = J.map((await fetchMap('$_base/dashboard'))['summary']);
  }

  Future<void> _rooms() async {
    if (!await run(() async => rooms =
        await fetchRows('/exam-seating/rooms', const {}, ['rooms', 'data']))) {
      return;
    }
    if (!mounted) return;
    final chosen =
        J.list(plan['rooms']).map((r) => '${r['exam_room_id']}').join(',');
    if (await openForm(context,
        title: 'Exam Rooms',
        message: seats.isEmpty
            ? null
            : 'Changing rooms clears the present seat allocation.',
        fields: [
          textField('rooms', 'Rooms',
              required: true,
              kind: RKind.multiSelect([
                for (final r in rooms)
                  RChoice(
                      '${r['id']}',
                      joinText([
                        J.str(r, 'name'),
                        J.str(r, 'room_code'),
                        if (J.str(r, 'capacity|total_capacity')
                            case final String c)
                          '$c seats'
                      ]))
              ]))
        ],
        initial: {'rooms': chosen},
        onSubmit: (v, _) => Api.put('$_base/rooms', {
              'rooms': [
                for (final (i, id) in v['rooms']!.split(',').indexed)
                  {'exam_room_id': idOf(id), 'display_order': i + 1}
              ],
              'clear_assignments': true
            }))) {
      await run(init);
    }
  }

  Future<void> _loadStudents() => run(() async {
        groups =
            await fetchRows('$_base/student-options', const {}, ['groups']);
        selections.clear();
        if (groups.isEmpty) {
          throw const ApiException(
              'No scheduled classes were found for this exam date.');
        }
      });

  Future<void> _allocate() async {
    if (seats.isNotEmpty &&
        !await confirm(context,
            title: 'Replace the present seating?',
            message: 'All ${seats.length} seats are allocated again.',
            action: 'Allocate again',
            destructive: true)) {
      return;
    }
    await run(() async {
      await Api.post('$_base/auto-allocate', {
        'exam_schedule_ids': {
          for (final g in groups)
            if (selections.containsKey('${g['key']}'))
              ...(g['schedule_ids'] as List? ??
                  [g['representative_schedule_id']])
        }.toList(),
        'student_selections': selections.values.toList(),
        'allocation_mode': J.str(plan, 'allocation_mode') ?? 'roll_number',
        'mix_classes': J.truthy(plan['mix_classes']),
        'clear_existing': true
      });
      groups = [];
      await init();
    }, done: 'Seats allocated');
  }

  Future<void> _invigilators() async {
    if (!await run(() async => employees = await fetchRows(
        '/exam-seating/employees', const {}, ['employees', 'data']))) {
      return;
    }
    if (!mounted) return;
    final people = choicesFrom(employees, 'name');
    final list = J.list(plan['rooms']);
    if (await openForm(context,
        title: 'Invigilators',
        fields: [
          for (final r in list)
            textField(
                '${r['id']}', J.str(r, 'room.name|room.room_code') ?? 'Room',
                kind: RKind.multiSelect(people))
        ],
        initial: {
          for (final r in list)
            '${r['id']}': J
                .list(r['invigilators'])
                .map((i) => J.str(i, 'employee_id|employee.id'))
                .whereType<String>()
                .join(',')
        },
        onSubmit: (v, _) => Api.put('$_base/invigilators', {
              'assignments': [
                for (final e in v.entries)
                  for (final p in e.value.split(','))
                    if (p.isNotEmpty)
                      {
                        'plan_room_id': idOf(e.key),
                        'employee_id': idOf(p),
                        'duty_role': 'main'
                      }
              ],
              'replace_existing': true
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      J.str(plan, 'name') ?? 'Seating Plan',
      [
        if (plan.isNotEmpty) ...[
          cardTitle(
              context,
              J.str(plan, 'exam.name|Exam.name') ?? 'Exam',
              joinText([
                J.day(plan['exam_date']),
                J.str(plan, 'start_time'),
                J.str(plan, 'end_time')
              ]),
              status: J.str(plan, 'status')),
          const SizedBox(height: Space.m),
          TileGrid(children: [
            StatTile(
                label: 'Seated',
                value: '${J.str(summary, 'total_students') ?? seats.length}',
                icon: Icons.event_seat_rounded),
            StatTile(
                label: 'Present',
                value: '${J.integer(summary, 'present')}',
                icon: Icons.check_circle_rounded),
            StatTile(
                label: 'Absent',
                value: '${J.integer(summary, 'absent')}',
                icon: Icons.cancel_rounded),
          ]),
          const SizedBox(height: Space.m),
          Wrap(spacing: Space.s, runSpacing: Space.s, children: [
            if (!_published) ...[
              OutlinedButton(
                  onPressed: busy ? null : _rooms,
                  child: const Text('1. Rooms')),
              OutlinedButton(
                  onPressed: busy || J.list(plan['rooms']).isEmpty
                      ? null
                      : _loadStudents,
                  child: const Text('2. Students')),
              OutlinedButton(
                  onPressed: busy || J.list(plan['rooms']).isEmpty
                      ? null
                      : _invigilators,
                  child: const Text('3. Invigilators')),
            ],
            FilledButton(
                onPressed: busy || seats.isEmpty
                    ? null
                    : () async {
                        final verb = _published ? 'unpublish' : 'publish';
                        if (await confirm(context,
                            title: '${J.humanize(verb)} this plan?',
                            message: _published
                                ? 'Students can no longer see their seats.'
                                : 'Students see their seats and invigilators see their duties.',
                            action: J.humanize(verb))) {
                          await run(() async {
                            await Api.post('$_base/$verb');
                            await init();
                          }, done: 'Plan ${verb}ed');
                        }
                      },
                child: Text(_published ? 'Unpublish' : 'Publish')),
          ]),
        ],
        if (groups.isNotEmpty) const SectionTitle('Choose who to seat'),
        for (final g in groups)
          () {
            final key = '${g['key']}';
            final s = selections[key];
            return TCard(
              child: Column(children: [
                CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(J.str(g, 'label') ??
                        joinText([
                          J.str(g, 'class_name'),
                          J.str(g, 'section_name'),
                          J.str(g, 'subject_name')
                        ])),
                    subtitle: Text(
                        '${J.str(g, 'student_count') ?? J.list(g['students']).length} students'),
                    value: s != null,
                    onChanged: (on) => setState(() => on!
                        ? selections[key] = {
                            'enabled': true,
                            'class_id': g['class_id'],
                            'section_id': g['section_id'],
                            'exam_schedule_id': g['representative_schedule_id'],
                            'selection_type': 'all',
                            'range_from': '',
                            'range_to': '',
                            'student_ids': <dynamic>[]
                          }
                        : selections.remove(key))),
                if (s != null) ...[
                  pick(
                      'Which students',
                      s['selection_type'],
                      [
                        RChoice('all', 'All'),
                        RChoice('roll_range', 'Roll number range'),
                        RChoice('admission_range', 'Admission number range'),
                        RChoice('manual', 'Choose students')
                      ],
                      (v) => s['selection_type'] = v,
                      required: true),
                  if ('${s['selection_type']}'.endsWith('range'))
                    Row(children: [
                      Expanded(
                          child: entry('$key-f', 'From', s['range_from'],
                              (v) => s['range_from'] = v)),
                      const SizedBox(width: Space.s),
                      Expanded(
                          child: entry('$key-t', 'To', s['range_to'],
                              (v) => s['range_to'] = v)),
                    ]),
                  if (s['selection_type'] == 'manual')
                    pick(
                        'Students',
                        (s['student_ids'] as List).join(','),
                        choicesFrom(J.list(g['students']), 'name'),
                        (v) => s['student_ids'] = [
                              for (final x in v.split(','))
                                if (x.isNotEmpty) idOf(x)
                            ],
                        multi: true),
                ],
              ]),
            );
          }(),
        if (groups.isNotEmpty)
          go('Allocate seats', selections.isEmpty ? null : _allocate,
              icon: Icons.event_seat_rounded),
        for (final r in J.list(plan['rooms']))
          Card(
            child: ExpansionTile(
              title: Text(J.str(r, 'room.name|room.room_code') ?? 'Room'),
              subtitle: Text(joinText([
                '${seats.where((s) => '${s['plan_room_id']}' == '${r['id']}').length} seated',
                joinText(
                    J
                        .list(r['invigilators'])
                        .map((i) => J.str(i, 'employee.name|name')),
                    ', ')
              ])),
              childrenPadding: const EdgeInsets.symmetric(horizontal: Space.l),
              children: [
                for (final s in seats)
                  if ('${s['plan_room_id']}' == '${r['id']}')
                    Line(
                        joinText([
                          J.str(s, 'student.name'),
                          J.str(s, 'student.admission_number')
                        ]),
                        'Seat ${J.str(s, 'seat_number') ?? '—'}'),
              ],
            ),
          ),
      ],
      onRefresh: init,
      actions: [
        IconButton(
            tooltip: 'Seating PDF',
            onPressed: () => openRemoteDocument(context, '$_base/pdf',
                title: 'Seating plan ${widget.id}'),
            icon: const Icon(Icons.picture_as_pdf_rounded))
      ]);
}

// ----------------------------------------------------- exam command centre

class ExamCommandCentrePage extends StatefulWidget {
  const ExamCommandCentrePage({super.key});
  @override
  State<ExamCommandCentrePage> createState() => _ExamDayState();
}

class _ExamDayState extends FlowState<ExamCommandCentrePage> {
  String date = todayIso();
  Json d = {};
  List<Json> requests = [], incidents = [];

  @override
  Future<void> init() async {
    final r = await Future.wait([
      fetchMap('/exam-seating/command-centre', {'date': date}),
      fetchMap('/exam-seating/duty-requests'),
      fetchMap('/exam-seating/incidents')
    ]);
    d = r[0];
    requests = [
      for (final x in J.list(r[1]['requests']))
        if (J.token(x, 'status').startsWith('pending')) x
    ];
    incidents = [
      for (final x in J.list(r[2]['incidents']))
        if (J.token(x, 'status') != 'closed') x
    ];
  }

  Future<void> _decide(Json r, String status) async {
    // A replacement needs somebody to take over; the server ranks them.
    final replace =
        status == 'approved' && J.token(r, 'request_type') == 'replacement';
    var options = <Json>[];
    if (replace &&
        !await run(() async => options = await fetchRows(
            '/exam-seating/duties/${r['assignment_id']}/replacement-options',
            const {},
            ['options']))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: status == 'approved' ? 'Approve Request' : 'Reject Request',
        submit: status == 'approved' ? 'Approve' : 'Reject',
        destructive: status != 'approved',
        fields: [
          if (replace) ...[
            textField('employee_id', 'New invigilator',
                required: true,
                kind: RKind.select([
                  for (final o in options)
                    RChoice(
                        '${o['id']}',
                        joinText([
                          J.str(o, 'name'),
                          for (final x in o['reasons'] is List
                              ? o['reasons'] as List
                              : const [])
                            '$x'
                        ]))
                ])),
            textField('override_reason',
                'Reason, if the person is normally not available'),
          ],
          textField('remarks', 'Remarks',
              required: status == 'rejected', long: true)
        ],
        onSubmit: (v, _) => Api.put('/exam-seating/duty-requests/${r['id']}', {
              'status': status,
              'remarks': v['remarks'] ?? '',
              if (replace) ...{
                'employee_id': idOf(v['employee_id']),
                'override_reason': v['override_reason'] ?? ''
              }
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = J.map(d['totals']);
    return flow(
        'Exam Command Centre',
        [
          dateField('Exam date', date, (v) {
            if (v.isEmpty) return;
            date = v;
            run(init);
          }),
          if (d.isNotEmpty && t.isEmpty)
            const EmptyState(
                icon: Icons.event_available_rounded,
                title: 'No exams on this date'),
          if (t.isNotEmpty)
            TileGrid(children: [
              for (final (label, value, icon) in [
                ('Students', '${t['students']}', Icons.groups_rounded),
                ('Present', '${t['present']}', Icons.check_circle_rounded),
                ('Absent', '${t['absent']}', Icons.cancel_rounded),
                (
                  'Invigilators in',
                  '${t['checked_in']}/${t['duties']}',
                  Icons.badge_rounded
                ),
                (
                  'Rooms uncovered',
                  '${t['rooms_without_invigilator']}',
                  Icons.meeting_room_rounded
                ),
                (
                  'Scripts collected',
                  '${t['scripts_collected']}/${t['scripts_expected']}',
                  Icons.description_rounded
                ),
              ])
                StatTile(label: label, value: value, icon: icon)
            ]),
          for (final p in J.list(d['plans'])) ...[
            SectionTitle(joinText(
                [J.str(p, 'name'), J.str(p, 'exam'), J.str(p, 'start_time')])),
            for (final r in J.list(p['rooms']))
              TCard(
                  child: cardTitle(
                      context,
                      joinText([J.str(r, 'name'), J.str(r, 'code')]),
                      joinText([
                        '${J.integer(r, 'present')} present',
                        '${J.integer(r, 'absent')} absent',
                        '${J.integer(r, 'pending')} unmarked',
                        for (final i in J.list(r['invigilators']))
                          '${J.str(i, 'name')} (${i['checked_in'] == true ? 'in' : i['not_arrived'] == true ? 'not arrived' : J.humanize(J.str(i, 'status') ?? '').toLowerCase()})'
                      ]),
                      status: J.list(r['invigilators']).isEmpty
                          ? 'No invigilator'
                          : J
                                  .list(r['invigilators'])
                                  .any((i) => i['not_arrived'] == true)
                              ? 'Not arrived'
                              : null,
                      tone: Tone.warning)),
          ],
          if (requests.isNotEmpty) const SectionTitle('Duty requests'),
          for (final r in requests)
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(r, 'requester.name') ?? 'Request',
                        joinText([
                          J.humanize(J.str(r, 'request_type|type') ?? ''),
                          J.str(r, 'target.name'),
                          J.str(r, 'reason')
                        ]),
                        status: J.str(r, 'status')),
                    if (J.token(r, 'status') == 'pending')
                      Wrap(children: [
                        TextButton(
                            onPressed: () => _decide(r, 'approved'),
                            child: const Text('Approve')),
                        TextButton(
                            onPressed: () => _decide(r, 'rejected'),
                            child: const Text('Reject')),
                      ]),
                  ]),
            ),
          if (incidents.isNotEmpty) const SectionTitle('Open incidents'),
          for (final i in incidents)
            TCard(
                child: cardTitle(
                    context,
                    J.humanize(J.str(i, 'incident_type|type') ?? 'Incident'),
                    joinText([
                      J.str(i, 'student.name'),
                      J.str(i, 'plan.name'),
                      J.str(i, 'planRoom.room.name'),
                      J.str(i, 'description|details')
                    ]),
                    status: J.str(i, 'status'))),
        ],
        onRefresh: init);
  }
}

// ---------------------------------------------------------- answer scripts

class AnswerScriptsPage extends StatefulWidget {
  const AnswerScriptsPage({super.key});
  @override
  State<AnswerScriptsPage> createState() => _ScriptsState();
}

class _ScriptsState extends FlowState<AnswerScriptsPage> {
  static const _tabs = [
    ('room-collections', 'Collections', 'collections'),
    ('bundles', 'Bundles', 'bundles'),
    ('assignments', 'Evaluators', 'assignments'),
    ('recheck-requests', 'Rechecks', 'requests')
  ];
  List<Json> plans = [], rows = [], employees = [];
  String plan = '';
  int tab = 0;
  Json summary = {};
  static const _base = '/answer-scripts';

  @override
  Future<void> init() async {
    plans = await fetchRows('$_base/plans', const {}, ['plans', 'data']);
    if (plan.isNotEmpty) await _load();
  }

  Future<void> _load() async {
    if (plan.isEmpty) {
      rows = [];
      summary = {};
      return;
    }
    final (path, _, key) = _tabs[tab];
    rows = await fetchRows('$_base/$path', {'plan_id': plan}, [key, 'data']);
    summary =
        J.map((await fetchMap('$_base/plans/$plan/dashboard'))['summary']);
  }

  Future<void> _act(String path, String done, [Json body = const {}]) =>
      run(() async {
        await Api.post('$_base/$path', body);
        await _load();
      }, done: done);

  Future<void> _form(String title, List<RField> fields, FormSubmit submit,
      [Map<String, String> initial = const {}]) async {
    if (await openForm(context,
        title: title, fields: fields, initial: initial, onSubmit: submit)) {
      await run(_load);
    }
  }

  Json _counts(Map<String, String> v, Set<String> numbers) => {
        for (final e in v.entries)
          e.key: numbers.contains(e.key) ? int.tryParse(e.value) ?? 0 : e.value
      };

  Map<String, String> _initial(Json r, List<RField> fields) =>
      {for (final f in fields) f.key: J.str(r, f.key) ?? ''};

  static final _public = plainChoices([
    'hidden', 'received', 'under_checking', 'evaluation', 'rechecking', //
    'checked', 'completed'
  ]);

  List<(String, VoidCallback)> _actions(Json r) {
    final id = r['id'];
    final status = J.token(r, 'status');
    switch (tab) {
      case 0:
        final fields = [
          for (final (k, l) in const [
            ('collected_count', 'Collected'),
            ('damaged_count', 'Damaged'),
            ('extra_sheet_count', 'Extra sheets')
          ])
            textField(k, l, kind: RKind.number),
          textField('invigilator_remarks', 'Invigilator remarks', long: true),
          textField('department_remarks', 'Department remarks', long: true),
        ];
        final groups = J.list(r['groups']);
        const nums = {'collected_count', 'damaged_count', 'extra_sheet_count'};
        Json payload(Map<String, String> v) => {
              ..._counts({for (final f in fields) f.key: v[f.key] ?? ''}, nums),
              'groups': [
                for (final g in groups)
                  {
                    'id': g['id'],
                    'collected_count':
                        int.tryParse(v['group_${g['id']}'] ?? '') ?? 0,
                    'remarks': J.str(g, 'remarks') ?? ''
                  }
              ]
            };
        void count(String title, String path, bool put) => _form(
            title,
            [
              ...fields.take(1),
              for (final g in groups)
                textField(
                    'group_${g['id']}',
                    joinText([
                      J.str(g, 'class.class_name|class_name'),
                      J.str(g, 'section.section_name|section_name'),
                      J.str(g, 'subject.name|subject_name'),
                      'of ${J.integer(g, 'expected_count')}'
                    ]),
                    kind: RKind.number),
              ...fields.skip(1)
            ],
            (v, _) => put
                ? Api.put('$_base/$path', payload(v))
                : Api.post('$_base/$path', payload(v)),
            {
              ..._initial(r, fields),
              for (final g in groups)
                'group_${g['id']}': '${J.integer(g, 'collected_count')}'
            });
        return [
          ('Count', () => count('Script Count', 'room-collections/$id', true)),
          (
            'Receive',
            () => _form(
                'Receive Scripts',
                [textField('remarks', 'Remarks', long: true)],
                (v, _) => Api.post('$_base/room-collections/$id/receive',
                    {'remarks': v['remarks'] ?? ''}))
          ),
          (
            'Reconcile',
            () => count('Reconcile', 'room-collections/$id/reconcile', false)
          ),
        ];
      case 1:
        final fields = [
          textField('script_count', 'Scripts', kind: RKind.number),
          textField('checked_count', 'Checked', kind: RKind.number),
          textField('public_status', 'Status students see',
              kind: RKind.select(_public)),
          textField('evaluator_instructions', 'Instructions', long: true),
          textField('internal_remarks', 'Internal remarks', long: true),
        ];
        return [
          (
            'Update',
            () => _form(
                'Update Bundle',
                fields,
                (v, _) => Api.put('$_base/bundles/$id',
                    _counts(v, {'script_count', 'checked_count'})),
                _initial(r, fields))
          ),
          ('Issue', () => _issue(id)),
          (
            'Recheck',
            () => _form(
                'Recheck Request',
                [
                  textField('student_id', 'Student',
                      required: true,
                      kind: RKind.search(studentSource, param: 'q')),
                  textField('reason', 'Reason', required: true, long: true),
                  textField('old_marks', 'Present marks', kind: RKind.number),
                  textField('student_visible_remark', 'Note for the student',
                      long: true),
                  textField('internal_remark', 'Internal note', long: true),
                ],
                (v, _) => Api.post('$_base/bundles/$id/recheck-requests', {
                      ...v,
                      'student_id': idOf(v['student_id']),
                      'old_marks': num.tryParse(v['old_marks'] ?? '')
                    }))
          ),
          (
            'Finalize',
            () async {
              if (await confirm(context,
                  title: 'Finalize this bundle?', action: 'Finalize')) {
                await _act('bundles/$id/finalize', 'Bundle finalized');
              }
            }
          ),
          if (status == 'finalized')
            ('Archive', () => _act('bundles/$id/archive', 'Bundle archived')),
        ];
      case 2:
        return [
          if (!const {'returned', 'received', 'completed'}.contains(status))
            (
              'Receive return',
              () => _act('assignments/$id/receive-return', 'Return received')
            )
        ];
      default:
        return [
          for (final (a, l) in const [
            ('approve', 'Approve'),
            ('reject', 'Reject'),
            ('complete', 'Complete'),
            ('close', 'Close')
          ])
            (
              l,
              () => _act(
                  'recheck-requests/$id/action', '$l recorded', {'action': a})
            )
        ];
    }
  }

  Future<void> _issue(dynamic id) async {
    if (employees.isEmpty &&
        !await run(() async => employees = await fetchRows(
            '/employees', const {}, ['employees', 'data', 'rows']))) {
      return;
    }
    await _form(
        'Issue Bundle',
        [
          textField('employee_id', 'Evaluator',
              required: true,
              kind: RKind.select(choicesFrom(employees, 'name'))),
          textField('assignment_type', 'Purpose',
              required: true,
              kind: RKind.select(plainChoices(['evaluation', 'rechecking']))),
          textField('due_at', 'Return by', kind: RKind.date),
          textField('department_remarks', 'Remarks', long: true),
          textField('public_status', 'Status students see',
              kind: RKind.select(_public)),
        ],
        (v, _) => Api.post('$_base/bundles/$id/issue', {
              ...v,
              'employee_id': idOf(v['employee_id']),
              'due_at': (v['due_at'] ?? '').isEmpty ? null : v['due_at']
            }),
        const {'assignment_type': 'evaluation', 'public_status': 'evaluation'});
  }

  @override
  Widget build(BuildContext context) => flow(
      'Answer Scripts',
      [
        pick('Seating plan', plan, choicesFrom(plans, 'name'), (v) {
          plan = v;
          run(_load);
        }, required: true),
        if (plan.isEmpty)
          const EmptyState(
              title: 'Choose a seating plan',
              message: 'Script collections and bundles belong to an exam plan.')
        else ...[
          TileGrid(children: [
            for (final e in summary.entries)
              if (e.value is num)
                StatTile(
                    label: J.humanize(e.key),
                    value: '${e.value}',
                    icon: Icons.description_rounded)
          ]),
          const SizedBox(height: Space.m),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  for (final (i, t) in _tabs.indexed)
                    ButtonSegment(value: i, label: Text(t.$2))
                ],
                selected: {tab},
                onSelectionChanged: busy
                    ? null
                    : (s) {
                        tab = s.first;
                        run(_load);
                      }),
          ),
          const SizedBox(height: Space.m),
          if (tab == 0)
            OutlinedButton(
                onPressed: busy
                    ? null
                    : () => _act('plans/$plan/generate-room-collections',
                        'Collections prepared'),
                child: const Text('Prepare collections from rooms')),
          if (tab == 1)
            OutlinedButton(
                onPressed: busy
                    ? null
                    : () => _act(
                        'plans/$plan/auto-create-bundles', 'Bundles created'),
                child: const Text('Create bundles automatically')),
          if (rows.isEmpty && !busy)
            const EmptyState(title: 'Nothing here yet'),
          for (final r in rows)
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(r,
                                'planRoom.room.name|plan_room.room.name|room.name|bundle_no|bundle_code|bundle.bundle_no|student.name|Student.name') ??
                            '#${r['id']}',
                        joinText([
                          J.str(r, 'employee.name|evaluator.name'),
                          J.str(r, 'class.class_name|Class.class_name'),
                          J.str(r, 'subject.name|Subject.name'),
                          if (r['expected_count'] != null)
                            'collected ${J.integer(r, 'collected_count')}/${J.integer(r, 'expected_count')}',
                          if (r['script_count'] != null)
                            'checked ${J.integer(r, 'checked_count')}/${J.integer(r, 'script_count')}',
                          J.str(r, 'reason'),
                          if (r['due_at'] != null) 'due ${J.day(r['due_at'])}'
                        ]),
                        status: J.str(r, 'status')),
                    Wrap(children: [
                      for (final (l, f) in _actions(r))
                        TextButton(onPressed: busy ? null : f, child: Text(l)),
                      if (tab < 2)
                        TextButton(
                            onPressed: () => openRemoteDocument(context,
                                '$_base/${_tabs[tab].$1}/${r['id']}/pdf',
                                title: '${_tabs[tab].$2} ${r['id']}'),
                            child: const Text('PDF')),
                    ]),
                  ]),
            ),
        ],
      ],
      onRefresh: init,
      actions: [
        PopupMenuButton<String>(
            tooltip: 'Reports',
            enabled: plan.isNotEmpty,
            icon: const Icon(Icons.picture_as_pdf_rounded),
            onSelected: (r) => openRemoteDocument(context, '$_base/reports/pdf',
                query: {'plan_id': plan, 'report': r},
                title: 'Answer scripts ${J.humanize(r)}'),
            itemBuilder: (_) => [
                  for (final r in const [
                    'full-register', 'room-collections', 'bundles', //
                    'evaluator-issues', 'rechecks'
                  ])
                    PopupMenuItem(
                        value: r,
                        child: Text(J.humanize(r.replaceAll('-', '_'))))
                ])
      ]);
}

/// Roles that manage examinations.
const examManagers = {
  AppRoles.examination,
  AppRoles.coordinator,
  AppRoles.principal,
  AppRoles.superadmin
};
