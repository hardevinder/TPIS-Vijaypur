import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

// --------------------------------------------------------------- mentoring

class MentoringPage extends StatefulWidget {
  final String role;
  const MentoringPage({super.key, required this.role});
  @override
  State<MentoringPage> createState() => _MentoringState();
}

class _MentoringState extends FlowState<MentoringPage> {
  Json me = {}, counts = {};
  List<Json>? rows;
  String get _role => AppRoles.normalize(widget.role);
  bool get _student => _role == AppRoles.student;
  bool get _manages => const {
        AppRoles.principal,
        AppRoles.coordinator,
        AppRoles.superadmin,
        AppRoles.admin
      }.contains(_role);

  @override
  Future<void> init() async {
    if (_student) {
      me = await fetchMap('/student-mentoring/me');
      return;
    }
    final d = await fetchMap('/student-mentoring/dashboard');
    counts = J.map(d['counts'] ?? d);
    rows = await fetchRows('/student-mentoring/assignments', const {},
        ['assignments', 'data', 'rows']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Mentoring',
      _student
          ? (me.isEmpty
              ? const []
              : me['assignment'] == null
                  ? const [
                      EmptyState(
                          icon: Icons.handshake_rounded,
                          title: 'No mentor assigned yet',
                          message:
                              'Your school will show your mentor and shared notes here.')
                    ]
                  : _MenteeView.build(context, me))
          : [
              TileGrid(children: [
                for (final (k, l, i) in const [
                  ('mentees', 'Mentees', Icons.groups_rounded),
                  ('open_concerns', 'Open concerns', Icons.flag_rounded),
                  (
                    'high_priority',
                    'High priority',
                    Icons.priority_high_rounded
                  ),
                  ('followups_due', 'Follow-ups due', Icons.event_rounded)
                ])
                  if (counts[k] != null)
                    StatTile(label: l, value: '${counts[k]}', icon: i)
              ]),
              const SizedBox(height: Space.m),
              if (rows?.isEmpty ?? false)
                const EmptyState(title: 'No mentees assigned'),
              for (final r in rows ?? const <Json>[])
                TCard(
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => _MenteePage('${r['id']}')));
                      await run(init);
                    },
                    child: cardTitle(
                        context,
                        J.str(r, 'student.name|Student.name') ?? 'Student',
                        joinText([
                          J.str(r, 'student.admission_number'),
                          J.str(r,
                              'student.Class.class_name|class.class_name|class_name'),
                          J.str(r,
                              'student.Section.section_name|section.section_name|section_name'),
                          if (J.str(r, 'mentor.name|mentor_name')
                              case final String m)
                            'Mentor $m'
                        ]),
                        status: J.str(r, 'risk.level|status'))),
            ],
      onRefresh: init,
      floating: _manages
          ? FloatingActionButton.extended(
              onPressed: () async {
                if (await Navigator.of(context).push<bool>(MaterialPageRoute(
                        builder: (_) => const _AssignMentor())) ==
                    true) {
                  await run(init);
                }
              },
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Assign'))
          : null);
}

class _MenteeView {
  static List<Widget> build(BuildContext context, Json d,
      {Widget Function(Json concern)? concernActions}) {
    final a = J.map(d['assignment']);
    final concerns = J.list(a['concerns'] ?? d['concerns']);
    final talks = J.list(a['interactions'] ?? d['interactions']);
    return [
      cardTitle(
          context,
          J.str(a, 'student.name') ?? 'Mentor',
          joinText([
            J.str(a, 'student.admission_number'),
            if (J.str(a, 'mentor.name|mentor_name') case final String m)
              'Mentor $m'
          ])),
      const SizedBox(height: Space.m),
      TileGrid(children: [
        if (J.raw(d, 'risk.attendance.percentage') != null)
          StatTile(
              label: 'Attendance',
              value: pct(J.raw(d, 'risk.attendance.percentage')),
              icon: Icons.event_available_rounded),
        if (J.raw(d, 'risk.notebook_issues') != null)
          StatTile(
              label: 'Notebook issues',
              value: '${J.raw(d, 'risk.notebook_issues')}',
              icon: Icons.menu_book_rounded),
      ]),
      for (final x in J.list(J.raw(d, 'risk.alerts')))
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_rounded,
                color: J.token(x, 'severity') == 'high'
                    ? context.tpis.danger
                    : context.tpis.warning),
            title: Text(J.str(x, 'text') ?? '')),
      const SectionTitle('Concerns'),
      if (concerns.isEmpty) const Text('None recorded.'),
      for (final c in concerns)
        TCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cardTitle(
                context,
                J.str(c, 'title') ?? 'Concern',
                joinText([
                  J.humanize(J.str(c, 'category') ?? ''),
                  J.str(c, 'details'),
                  if (J.str(c, 'action_plan') case final String p) 'Plan: $p',
                  if (c['next_follow_up'] != null)
                    'follow up ${J.day(c['next_follow_up'])}'
                ]),
                status: joinText([J.str(c, 'severity'), J.str(c, 'status')])),
            if (concernActions != null) concernActions(c),
          ]),
        ),
      const SectionTitle('Meetings and notes'),
      if (talks.isEmpty) const Text('None recorded.'),
      for (final t in talks)
        TCard(
            child: cardTitle(
                context,
                J.humanize(J.str(t, 'interaction_type') ?? 'Note'),
                joinText([
                  J.day(t['interaction_date'] ?? t['createdAt'], fallback: ''),
                  J.str(t, 'summary'),
                  J.str(t, 'action_taken'),
                  if (t['follow_up_date'] != null)
                    'follow up ${J.day(t['follow_up_date'])}'
                ]))),
    ];
  }
}

class _MenteePage extends StatefulWidget {
  final String id;
  const _MenteePage(this.id);
  @override
  State<_MenteePage> createState() => _MenteeState();
}

class _MenteeState extends FlowState<_MenteePage> {
  Json d = {};
  String get _base => '/student-mentoring';

  @override
  Future<void> init() async =>
      d = await fetchMap('$_base/assignments/${widget.id}');

  static List<RChoice> _choices(List<String> v) =>
      [for (final e in v) RChoice(e, J.humanize(e))];

  Future<void> _add(bool concern) async {
    if (await openForm(context,
        title: concern ? 'New Concern' : 'Record Meeting',
        fields: concern
            ? [
                textField('category', 'Category',
                    required: true,
                    kind: RKind.select(_choices(const [
                      'academic', 'attendance', 'homework_notebook', //
                      'behaviour', 'career', 'financial', 'personal_general',
                      'backlog', 'internship_placement', 'other'
                    ]))),
                textField('severity', 'Severity',
                    required: true,
                    kind: RKind.select(
                        _choices(const ['low', 'medium', 'high']))),
                textField('title', 'Title', required: true),
                textField('details', 'Details', long: true),
                textField('action_plan', 'Action plan', long: true),
                textField('next_follow_up', 'Next follow-up', kind: RKind.date),
                textField('student_visible', 'Student can see this',
                    kind: RKind.flag),
              ]
            : [
                textField('interaction_type', 'Type',
                    required: true,
                    kind: RKind.select(_choices(const [
                      'meeting', 'counselling', 'parent_contact', //
                      'phone_call', 'career_guidance', 'academic_review',
                      'other'
                    ]))),
                textField('summary', 'Summary', required: true, long: true),
                textField('action_taken', 'Action taken', long: true),
                textField('follow_up_date', 'Follow-up date', kind: RKind.date),
                textField('student_visible', 'Student can see this',
                    kind: RKind.flag),
              ],
        initial: concern
            ? const {'severity': 'medium', 'category': 'academic'}
            : const {'interaction_type': 'meeting'},
        onSubmit: (v, _) => Api.post(
                '$_base/assignments/${widget.id}/${concern ? 'concerns' : 'interactions'}',
                {
                  for (final e in v.entries)
                    e.key: e.value.isEmpty ? null : e.value,
                  'student_visible': v['student_visible'] == 'true'
                }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Mentee',
      d.isEmpty
          ? const []
          : _MenteeView.build(context, d,
              concernActions: (c) => Wrap(children: [
                    if (J.token(c, 'status') != 'resolved')
                      TextButton(
                          onPressed: () => run(() async {
                                await Api.patch('$_base/concerns/${c['id']}',
                                    {'status': 'resolved'});
                                await init();
                              }, done: 'Concern resolved'),
                          child: const Text('Mark resolved'))
                  ])),
      onRefresh: init,
      bottom: Row(children: [
        Expanded(
            child: OutlinedButton(
                onPressed: busy ? null : () => _add(true),
                child: const Text('Add concern'))),
        const SizedBox(width: Space.s),
        Expanded(
            child: FilledButton(
                onPressed: busy ? null : () => _add(false),
                child: const Text('Record meeting'))),
      ]));
}

class _AssignMentor extends StatefulWidget {
  const _AssignMentor();
  @override
  State<_AssignMentor> createState() => _AssignState();
}

class _AssignState extends FlowState<_AssignMentor> {
  Json meta = {};
  String mentor = '', cls = '', section = '', notes = '';
  List<Json> students = [];
  final selected = <String>{};

  @override
  Future<void> init() async => meta = await fetchMap('/student-mentoring/meta');

  Future<void> _load() async {
    selected.clear();
    students = cls.isEmpty
        ? []
        : await fetchRows(
            '/student-mentoring/students',
            {'class_id': cls, if (section.isNotEmpty) 'section_id': section},
            ['students', 'data']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Assign Mentor',
      [
        pick(
            'Mentor',
            mentor,
            [
              for (final m in J.list(meta['mentors']))
                RChoice('${m['user_id']}',
                    joinText([J.str(m, 'name'), J.str(m, 'designation')]))
            ],
            (v) => mentor = v,
            required: true),
        pick('Class', cls,
            choicesFrom(J.list(meta['classes']), 'class_name|name'), (v) {
          cls = v;
          run(_load);
        }, required: true),
        pick('Section', section,
            choicesFrom(J.list(meta['sections']), 'section_name|name'), (v) {
          section = v;
          run(_load);
        }),
        entry('notes', 'Notes', '', (v) => notes = v, lines: 3),
        for (final s in students)
          CheckboxListTile(
              title: Text(J.str(s, 'name') ?? 'Student'),
              subtitle: Text(J.str(s, 'admission_number') ?? ''),
              value: selected.contains('${s['id']}'),
              onChanged: (on) => setState(() => on!
                  ? selected.add('${s['id']}')
                  : selected.remove('${s['id']}'))),
      ],
      bottom: go(
          'Assign ${selected.length} students',
          selected.isEmpty || mentor.isEmpty
              ? null
              : () async {
                  if (await run(() async {
                        await Api.post('/student-mentoring/assignments/bulk', {
                          'mentor_user_id': idOf(mentor),
                          'class_id': idOf(cls),
                          'section_id': idOf(section),
                          'session_id': '',
                          'notes': notes,
                          'student_ids': selected.map(idOf).toList()
                        });
                        dirty = false;
                      }, done: 'Mentor assigned') &&
                      mounted) {
                    Navigator.pop(this.context, true);
                  }
                },
          icon: Icons.handshake_rounded));
}

// --------------------------------------------- health & physical education

class HpePage extends StatefulWidget {
  const HpePage({super.key});
  @override
  State<HpePage> createState() => _HpeState();
}

class _HpeState extends FlowState<HpePage> {
  Json d = {};
  @override
  Future<void> init() async => d = await fetchMap('/hpe/dashboard');

  @override
  Widget build(BuildContext context) {
    void open(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final stats = J.map(d['counts'] ?? d['summary'] ?? d);
    return flow(
        'Health & Physical Education',
        [
          TileGrid(children: [
            for (final e in stats.entries)
              if (e.value is num)
                StatTile(
                    label: J.humanize(e.key),
                    value: '${e.value}',
                    icon: Icons.sports_rounded)
          ]),
          const SectionTitle('Manage'),
          for (final (t, s, i, w) in <(String, String, IconData, Widget)>[
            (
              'Activities',
              'Yoga, games and awareness with participation',
              Icons.directions_run_rounded,
              const _HpeRecords(false)
            ),
            (
              'Competitions',
              'Sports results, positions and awards',
              Icons.emoji_events_rounded,
              const _HpeRecords(true)
            ),
            (
              'Fitness tests',
              'Record results for a whole class',
              Icons.timer_rounded,
              const _HpeClass(false)
            ),
            (
              'Readiness summary',
              'Coverage by student',
              Icons.fact_check_rounded,
              const _HpeClass(true)
            ),
          ])
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(i, color: context.scheme.primary),
                title: Text(t),
                subtitle: Text(s),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => open(w)),
        ],
        onRefresh: init);
  }
}

class _HpeRecords extends StatefulWidget {
  final bool sports;
  const _HpeRecords(this.sports);
  @override
  State<_HpeRecords> createState() => _HpeRecordsState();
}

class _HpeRecordsState extends FlowState<_HpeRecords> {
  List<Json>? rows;
  bool get _sports => widget.sports;
  String get _base => _sports ? '/hpe/sports/competitions' : '/hpe/activities';

  @override
  Future<void> init() async => rows = await fetchRows(
      _base, const {}, [_sports ? 'competitions' : 'activities', 'data']);

  Future<void> _create() async {
    late List<List<Json>> r;
    if (!await run(() async => r = await Future.wait([
          fetchRows('/sessions'),
          fetchRows('/classes'),
          fetchRows('/sections')
        ]))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: _sports ? 'New Competition' : 'New Activity',
        fields: [
          textField('title', 'Title', required: true),
          if (_sports) ...[
            textField('sport', 'Sport', required: true),
            textField('level', 'Level',
                required: true,
                kind: RKind.select([
                  for (final e in const [
                    'intra_class', 'inter_house', 'inter_school', //
                    'district', 'state', 'national', 'other'
                  ])
                    RChoice(e, J.humanize(e))
                ])),
            textField('venue', 'Venue'),
            textField('competition_date', 'Date',
                required: true, kind: RKind.date),
          ] else ...[
            textField('category', 'Category',
                required: true,
                kind: RKind.select([
                  for (final e in const [
                    'games_sports', 'yoga', 'fitness', //
                    'health_awareness', 'other'
                  ])
                    RChoice(e, J.humanize(e))
                ])),
            textField('activity_date', 'Date',
                required: true, kind: RKind.date),
          ],
          textField('session_id', 'Session',
              required: true, kind: RKind.select(choicesFrom(r[0], 'name'))),
          textField('class_id', 'Class',
              required: true,
              kind: RKind.select(choicesFrom(r[1], 'class_name'))),
          textField('section_id', 'Section',
              kind: RKind.select(choicesFrom(r[2], 'section_name'))),
          textField(_sports ? 'notes' : 'description',
              _sports ? 'Notes' : 'Description',
              long: true),
        ],
        initial: {
          'session_id': activeSession(r[0]),
          'activity_date': todayIso(),
          'competition_date': todayIso()
        },
        onSubmit: (v, _) => Api.post(_base, {
              for (final e in v.entries)
                if (e.value.isNotEmpty)
                  e.key: e.key.endsWith('_id') ? idOf(e.value) : e.value
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      _sports ? 'Competitions' : 'Activities',
      [
        if (rows?.isEmpty ?? false) const EmptyState(title: 'None recorded'),
        for (final r in rows ?? const <Json>[])
          TCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => _HpeRoster('$_base/${r['id']}', _sports))),
              child: cardTitle(
                  context,
                  J.str(r, 'title') ?? '',
                  joinText([
                    J.str(r, 'sport'),
                    J.humanize(J.str(r, 'category|level') ?? ''),
                    J.str(r, 'venue'),
                    J.day(r['activity_date'] ?? r['competition_date'],
                        fallback: '')
                  ]),
                  status: J.str(r, 'status'))),
      ],
      onRefresh: init,
      floating: FloatingActionButton.extended(
          onPressed: busy ? null : _create,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add')));
}

class _HpeRoster extends StatefulWidget {
  final String base;
  final bool sports;
  const _HpeRoster(this.base, this.sports);
  @override
  State<_HpeRoster> createState() => _HpeRosterState();
}

class _HpeRosterState extends FlowState<_HpeRoster> {
  List<Json> students = [];
  final entries = <String, Json>{};

  @override
  Future<void> init() async {
    final d = await fetchMap('${widget.base}/roster');
    students = J.list(d['students']);
    entries.clear();
    for (final e in J.list(d['entries'])) {
      entries['${e['student_id']}'] = {
        for (final k in [
          'status', 'observation', 'position', 'award', 'remarks' //
        ])
          k: J.str(e, k) ?? ''
      };
    }
    dirty = false;
  }

  @override
  Widget build(BuildContext context) => flow(
      'Participation',
      [
        for (final s in students)
          () {
            final id = '${s['id']}';
            final e = entries[id] ??= {'status': ''};
            return TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(context, J.str(s, 'name') ?? 'Student',
                        J.str(s, 'admission_number')),
                    const SizedBox(height: Space.s),
                    pick('Status', e['status'] ?? '', [
                      for (final x in const [
                        'participated', 'not_participated', 'excused' //
                      ])
                        RChoice(x, J.humanize(x))
                    ], (v) {
                      dirty = true;
                      e['status'] = v;
                    }),
                    if (e['status'] == 'participated')
                      for (final (k, l) in widget.sports
                          ? const [
                              ('position', 'Position'),
                              ('award', 'Award'),
                              ('remarks', 'Remarks')
                            ]
                          : const [('observation', 'Observation')])
                        entry('$id-$k', l, e[k] ?? '', (v) => e[k] = v),
                  ]),
            );
          }(),
        if (students.isEmpty && !busy) const EmptyState(title: 'No students'),
      ],
      bottom: go(
          'Save',
          () => run(() async {
                await Api.put(
                    '${widget.base}/${widget.sports ? 'results' : 'participants'}',
                    {
                      'entries': [
                        for (final e in entries.entries)
                          if ('${e.value['status']}'.isNotEmpty)
                            {
                              'student_id': idOf(e.key),
                              'status': e.value['status'],
                              for (final k in widget.sports
                                  ? const ['position', 'award', 'remarks']
                                  : const ['observation'])
                                k: e.value[k] ?? ''
                            }
                      ]
                    });
                dirty = false;
              }, done: 'Saved'),
          icon: Icons.save_rounded));
}

class _HpeClass extends StatefulWidget {
  final bool readiness;
  const _HpeClass(this.readiness);
  @override
  State<_HpeClass> createState() => _HpeClassState();
}

class _HpeClassState extends FlowState<_HpeClass> {
  List<RChoice> sessions = [], classes = [], sections = [], tests = [];
  String session = '', cls = '', section = '', test = '', date = todayIso();
  List<Json> students = [];
  final values = <String, String>{};
  Json coverage = {};
  int version = 0;

  @override
  Future<void> init() async {
    final r = await Future.wait([
      fetchRows('/sessions'),
      fetchRows('/classes'),
      fetchRows('/sections'),
      if (!widget.readiness)
        fetchRows('/hpe/fitness/tests', const {}, ['tests'])
    ]);
    sessions = choicesFrom(r[0], 'name');
    session = activeSession(r[0]);
    classes = choicesFrom(r[1], 'class_name');
    sections = choicesFrom(r[2], 'section_name');
    if (!widget.readiness) tests = choicesFrom(r[3], 'label|name', 'code');
  }

  Future<void> _load() async {
    final d = await fetchMap(
        widget.readiness ? '/hpe/readiness/summary' : '/hpe/fitness/students', {
      'session_id': session,
      'class_id': cls,
      if (section.isNotEmpty) 'section_id': section
    });
    students = J.list(d['students']);
    coverage = J.map(d['coverage']);
    values.clear();
    version++;
    if (students.isEmpty) throw const ApiException('No students found.');
  }

  Future<void> _save() async {
    final list = [
      for (final e in values.entries)
        if (num.tryParse(e.value) case final num v)
          {'student_id': idOf(e.key), 'result_value': v}
    ];
    await run(() async {
      if (list.isEmpty) throw const ApiException('Enter at least one result.');
      await Api.post('/hpe/fitness/results', {
        'test_code': test,
        'assessment_date': date,
        'session_id': idOf(session),
        'class_id': idOf(cls),
        'section_id': idOf(section),
        'entries': list
      });
      dirty = false;
    }, done: '${list.length} results saved');
  }

  @override
  Widget build(BuildContext context) => flow(
      widget.readiness ? 'Readiness Summary' : 'Fitness Tests',
      [
        if (!widget.readiness) ...[
          pick('Test', test, tests, (v) => test = v, required: true),
          dateField('Date', date, (v) => date = v.isEmpty ? date : v),
        ],
        pick('Session', session, sessions, (v) => session = v, required: true),
        pick('Class', cls, classes, (v) => cls = v, required: true),
        pick('Section', section, sections, (v) => section = v,
            required: !widget.readiness),
        go(
            'Show students',
            session.isEmpty ||
                    cls.isEmpty ||
                    (!widget.readiness && section.isEmpty)
                ? null
                : () => run(_load)),
        const SizedBox(height: Space.m),
        for (final e in coverage.entries)
          Line(J.humanize(e.key), e.value is num ? '${e.value}' : pct(e.value)),
        for (final s in students)
          widget.readiness
              ? TCard(
                  child: cardTitle(
                      context,
                      J.str(s, 'name') ?? 'Student',
                      joinText([
                        'Activities ${J.integer(s, 'activities')}',
                        'fitness ${J.integer(s, 'fitness')}',
                        'competitions ${J.integer(s, 'competitions')}',
                        'sewa ${J.str(s, 'sewa_hours') ?? 0} h'
                      ])))
              : Padding(
                  padding: const EdgeInsets.only(bottom: Space.m),
                  child: entry(
                      '$version-${s['id']}',
                      J.str(s, 'name') ?? 'Student',
                      '',
                      (v) => values['${s['id']}'] = v,
                      number: true)),
      ],
      bottom: widget.readiness || students.isEmpty
          ? null
          : go('Save results', test.isEmpty ? null : _save,
              icon: Icons.save_rounded));
}
