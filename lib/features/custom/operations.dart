import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/session/session_controller.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_spec.dart';
import '../shell/app_router.dart';
import 'flow.dart';

// ----------------------------------------------------------- command center

class CommandCenterPage extends StatefulWidget {
  const CommandCenterPage({super.key});
  @override
  State<CommandCenterPage> createState() => _CommandState();
}

class _CommandState extends FlowState<CommandCenterPage> {
  String date = todayIso();
  Json d = {};

  static const _groups = {
    'academic': (
      'Academics',
      {
        'exams_today': 'Exams today',
        'upcoming_exam_schedules': 'Upcoming exams',
        'lesson_plans_overdue': 'Lesson plans overdue',
        'assessment_reviews_pending': 'Assessment reviews pending'
      }
    ),
    'transport': (
      'Transport',
      {
        'buses_active': 'Active buses',
        'trips_live': 'Trips live now',
        'trips_completed_today': 'Trips completed today'
      }
    ),
    'operations': (
      'Operations',
      {
        'department_tasks_overdue': 'Department tasks overdue',
        'lost_found_claims_pending': 'Lost & found claims pending'
      }
    ),
    'wellbeing': (
      'Student wellbeing',
      {
        'readiness_concerns': 'Readiness concerns',
        'anecdotal_followups_due': 'Anecdotal follow-ups due',
        'disciplinary_open': 'Open disciplinary cases',
        'health_followups': 'Health follow-ups'
      }
    ),
    'compliance': (
      'Compliance',
      {
        'documents_pending_verification': 'Documents to verify',
        'documents_expiring_30_days': 'Documents expiring in 30 days',
        'official_ack_pending': 'Acknowledgements pending',
        'parent_consent_pending': 'Parent consents pending'
      }
    ),
  };

  @override
  Future<void> init() async => d = await fetchMap(
      '/command-center/summary', {if (date != todayIso()) 'date': date});

  @override
  Widget build(BuildContext context) {
    final role = SessionController.instance.role;
    void Function()? opener(String? route) =>
        route != null && AppRouter.canOpen(route, role)
            ? () => Navigator.pushNamed(context, route)
            : null;
    final alerts = J.list(d['alerts']);
    return flow(
        'Command Center',
        [
          dateField('Date', date, (v) {
            if (v.isEmpty) return;
            date = v;
            run(init);
          }),
          if (d.isNotEmpty) ...[
            TileGrid(children: [
              for (final (label, key, icon) in const [
                (
                  'Students present',
                  'attendance.students.present_of_marked_percent',
                  Icons.groups_rounded
                ),
                (
                  'Student marking',
                  'attendance.students.marking_coverage_percent',
                  Icons.checklist_rounded
                ),
                (
                  'Staff present',
                  'attendance.staff.present_of_marked_percent',
                  Icons.badge_rounded
                ),
              ])
                if (J.number(d, key) case final double n)
                  StatTile(label: label, value: pct(n), icon: icon),
              if (J.number(d, 'headline.actionable_items') case final double n)
                StatTile(
                    label: 'Action items',
                    value: '${n.toInt()}',
                    icon: Icons.inbox_rounded,
                    onTap: opener('/action-inbox')),
            ]),
            SectionTitle('Needs attention (${alerts.length})'),
            if (alerts.isEmpty)
              const EmptyState(
                  icon: Icons.verified_rounded,
                  title: 'All clear',
                  message: 'No alerts for this date.'),
            for (final a in alerts)
              TCard(
                  onTap: opener(J.str(a, 'route')),
                  child: cardTitle(
                      context,
                      joinText([
                        J.str(a, 'title') ?? 'Alert',
                        if (J.integer(a, 'count') > 0) J.str(a, 'count')
                      ]),
                      J.str(a, 'description|detail'),
                      status: J.str(a, 'severity'),
                      tone: switch (J.token(a, 'severity')) {
                        'critical' || 'high' || 'danger' => Tone.danger,
                        'medium' || 'warning' => Tone.warning,
                        _ => Tone.info
                      })),
            for (final g in _groups.entries)
              if (d[g.key] is Map) ...[
                SectionTitle(g.value.$1),
                for (final x in g.value.$2.entries)
                  if (J.str(d, '${g.key}.${x.key}') case final String v)
                    Line(x.value, v),
              ],
            if (J.list(J.raw(d, 'teacher_performance.lowest')).isNotEmpty) ...[
              const SectionTitle('Teachers to support'),
              for (final t in J.list(J.raw(d, 'teacher_performance.lowest')))
                Line(J.str(t, 'teacher_name') ?? 'Teacher',
                    'Score ${J.str(t, 'score') ?? '—'}'),
            ],
            if (J.list(d['calendar_events']).isNotEmpty)
              const SectionTitle('Calendar'),
            for (final e in J.list(d['calendar_events']))
              Line(
                  J.str(e, 'title') ?? 'Event',
                  joinText([
                    J.str(e, 'start_time'),
                    J.humanize(J.str(e, 'type|day_type') ?? '')
                  ])),
            for (final n in d['module_notes'] is List
                ? d['module_notes'] as List
                : const [])
              Text(n is Map ? '${n['message'] ?? n['note'] ?? ''}' : '$n',
                  style: context.text.bodySmall),
          ],
        ],
        onRefresh: init);
  }
}

// ---------------------------------------------- transport attendance report

class TransportAttendanceReportPage extends StatefulWidget {
  const TransportAttendanceReportPage({super.key});
  @override
  State<TransportAttendanceReportPage> createState() => _TransportRepState();
}

final _trips = plainChoices(['pickup', 'drop']);

class _TransportRepState extends FlowState<TransportAttendanceReportPage> {
  String from = todayIso(), to = todayIso(), trip = '', q = '';
  List<Json>? rows;

  Map<String, String> get _query => {
        'from': from.compareTo(to) <= 0 ? from : to,
        'to': from.compareTo(to) <= 0 ? to : from,
        if (trip.isNotEmpty) 'trip_type': trip
      };

  @override
  Future<void> init() async =>
      rows = await fetchRows('/transport-attendance/bus-summary-all', _query);

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows ?? const <Json>[])
        if (q.isEmpty ||
            '${J.str(r, 'bus.bus_no')} ${J.str(r, 'bus.reg_no')} ${J.str(r, 'bus.driver.name')} ${J.str(r, 'bus.conductor.name')}'
                .toLowerCase()
                .contains(q))
          r
    ];
    int sum(String k) => shown.fold(0, (a, r) => a + J.integer(r, k));
    return flow(
        'Transport Attendance Report',
        [
          for (final (label, value, set) in [
            ('From', from, (String v) => from = v),
            ('To', to, (String v) => to = v)
          ])
            dateField(label, value, (v) {
              if (v.isEmpty) return;
              set(v);
              run(init);
            }),
          pick('Trip', trip, _trips, (v) {
            trip = v;
            run(init);
          }),
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Bus, registration or driver',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          const SizedBox(height: Space.m),
          TileGrid(children: [
            StatTile(
                label: 'Present',
                value: '${sum('present_count')}',
                icon: Icons.check_circle_rounded),
            StatTile(
                label: 'Absent',
                value: '${sum('absent_count')}',
                icon: Icons.cancel_rounded),
            StatTile(
                label: 'Leave',
                value: '${sum('leave_count')}',
                icon: Icons.event_busy_rounded),
          ]),
          const SectionTitle('Buses'),
          if (rows != null && shown.isEmpty)
            const EmptyState(title: 'No transport attendance for these dates'),
          for (final r in shown)
            TCard(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _BusAttendance({
                          ..._query,
                          'bus_id': '${r['bus_id']}',
                          if (J.str(r, 'trip_type') case final String t)
                            'trip_type': t
                        }, J.str(r, 'bus.bus_no') ?? 'Bus'))),
                child: cardTitle(
                    context,
                    J.str(r, 'bus.bus_no') ?? 'Bus ${r['bus_id']}',
                    joinText([
                      'Driver ${J.str(r, 'bus.driver.name|bus.driver.username') ?? '—'}',
                      'present ${J.integer(r, 'present_count')}',
                      'absent ${J.integer(r, 'absent_count')}',
                      'leave ${J.integer(r, 'leave_count')}'
                    ]),
                    status: J.str(r, 'trip_type'),
                    tone: Tone.info)),
        ],
        onRefresh: init);
  }
}

class _BusAttendance extends StatelessWidget {
  final Map<String, String> query;
  final String title;
  const _BusAttendance(this.query, this.title);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: AsyncView<List<Json>>(
          errorText: friendlyError,
          load: () => fetchRows('/transport-attendance/bus-summary', query),
          builder: (context, rows, _) => ListView.builder(
            padding: const EdgeInsets.all(Space.gutter),
            itemCount: rows.isEmpty ? 1 : rows.length,
            itemBuilder: (context, i) => rows.isEmpty
                ? const EmptyState(title: 'No students marked')
                : TCard(
                    child: cardTitle(
                        context,
                        J.str(rows[i], 'student.name') ?? 'Student',
                        joinText([
                          J.str(rows[i], 'student.admission_number'),
                          J.str(rows[i], 'student.Class.class_name'),
                          J.str(rows[i], 'student.Section.section_name'),
                          J.day(rows[i]['attendance_date'], fallback: ''),
                          if (J.str(rows[i], 'markedBy.name')
                              case final String by)
                            'by $by'
                        ]),
                        status: J.str(rows[i], 'status'))),
          ),
        ),
      );
}

// ----------------------------------------------- transport live operations

class TransportLiveOpsPage extends StatefulWidget {
  const TransportLiveOpsPage({super.key});
  @override
  State<TransportLiveOpsPage> createState() => _LiveOpsState();
}

class _LiveOpsState extends FlowState<TransportLiveOpsPage> {
  static final _reasons = [
    RChoice('BUS_BREAKDOWN', 'Bus breakdown'),
    RChoice('MAINTENANCE', 'Maintenance'),
    RChoice('DRIVER_UNAVAILABLE', 'Driver unavailable'),
    RChoice('OFFICIAL_DUTY', 'Official duty'),
    RChoice('EMERGENCY', 'Emergency'),
    RChoice('OTHER', 'Other')
  ];
  static final _alertTypes = [
    RChoice('FOG', 'Fog'),
    RChoice('HEAVY_RAIN', 'Heavy rain'),
    RChoice('TRAFFIC', 'Heavy traffic'),
    RChoice('ROAD_BLOCK', 'Road block / diversion'),
    RChoice('BREAKDOWN', 'Bus breakdown'),
    RChoice('DELAY', 'Unexpected delay'),
    RChoice('OTHER', 'Other')
  ];
  String date = todayIso();
  List<Json> buses = [], staff = [], overrides = [], alerts = [];
  bool loaded = false;

  @override
  Future<void> init() async {
    final r = await Future.wait([
      fetchRows('/buses'),
      fetchRows('/transport-staff', const {}, ['staff', 'data']),
      fetchRows('/transport-live-ops/overrides', {'date': date}),
      fetchRows('/transport-live-ops/alerts', {'date': date}),
    ]);
    buses = [
      for (final b in r[0])
        if (b['active'] != false) b
    ];
    staff = r[1];
    overrides = r[2];
    alerts = r[3];
    loaded = true;
  }

  List<RChoice> _people(String type) => [
        for (final s in staff)
          if (J.token(s, 'staff_type') == type &&
              const {'', 'active'}.contains(J.token(s, 'status')))
            RChoice('${s['user_id']}',
                J.str(s, 'user.name|user.username') ?? 'Staff')
      ];

  Future<void> _override() async {
    final b = choicesFrom(buses, 'bus_no');
    if (await openForm(context,
        title: 'Temporary Arrangement',
        fields: [
          textField('trip_type', 'Trip',
              required: true,
              kind: RKind.select([RChoice('both', 'Both'), ..._trips])),
          textField('original_bus_id', 'Original bus',
              required: true, kind: RKind.select(b)),
          textField('replacement_bus_id', 'Replacement bus',
              kind: RKind.select(b)),
          textField('replacement_driver_user_id', 'Replacement driver',
              kind: RKind.select(_people('driver'))),
          textField('replacement_conductor_user_id', 'Replacement conductor',
              kind: RKind.select(_people('conductor'))),
          textField('reason_type', 'Reason',
              required: true, kind: RKind.select(_reasons)),
          textField('reason_note', 'Note', long: true),
          textField('notify_students', 'Notify students and parents',
              kind: RKind.flag),
        ],
        initial: const {
          'trip_type': 'both',
          'reason_type': 'BUS_BREAKDOWN',
          'notify_students': 'true'
        },
        onSubmit: (v, _) => Api.post('/transport-live-ops/overrides', {
              'replacement_bus_id': '',
              'replacement_driver_user_id': '',
              'replacement_conductor_user_id': '',
              'reason_note': '',
              ...v,
              'notify_students': v['notify_students'] == 'true',
              'override_date': date
            }))) {
      await run(init);
    }
  }

  Future<void> _alert() async {
    if (await openForm(context,
        title: 'Send Alert',
        submit: 'Send',
        message:
            'Students and parents of this bus receive a notification immediately.',
        fields: [
          textField('bus_id', 'Bus',
              required: true, kind: RKind.select(choicesFrom(buses, 'bus_no'))),
          textField('trip_type', 'Trip',
              required: true, kind: RKind.select(_trips)),
          textField('alert_type', 'Alert',
              required: true, kind: RKind.select(_alertTypes)),
          textField('delay_minutes', 'Delay in minutes', kind: RKind.number),
          textField('message', 'Message', long: true),
        ],
        initial: const {'trip_type': 'pickup'},
        onSubmit: (v, _) => Api.post('/transport-live-ops/alerts', {
              'message': '',
              ...v,
              'delay_minutes': int.tryParse(v['delay_minutes'] ?? ''),
              'alert_date': date
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Transport Live Operations',
      [
        dateField('Date', date, (v) {
          if (v.isEmpty) return;
          date = v;
          run(init);
        }),
        SectionTitle('Temporary arrangements',
            action: 'Add', onAction: busy ? null : _override),
        if (loaded && overrides.isEmpty) const Text('None for this date.'),
        for (final o in overrides)
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      joinText([
                        _bus(o['original_bus_id'], o['original_bus']),
                        if (o['replacement_bus_id'] != null)
                          _bus(o['replacement_bus_id'], o['replacement_bus'])
                      ], ' → '),
                      joinText([
                        J.humanize(J.str(o, 'trip_type') ?? ''),
                        J.humanize(
                            (J.str(o, 'reason_type') ?? '').toLowerCase()),
                        J.str(o, 'reason_note'),
                        J.str(o, 'replacement_driver.name')
                      ]),
                      status: J.str(o, 'status')),
                  if (J.token(o, 'status') == 'active')
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                            onPressed: () async {
                              if (await confirm(context,
                                  title: 'Cancel this arrangement?',
                                  action: 'Cancel arrangement',
                                  destructive: true)) {
                                await run(() async {
                                  await Api.patch(
                                      '/transport-live-ops/overrides/${o['id']}/cancel',
                                      {});
                                  await init();
                                }, done: 'Arrangement cancelled');
                              }
                            },
                            child: const Text('Cancel arrangement'))),
                ]),
          ),
        SectionTitle('Alerts', action: 'Send', onAction: busy ? null : _alert),
        if (loaded && alerts.isEmpty) const Text('None sent for this date.'),
        for (final a in alerts)
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      '${_bus(a['bus_id'], a['bus'])} · ${J.humanize((J.str(a, 'alert_type') ?? '').toLowerCase())}',
                      joinText([
                        J.humanize(J.str(a, 'trip_type') ?? ''),
                        if (J.integer(a, 'delay_minutes') > 0)
                          '${J.integer(a, 'delay_minutes')} min delay',
                        J.str(a, 'message')
                      ]),
                      status: J.str(a, 'status')),
                  if (J.token(a, 'status') != 'resolved')
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                            onPressed: () => run(() async {
                                  await Api.patch(
                                      '/transport-live-ops/alerts/${a['id']}/resolve',
                                      {});
                                  await init();
                                },
                                    done:
                                        'Families told the bus is on schedule'),
                            child: const Text('Back on schedule'))),
                ]),
          ),
      ],
      onRefresh: init);

  String _bus(dynamic id, dynamic row) =>
      J.str(J.map(row), 'bus_no') ??
      J.str(buses.where((b) => '${b['id']}' == '$id').firstOrNull ?? {},
          'bus_no') ??
      'Bus $id';
}

// --------------------------------------------------------- parent consents

class ParentConsentsPage extends StatefulWidget {
  const ParentConsentsPage({super.key});
  @override
  State<ParentConsentsPage> createState() => _ConsentsState();
}

class _ConsentsState extends FlowState<ParentConsentsPage> {
  String status = '';
  List<Json>? rows;
  Json summary = {};

  @override
  Future<void> init() async {
    final d = await fetchMap(
        '/parent-consents/requests', {if (status.isNotEmpty) 'status': status});
    rows = J.list(d['requests']);
    summary = J.map(d['summary']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Parent Consents',
      [
        TileGrid(children: [
          for (final (k, label, icon) in const [
            ('requests', 'Requests', Icons.description_rounded),
            ('recipients', 'Recipients', Icons.groups_rounded),
            ('complete', 'Complete', Icons.verified_rounded),
            ('scan_review', 'Scans to verify', Icons.document_scanner_rounded)
          ])
            if (J.str(summary, k) case final String v)
              StatTile(label: label, value: v, icon: icon)
        ]),
        const SizedBox(height: Space.l),
        pick('Status', status, plainChoices(['draft', 'issued', 'closed']),
            (v) {
          status = v;
          run(init);
        }),
        if (rows?.isEmpty ?? false)
          const EmptyState(
              title: 'No consent requests',
              message:
                  'Create a consent or acknowledgement request for parents.'),
        for (final r in rows ?? const <Json>[])
          TCard(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _ConsentDetail('${r['id']}')));
                await run(init);
              },
              child: cardTitle(
                  context,
                  J.str(r, 'title') ?? 'Request',
                  joinText([
                    J.str(r, 'category'),
                    J.day(r['issue_date'], fallback: ''),
                    if (r['due_date'] != null) 'due ${J.day(r['due_date'])}'
                  ]),
                  status: J.str(r, 'status'))),
      ],
      onRefresh: init,
      floating: FloatingActionButton.extended(
          onPressed: () async {
            final ok = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const _ConsentEditor()));
            if (ok == true) await run(init);
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('New request')));
}

class _ConsentDetail extends StatefulWidget {
  final String id;
  const _ConsentDetail(this.id);
  @override
  State<_ConsentDetail> createState() => _ConsentDetailState();
}

class _ConsentDetailState extends FlowState<_ConsentDetail> {
  Json d = {};
  String get _base => '/parent-consents';

  @override
  Future<void> init() async {
    final r = await fetchMap('$_base/requests/${widget.id}');
    d = r['request'] is Map ? J.map(r['request']) : r;
    d['summary'] ??= r['summary'];
  }

  Future<void> _act(String method, String path, String done,
          [Json body = const {}]) =>
      run(() async {
        await Api.send(method, '$_base/$path', body: body);
        await init();
      }, done: done);

  @override
  Widget build(BuildContext context) {
    final status = J.token(d, 'status');
    return flow(
        J.str(d, 'title') ?? 'Consent Request',
        [
          if (d.isNotEmpty) ...[
            cardTitle(
                context, J.str(d, 'subject') ?? '', J.str(d, 'description'),
                status: status),
            Line('Complete',
                '${J.integer(d, 'summary.complete')} of ${J.integer(d, 'summary.total')}'),
            Line('Category', J.str(d, 'category') ?? ''),
            Line('Response', J.humanize(J.str(d, 'response_mode') ?? '')),
            Line('Due', J.day(d['due_date'])),
            Wrap(spacing: Space.s, children: [
              if (status == 'draft')
                FilledButton(
                    onPressed: () async {
                      if (await confirm(context,
                          title: 'Issue to parents?',
                          message: 'They are notified immediately.',
                          action: 'Issue')) {
                        await _act('PATCH', 'requests/${widget.id}/issue',
                            'Issued to parents');
                      }
                    },
                    child: const Text('Issue')),
              if (status == 'issued') ...[
                OutlinedButton(
                    onPressed: () => _act('POST',
                        'requests/${widget.id}/remind', 'Reminder sent'),
                    child: const Text('Send reminder')),
                OutlinedButton(
                    onPressed: () async {
                      if (await confirm(context,
                          title: 'Close this request?',
                          message: 'Parents can no longer respond.',
                          action: 'Close',
                          destructive: true)) {
                        await _act('PATCH', 'requests/${widget.id}/close',
                            'Request closed');
                      }
                    },
                    child: const Text('Close')),
              ],
            ]),
            const SectionTitle('Recipients'),
          ],
          for (final r in J.list(d['recipients']))
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(r, 'student.name') ?? 'Student',
                        joinText([
                          J.str(r, 'student.admission_number'),
                          J.str(r, 'student.Class.class_name'),
                          J.str(r, 'student.Section.section_name'),
                          if (J.str(r, 'digital_response') case final String x)
                            J.humanize(x),
                          if (J.str(r, 'scan_status') case final String x)
                            'scan ${J.humanize(x).toLowerCase()}'
                        ]),
                        status: J.str(r, 'overall_status')),
                    Wrap(children: [
                      TextButton(
                          onPressed: () => openRemoteDocument(
                              context, '$_base/recipients/${r['id']}/form',
                              title: 'Consent form'),
                          child: const Text('Form')),
                      if (r['signed_scan_file_path'] != null)
                        TextButton(
                            onPressed: () => openRemoteDocument(context,
                                '$_base/recipients/${r['id']}/signed-scan',
                                title: 'Signed consent',
                                fallbackExtension: 'jpg'),
                            child: const Text('Signed scan')),
                      if (J.token(r, 'scan_status') == 'submitted') ...[
                        TextButton(
                            onPressed: () => _act(
                                'PATCH',
                                'recipients/${r['id']}/verify-scan',
                                'Scan verified'),
                            child: const Text('Verify')),
                        TextButton(
                            onPressed: () async {
                              if (await openForm(context,
                                  title: 'Reject Scan',
                                  message:
                                      'The parent is asked to upload it again.',
                                  submit: 'Reject',
                                  destructive: true,
                                  fields: [
                                    textField('reason', 'Reason',
                                        required: true, long: true)
                                  ],
                                  onSubmit: (v, _) => Api.patch(
                                      '$_base/recipients/${r['id']}/reject-scan',
                                      v))) {
                                await run(init);
                              }
                            },
                            child: const Text('Reject')),
                      ],
                    ]),
                  ]),
            ),
        ],
        onRefresh: init);
  }
}

class _ConsentEditor extends StatefulWidget {
  const _ConsentEditor();
  @override
  State<_ConsentEditor> createState() => _ConsentEditorState();
}

class _ConsentEditorState extends FlowState<_ConsentEditor> {
  List<Json> classes = [], sections = [], students = [];
  String cls = '', section = '';
  final selected = <String>{};

  @override
  Future<void> init() async {
    final d = await fetchMap('/parent-consents/catalog');
    final c = d['catalog'] is Map ? J.map(d['catalog']) : d;
    classes = J.list(c['classes']);
    sections = J.list(c['sections']);
  }

  Future<void> _load() async {
    selected.clear();
    students = cls.isEmpty
        ? []
        : await fetchRows(
            '/parent-consents/students',
            {'class_id': cls, if (section.isNotEmpty) 'section_id': section},
            ['students']);
  }

  Future<void> _next() async {
    final ok = await openForm(context,
        title: 'Consent Details',
        message: '${selected.length} students selected.',
        fields: [
          textField('title', 'Title', required: true),
          textField('category', 'Category',
              required: true,
              kind: RKind.select(sameChoices([
                'Trip / Excursion',
                'Medical',
                'Activity / Event',
                'Photo / Media',
                'Counselling',
                'Undertaking / Declaration',
                'Academic',
                'General'
              ]))),
          textField('subject', 'Subject'),
          textField('description', 'Details', long: true),
          textField('acknowledgement_text', 'Acknowledgement text', long: true),
          textField('issue_date', 'Issue date',
              required: true, kind: RKind.date),
          textField('due_date', 'Due date', kind: RKind.date),
          textField('response_mode', 'Response',
              required: true,
              kind: RKind.select([
                RChoice('digital', 'Digital consent'),
                RChoice('signed_scan', 'Signed paper, scanned'),
                RChoice('digital_or_scan', 'Digital or signed scan'),
                RChoice('digital_and_scan', 'Digital and signed scan')
              ])),
          textField('allow_decline', 'Allow parents to decline',
              kind: RKind.flag),
          textField('confidential', 'Confidential', kind: RKind.flag),
          textField('form_file', 'Consent form (optional)',
              kind: RKind.file(RAccept.document)),
          textField('issue_now', 'Issue to parents now', kind: RKind.flag),
        ],
        initial: {
          'issue_date': todayIso(),
          'response_mode': 'digital',
          'category': 'General',
          'allow_decline': 'true'
        },
        onSubmit: (v, files) =>
            Api.send('POST', '/parent-consents/requests', body: {
              for (final e in v.entries)
                if (e.value.isNotEmpty && e.key != 'form_file') e.key: e.value,
              for (final k in ['allow_decline', 'confidential', 'issue_now'])
                k: v[k] == 'true' ? 'true' : 'false',
              'class_id': cls,
              if (section.isNotEmpty) 'section_id': section,
              'student_ids': selected.map(idOf).toList(),
            }, files: [
              for (final f in files.values)
                ApiFile('form_file', f.name, f.bytes)
            ]));
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Choose Students',
      [
        pick('Class', cls, choicesFrom(classes, 'class_name'), (v) {
          cls = v;
          section = '';
          run(_load);
        }, required: true),
        pick(
            'Section',
            section,
            choicesFrom([
              for (final s in sections)
                if (s['class_id'] == null || '${s['class_id']}' == cls) s
            ], 'section_name'), (v) {
          section = v;
          run(_load);
        }),
        if (students.isNotEmpty)
          CheckboxListTile(
              title: Text('Select all ${students.length}'),
              value: selected.length == students.length,
              onChanged: (on) => setState(() => on!
                  ? selected.addAll(students.map((s) => '${s['id']}'))
                  : selected.clear())),
        for (final s in students)
          CheckboxListTile(
              title: Text(J.str(s, 'name') ?? 'Student'),
              subtitle: Text(J.str(s, 'admission_number') ?? ''),
              value: selected.contains('${s['id']}'),
              onChanged: (on) => setState(() => on!
                  ? selected.add('${s['id']}')
                  : selected.remove('${s['id']}'))),
      ],
      bottom: selected.isEmpty
          ? null
          : go('Next (${selected.length} students)', _next,
              icon: Icons.arrow_forward_rounded));
}

// --------------------------------------------------------- substitutions

class SubstitutionListPage extends StatefulWidget {
  const SubstitutionListPage({super.key});
  @override
  State<SubstitutionListPage> createState() => _SubsState();
}

class _SubsState extends FlowState<SubstitutionListPage> {
  String date = todayIso();
  bool all = false;
  List<Json>? rows;

  @override
  Future<void> init() async => rows = await fetchRows(
      '/substitutions', const {}, ['data', 'substitutions', 'rows']);

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows ?? const <Json>[])
        if (all || (J.str(r, 'date') ?? '').startsWith(date)) r
    ];
    return flow(
        'Substitution Listing',
        [
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('All dates'),
              value: all,
              onChanged: (v) => setState(() => all = v)),
          if (!all) dateField('Date', date, (v) => date = v.isEmpty ? date : v),
          if (rows != null && shown.isEmpty)
            const EmptyState(title: 'No substitutions arranged'),
          for (final r in shown)
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        '${J.str(r, 'OriginalTeacher.name|originalTeacher.name|OriginalEmployee.name') ?? '—'} → ${J.str(r, 'Teacher.name|CoveringTeacher.name|CoveringEmployee.name|teacher.name') ?? '—'}',
                        joinText([
                          J.day(r['date'], fallback: ''),
                          J.str(r, 'Period.period_name|period.period_name'),
                          J.str(r, 'Class.class_name|class.class_name'),
                          J.str(r, 'Section.section_name|section.section_name'),
                          J.str(r, 'Subject.name|subject.name')
                        ])),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                          onPressed: () async {
                            if (await confirm(context,
                                title: 'Remove this substitution?',
                                action: 'Remove',
                                destructive: true)) {
                              await run(() async {
                                await Api.delete('/substitutions/${r['id']}');
                                await init();
                              }, done: 'Substitution removed');
                            }
                          },
                          child: const Text('Remove')),
                    ),
                  ]),
            ),
        ],
        onRefresh: init,
        actions: [
          IconButton(
              tooltip: 'PDF for this date',
              onPressed: all
                  ? null
                  : () => openRemoteDocument(
                      context, '/substitutions/by-date/pdf',
                      query: {'date': date}, title: 'Substitutions $date'),
              icon: const Icon(Icons.picture_as_pdf_rounded))
        ]);
  }
}
