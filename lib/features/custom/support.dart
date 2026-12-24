// Student safety cases, clubs and activities, scholarships, working days.
// Contracts: ses-backend studentGrievanceController, studentActivitiesController,
// scholarshipController and workingDaysController.
import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

bool _isStudent(String role) => role == 'student';

/// Form values without the ones left blank or picked as files.
Map<String, dynamic> filled(Map<String, dynamic> v,
        [Set<String> skip = const {'file'}]) =>
    {
      for (final e in v.entries)
        if (!skip.contains(e.key) && e.value != null && '${e.value}'.isNotEmpty)
          e.key: e.value
    };

// ------------------------------------------------------------ safety cases

const _cases = '/student-grievances';
const _caseStatuses = [
  'submitted', 'under_review', 'assigned', 'action_in_progress', //
  'resolved', 'closed'
];
const _priorities = ['low', 'medium', 'high', 'critical'];

/// A student's own cases, or the cases a member of staff may handle.
class GrievancesPage extends StatefulWidget {
  final String role;
  const GrievancesPage(this.role, {super.key});
  @override
  State<GrievancesPage> createState() => _GrievancesState();
}

class _GrievancesState extends FlowState<GrievancesPage> {
  late final bool student = _isStudent(widget.role);
  Json meta = {}, counts = {};
  List<Json>? rows;
  String status = '';

  @override
  Future<void> init() async {
    if (meta.isEmpty) meta = await fetchMap('$_cases/meta');
    if (!student) {
      counts = J.map((await fetchMap('$_cases/dashboard'))['counts']);
    }
    rows = await fetchRows(student ? '$_cases/student/me' : '$_cases/cases',
        {if (status.isNotEmpty) 'status': status}, ['cases']);
  }

  Future<void> _new() async {
    if (await openForm(context,
        title: 'Report a Concern',
        submit: 'Submit securely',
        message: 'Only authorised school staff can read this. If someone is '
            'in danger now, tell a teacher or call emergency services.',
        fields: [
          textField('category', 'Category',
              required: true,
              kind: RKind.select(humanChoices([
                for (final c in (meta['categories'] as List? ?? [])) '$c'
              ]))),
          textField('title', 'Title', required: true),
          textField('description', 'What happened', required: true, long: true),
          textField('incident_date', 'Date of incident', kind: RKind.date),
          textField('incident_location', 'Place'),
          textField('priority', 'How urgent is it',
              kind: RKind.select(humanChoices(_priorities))),
          textField('anonymous_to_handlers', 'Hide my name from staff',
              kind: RKind.flag),
        ],
        initial: const {'priority': 'medium'},
        onSubmit: (v, _) => Api.post(_cases, filled(v)))) {
      if (mounted) toast(context, 'Your concern has been submitted');
      await run(init);
    }
  }

  Future<void> _open(Json c) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GrievanceDetailPage(
                '${c['id']}', widget.role, J.list(meta['handlers']))));
    if (mounted) await run(init);
  }

  @override
  Widget build(BuildContext context) => flow(
      student ? 'Report & Support' : 'Student Safety Cases',
      [
        if (counts.isNotEmpty) ...[
          Line('Open', '${J.integer(counts, 'open')}'),
          Line('Critical', '${J.integer(counts, 'critical')}'),
          Line('Follow-ups due', '${J.integer(counts, 'followups_due')}'),
          const SizedBox(height: Space.m),
        ],
        if (!student)
          pick('Status', status, humanChoices(_caseStatuses), (v) {
            status = v;
            run(init);
          }),
        if (rows?.isEmpty ?? false)
          EmptyState(
              icon: Icons.shield_outlined,
              title: 'No cases',
              message: student
                  ? 'You can report bullying, harassment or any safety worry '
                      'here in confidence.'
                  : null),
        for (final c in rows ?? const <Json>[])
          TCard(
              onTap: () => _open(c),
              child: cardTitle(
                  context,
                  J.str(c, 'title') ?? '',
                  joinText([
                    J.str(c, 'case_number'),
                    J.humanize(J.str(c, 'category') ?? ''),
                    if (!student) J.str(c, 'reporter_label'),
                    J.day(c['createdAt'])
                  ]),
                  status: J.str(c, 'status'))),
      ],
      onRefresh: init,
      floating: student
          ? FloatingActionButton.extended(
              onPressed: busy ? null : _new,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Report'))
          : null);
}

class GrievanceDetailPage extends StatefulWidget {
  final String id, role;
  final List<Json> handlers;
  const GrievanceDetailPage(this.id, this.role, this.handlers, {super.key});
  @override
  State<GrievanceDetailPage> createState() => _GrievanceState();
}

class _GrievanceState extends FlowState<GrievanceDetailPage> {
  late final bool student = _isStudent(widget.role);
  Json c = {};
  bool manager = false;
  String get _path => '$_cases/${widget.id}';

  @override
  Future<void> init() async {
    final d = await fetchMap(_path);
    c = J.map(d['case']);
    manager = d['can_manage_all'] == true;
  }

  Future<void> _note() async {
    if (await openForm(context,
        title: 'Add an Update',
        submit: 'Send',
        fields: [textField('note', 'Update', required: true, long: true)],
        onSubmit: (v, _) => Api.post('$_path/student-update', v))) {
      await run(init);
    }
  }

  Future<void> _file() async {
    if (await openForm(context,
        title: 'Add Evidence',
        submit: 'Upload',
        message: 'PDF, Word or image, up to 15 MB.',
        fields: [
          textField('title', 'Title'),
          textField('file', 'File',
              required: true, kind: RKind.file(RAccept.any)),
          if (!student)
            textField('student_visible', 'Show to the student',
                kind: RKind.flag),
        ],
        onSubmit: (v, files) => Api.send('POST', '$_path/evidence',
                body: filled(v),
                files: [
                  for (final f in files.values) ApiFile('file', f.name, f.bytes)
                ]))) {
      await run(init);
    }
  }

  Future<void> _update() async {
    if (await openForm(context, title: 'Update Case', fields: [
      textField('status', 'Status',
          kind: RKind.select(humanChoices(_caseStatuses))),
      textField('priority', 'Priority',
          kind: RKind.select(humanChoices(_priorities))),
      if (manager)
        textField('assigned_to_user_id', 'Assigned to',
            kind: RKind.select([
              for (final h in widget.handlers)
                RChoice('${h['user_id']}',
                    joinText([J.str(h, 'name'), J.str(h, 'designation')]))
            ])),
      textField('next_follow_up', 'Next follow-up', kind: RKind.date),
      textField('resolution_summary', 'Resolution', long: true),
      textField('note', 'Note', long: true),
      textField('student_visible', 'Show the note to the student',
          kind: RKind.flag),
    ], initial: {
      for (final k in const [
        'status', 'priority', 'assigned_to_user_id', //
        'next_follow_up', 'resolution_summary'
      ])
        k: J.str(c, k) ?? ''
    }, onSubmit: (v, _) {
      final user = '${v['assigned_to_user_id'] ?? ''}';
      return Api.patch(_path, {
        for (final k in const [
          'status', 'priority', 'next_follow_up', //
          'resolution_summary', 'note', 'student_visible'
        ])
          k: v[k],
        if (manager) ...{
          'assigned_to_user_id': idOf(user),
          'assigned_to_employee_id': widget.handlers
              .where((h) => '${h['user_id']}' == user)
              .firstOrNull?['id'],
        }
      });
    })) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) {
    final closed = J.token(c, 'status') == 'closed';
    return flow(
        J.str(c, 'case_number') ?? 'Case',
        [
          if (c.isNotEmpty) ...[
            cardTitle(context, J.str(c, 'title') ?? '',
                J.humanize(J.str(c, 'category') ?? ''),
                status: J.str(c, 'status')),
            const SizedBox(height: Space.m),
            Text(J.str(c, 'description') ?? ''),
            const SizedBox(height: Space.m),
            if (!student) Line('Reported by', J.str(c, 'reporter_label') ?? ''),
            Line('Priority', J.humanize(J.str(c, 'priority') ?? '')),
            Line('Date', J.day(c['incident_date'])),
            Line('Place', J.str(c, 'incident_location') ?? ''),
            Line('Handled by', J.str(c, 'assignedEmployee.name') ?? ''),
            if (J.str(c, 'resolution_summary') case final String s)
              Line('Resolution', s),
            Wrap(spacing: Space.s, children: [
              if (student && !closed)
                OutlinedButton(
                    onPressed: busy ? null : _note,
                    child: const Text('Add update')),
              OutlinedButton(
                  onPressed: busy ? null : _file,
                  child: const Text('Add evidence')),
              if (!student)
                FilledButton(
                    onPressed: busy ? null : _update,
                    child: const Text('Update case')),
            ]),
            if (J.list(c['evidence']).isNotEmpty)
              const SectionTitle('Evidence'),
            for (final e in J.list(c['evidence']))
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.attach_file_rounded),
                  title: Text(J.str(e, 'title|original_name') ?? 'File'),
                  onTap: () => openRemoteDocument(
                      context, '$_path/evidence/${e['id']}/download',
                      title: J.str(e, 'original_name') ?? 'Evidence')),
            const SectionTitle('History'),
            for (final e in J.list(c['events']))
              Line(J.dayTime(e['createdAt']),
                  J.str(e, 'note') ?? J.humanize('${e['event_type'] ?? ''}')),
          ],
        ],
        onRefresh: init);
  }
}

// --------------------------------------------------- clubs and activities

const _acts = '/student-activities';

class ClubsPage extends StatefulWidget {
  final String role;
  const ClubsPage(this.role, {super.key});
  @override
  State<ClubsPage> createState() => _ClubsState();
}

class _ClubsState extends FlowState<ClubsPage> {
  late final bool student = _isStudent(widget.role);
  String view = 'events';
  Json meta = {}, mine = {};
  List<Json> clubs = [], events = [];

  @override
  Future<void> init() async {
    final got = await Future.wait<dynamic>([
      fetchMap('$_acts/meta'),
      fetchRows('$_acts/clubs', const {}, ['clubs']),
      fetchRows('$_acts/events', const {}, ['events']),
      if (student) fetchMap('$_acts/my-activity'),
    ]);
    meta = got[0];
    clubs = got[1];
    events = got[2];
    if (student) mine = got[3];
  }

  Future<void> _do(String path, String done, [Object? body]) => run(() async {
        await Api.post(path, body);
        await init();
      }, done: done);

  Future<void> _club([Json? c]) async {
    if (await openForm(context,
        title: c == null ? 'New Club' : 'Edit Club',
        fields: [
          textField('name', 'Name', required: true),
          textField('club_type', 'Type',
              kind: RKind.select(
                  humanChoices(['club', 'house', 'house_team', 'society']))),
          textField('description', 'Description', long: true),
          textField('faculty_coordinator_employee_id', 'Teacher in charge',
              kind:
                  RKind.select(choicesFrom(J.list(meta['employees']), 'name'))),
          textField('join_policy', 'Joining',
              kind: RKind.select([
                RChoice('open', 'Anyone may join'),
                RChoice('approval', 'Needs approval'),
                RChoice('invite', 'By invitation')
              ])),
          textField('capacity', 'Places', kind: RKind.number),
          textField('is_active', 'Active', kind: RKind.flag),
        ],
        initial: {
          for (final k in const [
            'name', 'club_type', 'description', 'join_policy', 'capacity', //
            'faculty_coordinator_employee_id'
          ])
            k: J.str(
                    c ?? const {'club_type': 'club', 'join_policy': 'approval'},
                    k) ??
                '',
          'is_active': '${c == null || J.truthy(c['is_active'])}',
        },
        onSubmit: (v, _) => c == null
            ? Api.post('$_acts/clubs', filled(v))
            : Api.patch('$_acts/clubs/${c['id']}', v))) {
      await run(init);
    }
  }

  Future<void> _event([Json? e]) async {
    if (await openForm(context,
        title: e == null ? 'New Activity' : 'Edit Activity',
        message: 'Publishing notifies the students it is open to.',
        fields: [
          textField('title', 'Title', required: true),
          textField('event_date', 'Date', required: true, kind: RKind.date),
          textField('club_id', 'Club',
              kind: RKind.select(choicesFrom(clubs, 'name'))),
          textField('venue', 'Place'),
          textField('description', 'Description', long: true),
          textField('target_class_id', 'Class (blank for all)',
              kind: RKind.select(
                  choicesFrom(J.list(meta['classes']), 'class_name'))),
          textField('max_participants', 'Places', kind: RKind.number),
          textField('status', 'Status',
              required: true,
              kind: RKind.select(humanChoices(
                  ['draft', 'published', 'completed', 'cancelled']))),
        ],
        initial: {
          for (final k in const [
            'title', 'event_date', 'club_id', 'venue', 'description', //
            'target_class_id', 'max_participants', 'status'
          ])
            k: J.str(e ?? const {'status': 'draft'}, k) ?? '',
        },
        onSubmit: (v, _) => e == null
            ? Api.post('$_acts/events', filled(v))
            : Api.patch('$_acts/events/${e['id']}', v))) {
      await run(init);
    }
  }

  void _people(Json row, {required bool club}) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => ActivityPeoplePage(row, club: club)));

  Widget _clubCard(Json c) {
    final m = J.str(c, 'my_membership.status');
    final canJoin = student &&
        (m == null || const {'left', 'rejected'}.contains(m)) &&
        J.str(c, 'join_policy') != 'invite';
    return TCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cardTitle(
            context,
            J.str(c, 'name') ?? '',
            joinText([
              J.humanize(J.str(c, 'club_type') ?? ''),
              '${J.integer(c, 'member_count')} members',
              J.str(c, 'facultyCoordinator.name')
            ]),
            status: student
                ? m
                : J.truthy(c['is_active'])
                    ? null
                    : 'inactive'),
        if (J.str(c, 'description') case final String s) Text(s),
        Wrap(children: [
          if (canJoin)
            TextButton(
                onPressed: () =>
                    _do('$_acts/clubs/${c['id']}/join', 'Request sent'),
                child: Text(J.str(c, 'join_policy') == 'open'
                    ? 'Join'
                    : 'Ask to join')),
          if (!student)
            TextButton(
                onPressed: () => _people(c, club: true),
                child: const Text('Members')),
          if (meta['manager'] == true)
            TextButton(onPressed: () => _club(c), child: const Text('Edit')),
        ]),
      ]),
    );
  }

  Widget _eventCard(Json e) {
    final reg = J.str(e, 'my_registration.registration_status');
    final past = (J.str(e, 'event_date') ?? '').compareTo(todayIso()) < 0;
    return TCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cardTitle(
            context,
            J.str(e, 'title') ?? '',
            joinText([
              J.day(e['event_date']),
              J.str(e, 'venue'),
              J.str(e, 'club.name'),
              '${J.integer(e, 'participant_count')} registered'
            ]),
            status: student ? reg : J.str(e, 'status')),
        if (J.str(e, 'description') case final String s) Text(s),
        Wrap(children: [
          if (student && reg == null && !past)
            TextButton(
                onPressed: () =>
                    _do('$_acts/events/${e['id']}/register', 'Registered'),
                child: const Text('Register')),
          if (!student) ...[
            TextButton(
                onPressed: () => _people(e, club: false),
                child: const Text('Participants')),
            TextButton(onPressed: () => _event(e), child: const Text('Edit')),
          ],
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = J.map(mine['summary']);
    final canAdd = view == 'clubs'
        ? meta['manager'] == true
        : view == 'events' && meta['staff'] == true;
    return flow(
        'Clubs & Activities',
        [
          Wrap(spacing: Space.s, children: [
            for (final v in ['events', 'clubs', if (student) 'mine'])
              ChoiceChip(
                  label: Text(switch (v) {
                    'events' => 'Activities',
                    'clubs' => 'Clubs',
                    _ => 'My record'
                  }),
                  selected: view == v,
                  onSelected: (_) => setState(() => view = v)),
          ]),
          const SizedBox(height: Space.m),
          if (view == 'events') ...[
            for (final e in events) _eventCard(e),
            if (meta.isNotEmpty && events.isEmpty)
              const EmptyState(title: 'No activities'),
          ],
          if (view == 'clubs') ...[
            for (final c in clubs) _clubCard(c),
            if (meta.isNotEmpty && clubs.isEmpty)
              const EmptyState(title: 'No clubs'),
          ],
          if (view == 'mine') ...[
            Line('Activities attended', '${J.integer(s, 'attended')}'),
            Line('Points', J.str(s, 'points') ?? '0'),
            Line('Activity hours', J.str(s, 'activity_hours') ?? '0'),
            Line('Service hours', J.str(s, 'service_hours') ?? '0'),
            Line('Certificates', '${J.integer(s, 'certificates')}'),
            for (final p in J.list(mine['participations']))
              TCard(
                  child: cardTitle(
                      context,
                      J.str(p, 'event.title') ?? 'Activity',
                      joinText([
                        J.day(J.raw(p, 'event.event_date')),
                        J.str(p, 'position'),
                        J.str(p, 'remarks')
                      ]),
                      status: J.str(p, 'attendance_status'))),
          ],
        ],
        onRefresh: init,
        floating: canAdd
            ? FloatingActionButton.extended(
                onPressed:
                    busy ? null : () => view == 'clubs' ? _club() : _event(),
                icon: const Icon(Icons.add_rounded),
                label: Text(view == 'clubs' ? 'Club' : 'Activity'))
            : null);
  }
}

/// Members of a club, or participants of an activity.
class ActivityPeoplePage extends StatefulWidget {
  final Json row;
  final bool club;
  const ActivityPeoplePage(this.row, {super.key, required this.club});
  @override
  State<ActivityPeoplePage> createState() => _ActivityPeopleState();
}

class _ActivityPeopleState extends FlowState<ActivityPeoplePage> {
  List<Json>? rows;
  String get _path => widget.club
      ? '$_acts/clubs/${widget.row['id']}/members'
      : '$_acts/events/${widget.row['id']}/participants';

  @override
  Future<void> init() async => rows = await fetchRows(
      _path, const {}, [widget.club ? 'members' : 'participants']);

  Future<void> _edit(Json p) async {
    final fields = widget.club
        ? [
            textField('status', 'Status',
                kind: RKind.select(
                    humanChoices(['pending', 'active', 'rejected', 'left']))),
            textField('member_role', 'Role'),
            textField('remarks', 'Remarks', long: true),
          ]
        : [
            textField('registration_status', 'Registration',
                kind: RKind.select(humanChoices(
                    ['registered', 'approved', 'rejected', 'cancelled']))),
            textField('attendance_status', 'Attendance',
                kind: RKind.select(
                    humanChoices(['pending', 'present', 'absent']))),
            textField('position', 'Position or award'),
            textField('points', 'Points', kind: RKind.number),
            textField('activity_hours', 'Activity hours', kind: RKind.number),
            textField('service_hours', 'Service hours', kind: RKind.number),
            textField('certificate_issued', 'Certificate issued',
                kind: RKind.flag),
            textField('remarks', 'Remarks', long: true),
          ];
    if (await openForm(context,
        title: J.str(p, 'student.name') ?? 'Student',
        fields: fields,
        initial: {
          for (final f in fields)
            f.key: f.kind.name == 'bool'
                ? '${J.truthy(p[f.key])}'
                : J.str(p, f.key) ?? ''
        },
        onSubmit: (v, _) => Api.patch('$_path/${p['id']}', {
              for (final e in v.entries)
                if (e.value != null) e.key: e.value
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      J.str(widget.row, 'name|title') ?? '',
      [
        if (rows?.isEmpty ?? false) const EmptyState(title: 'No students yet'),
        for (final p in rows ?? const <Json>[])
          TCard(
              onTap: () => _edit(p),
              child: cardTitle(
                  context,
                  J.str(p, 'student.name') ?? 'Student',
                  joinText([
                    J.str(p, 'student.admission_number'),
                    J.humanize(J.str(p, 'member_role|attendance_status') ?? ''),
                    J.str(p, 'position')
                  ]),
                  status: J.str(p, 'status|registration_status'))),
      ],
      onRefresh: init);
}

// ------------------------------------------------------------ scholarships

const _sch = '/scholarships';

class ScholarshipsPage extends StatefulWidget {
  final String role;
  const ScholarshipsPage(this.role, {super.key});
  @override
  State<ScholarshipsPage> createState() => _ScholarshipsState();
}

class _ScholarshipsState extends FlowState<ScholarshipsPage> {
  late final bool student = _isStudent(widget.role);
  bool showSchemes = false;
  String status = '';
  List<Json> schemes = [];
  List<Json>? apps;

  @override
  Future<void> init() async {
    schemes = await fetchRows('$_sch/schemes', const {}, ['schemes']);
    apps = await fetchRows(
        student ? '$_sch/my-applications' : '$_sch/applications',
        {if (status.isNotEmpty) 'status': status},
        ['applications']);
  }

  Future<void> _apply(Json s) async {
    if (await openForm(context,
        title: 'Apply',
        submit: 'Submit application',
        message: joinText([J.str(s, 'name'), J.str(s, 'instructions')], '\n'),
        fields: [
          textField('annual_income', 'Family income per year',
              kind: RKind.money),
          textField('category', 'Category'),
          textField('last_percentage', 'Last result (%)', kind: RKind.percent),
          textField('requested_amount', 'Amount requested', kind: RKind.money),
          textField('purpose_note', 'Reason', long: true),
        ],
        onSubmit: (v, _) => Api.post(
            '$_sch/applications', {...filled(v), 'scheme_id': s['id']}))) {
      showSchemes = false;
      await run(init);
    }
  }

  Future<void> _open(Json a) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                ScholarshipApplicationPage('${a['id']}', student: student)));
    if (mounted) await run(init);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Scholarships',
      [
        Wrap(spacing: Space.s, children: [
          for (final (v, label) in const [
            (false, 'Applications'),
            (true, 'Schemes')
          ])
            ChoiceChip(
                label: Text(label),
                selected: showSchemes == v,
                onSelected: (_) => setState(() => showSchemes = v)),
        ]),
        const SizedBox(height: Space.m),
        if (showSchemes) ...[
          for (final s in schemes)
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(s, 'name') ?? '',
                        joinText([
                          J.str(s, 'provider_name'),
                          if (J.str(s, 'application_end') != null)
                            'Apply by ${J.day(s['application_end'])}'
                        ]),
                        status: J.str(s, 'status')),
                    if (J.str(s, 'instructions') case final String t) Text(t),
                    if (student)
                      Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                              onPressed: busy ? null : () => _apply(s),
                              child: const Text('Apply'))),
                  ]),
            ),
          if (apps != null && schemes.isEmpty)
            const EmptyState(title: 'No schemes'),
        ] else ...[
          if (!student)
            pick('Status', status, humanChoices(_appStatuses), (v) {
              status = v;
              run(init);
            }),
          for (final a in apps ?? const <Json>[])
            TCard(
                onTap: () => _open(a),
                child: cardTitle(
                    context,
                    student
                        ? J.str(a, 'scheme.name') ?? 'Scholarship'
                        : J.str(a, 'student.name') ?? 'Student',
                    joinText([
                      if (!student) J.str(a, 'scheme.name'),
                      J.str(a, 'academic_year'),
                    ]),
                    status: J.str(a, 'status'))),
          if (apps?.isEmpty ?? false)
            const EmptyState(title: 'No applications'),
        ],
      ],
      onRefresh: init);
}

const _appStatuses = [
  'applied', 'document_verification', 'eligible', 'approved', //
  'sanctioned', 'disbursed', 'rejected', 'cancelled'
];

class ScholarshipApplicationPage extends StatefulWidget {
  final String id;
  final bool student;
  const ScholarshipApplicationPage(this.id, {super.key, required this.student});
  @override
  State<ScholarshipApplicationPage> createState() => _ApplicationState();
}

class _ApplicationState extends FlowState<ScholarshipApplicationPage> {
  Json d = {};
  String get _path => '$_sch/applications/${widget.id}';

  @override
  Future<void> init() async => d = await fetchMap(_path);

  Future<void> _document() async {
    if (await openForm(context,
        title: 'Add Document',
        submit: 'Upload',
        fields: [
          textField('document_type', 'Document name', required: true),
          textField('file', 'File',
              required: true, kind: RKind.file(RAccept.any)),
        ],
        onSubmit: (v, files) => Api.send('POST', '$_path/documents',
                body: filled(v),
                files: [
                  for (final f in files.values) ApiFile('file', f.name, f.bytes)
                ]))) {
      await run(init);
    }
  }

  Future<void> _decide(Json a) async {
    if (await openForm(context,
        title: 'Update Application',
        message: 'This records the decision. Fee benefits are applied on the '
            'web portal.',
        fields: [
          textField('status', 'Status',
              required: true, kind: RKind.select(humanChoices(_appStatuses))),
          textField('approved_amount', 'Approved amount', kind: RKind.money),
          textField('sanctioned_amount', 'Sanctioned amount',
              kind: RKind.money),
          textField('staff_remarks', 'Remarks', long: true),
          textField('rejection_reason', 'Reason, if rejected', long: true),
        ],
        initial: {
          for (final k in const [
            'status', 'approved_amount', 'sanctioned_amount', //
            'staff_remarks', 'rejection_reason'
          ])
            k: J.str(a, k) ?? ''
        },
        onSubmit: (v, _) => Api.patch(_path, v))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = J.map(d['application']);
    final issues = J.map(d['eligibility'])['issues'];
    return flow(
        'Application',
        [
          if (a.isNotEmpty) ...[
            cardTitle(context, J.str(a, 'scheme.name') ?? 'Scholarship',
                joinText([J.str(a, 'student.name'), J.str(a, 'academic_year')]),
                status: J.str(a, 'status')),
            Line('Requested', displayValue(a, 'requested_amount', RKind.money)),
            Line('Approved', displayValue(a, 'approved_amount', RKind.money)),
            Line('Sanctioned',
                displayValue(a, 'sanctioned_amount', RKind.money)),
            Line('Remarks', J.str(a, 'staff_remarks|rejection_reason') ?? ''),
            if (issues is List && issues.isNotEmpty) ...[
              const SectionTitle('Eligibility to check'),
              for (final i in issues) Text('• $i'),
            ],
            Wrap(spacing: Space.s, children: [
              OutlinedButton(
                  onPressed: busy ? null : _document,
                  child: const Text('Add document')),
              if (!widget.student)
                FilledButton(
                    onPressed: busy ? null : () => _decide(a),
                    child: const Text('Update')),
            ]),
            for (final f in J.list(d['documents']))
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.attach_file_rounded),
                  title: Text(J.humanize(J.str(f, 'document_type') ?? 'File')),
                  subtitle: Text(J.str(f, 'original_name') ?? ''),
                  onTap: () => openRemoteDocument(
                      context, '$_path/documents/${f['id']}/download',
                      title: J.str(f, 'original_name') ?? 'Document')),
          ],
        ],
        onRefresh: init);
  }
}

// ------------------------------------------------------------ working days

class WorkingDaysPage extends StatefulWidget {
  const WorkingDaysPage({super.key});
  @override
  State<WorkingDaysPage> createState() => _WorkingDaysState();
}

class _WorkingDaysState extends FlowState<WorkingDaysPage> {
  String year = '${DateTime.now().year}', month = '${DateTime.now().month}';
  Json d = {};

  @override
  Future<void> init() async => d = await fetchMap('/attendance/working-days',
      {'year': year, if (month.isNotEmpty) 'month': month});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().year;
    final rows = J.list(d['rows']);
    return flow(
        'Class Working Days',
        [
          pick('Year', year,
              sameChoices([for (var y = now + 1; y > now - 5; y--) '$y']), (v) {
            year = v.isEmpty ? '$now' : v;
            run(init);
          }, required: true),
          pick('Month (blank for the year)', month, monthChoices, (v) {
            month = v;
            run(init);
          }),
          if (d.isNotEmpty && rows.isEmpty)
            const EmptyState(title: 'No classes'),
          for (final r in rows)
            TCard(
              child: Column(children: [
                cardTitle(
                    context,
                    joinText([J.str(r, 'class_name'), J.str(r, 'section_name')],
                        ' '),
                    '${J.integer(r, 'total_students')} students'),
                Line('Working days', '${J.integer(r, 'working_days')}'),
                Line('Holidays', '${J.integer(r, 'holiday_days')}'),
                Line('Weekly offs', '${J.integer(r, 'weekly_off_days')}'),
                if (J.integer(r, 'preparatory_off_days') > 0)
                  Line('Preparatory offs',
                      '${J.integer(r, 'preparatory_off_days')}'),
              ]),
            ),
        ],
        onRefresh: init);
  }
}
