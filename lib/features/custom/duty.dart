import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

const _base = '/exam-seating';

/// One invigilation duty on the day: check in and out, instructions, letter,
/// incidents, and asking for a replacement or an exchange.
class DutyDetailPage extends StatefulWidget {
  final String id;
  const DutyDetailPage(this.id, {super.key});
  @override
  State<DutyDetailPage> createState() => _DutyState();
}

class _DutyState extends FlowState<DutyDetailPage> {
  Json d = {};
  String get _path => '$_base/invigilator/duties/${widget.id}';

  @override
  Future<void> init() async => d = await fetchMap('$_path/details');

  Future<void> _check(bool out) => run(() async {
        final r = J.map(await Api.post('$_path/check-${out ? 'out' : 'in'}'));
        await init();
        final late = J.integer(r, 'late_minutes');
        if (late > 0 && mounted) {
          toast(context, 'Checked in $late minutes after reporting time.');
        }
      }, done: out ? 'Duty completed' : 'Checked in');

  Future<void> _incident() async {
    if (await openForm(context,
        title: 'Report Incident',
        submit: 'Report',
        fields: [
          textField('incident_type', 'Type',
              required: true,
              kind: RKind.select([
                for (final t in const [
                  'unfair_means', 'impersonation', 'disturbance', 'medical', //
                  'question_paper', 'material', 'other'
                ])
                  RChoice(t, J.humanize(t))
              ])),
          textField('description', 'What happened', required: true, long: true),
          textField('immediate_action', 'Action taken', long: true),
        ],
        onSubmit: (v, _) => Api.post('$_path/incidents', v))) {
      if (mounted) toast(context, 'Incident reported to the Exam Head');
    }
  }

  Future<void> _request(bool exchange) async {
    var options = <Json>[];
    if (exchange &&
        !await run(() async => options = await fetchRows(
            '$_path/exchange-options', const {}, ['options']))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: exchange ? 'Exchange Duty' : 'Ask for a Replacement',
        submit: 'Send request',
        message: 'The Exam Head decides. Until then this duty stays yours.',
        fields: [
          if (exchange)
            textField('target_assignment_id', 'Exchange with',
                required: true,
                kind: RKind.select([
                  for (final o in options)
                    RChoice(
                        '${o['assignment_id']}',
                        joinText([
                          J.str(o, 'name'),
                          J.day(o['exam_date']),
                          J.str(o, 'start_time'),
                          J.str(o, 'room')
                        ]))
                ])),
          textField('reason', 'Reason', required: true, long: true),
        ],
        onSubmit: (v, _) => Api.post('$_path/requests', {
              'request_type': exchange ? 'exchange' : 'replacement',
              'reason': v['reason'],
              if (exchange)
                'target_assignment_id': idOf(v['target_assignment_id'])
            }))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) {
    final duty = J.map(d['duty']);
    final inAt = duty['check_in_at'], outAt = duty['check_out_at'];
    final open = J
        .list(d['requests'])
        .any((r) => J.token(r, 'status').startsWith('pending'));
    return flow(
        'Invigilation Duty',
        [
          if (duty.isNotEmpty) ...[
            cardTitle(
                context,
                J.str(duty, 'plan.name') ?? 'Examination duty',
                joinText([
                  J.day(J.raw(duty, 'plan.exam_date')),
                  J.str(duty, 'planRoom.room.name|planRoom.room.room_code')
                ]),
                status: J.str(duty, 'status')),
            Line('Report by', J.str(d, 'reporting_time') ?? ''),
            Line('Exam starts', J.str(duty, 'plan.start_time') ?? ''),
            if (inAt != null) Line('Checked in', J.dayTime(inAt)),
            if (outAt != null) Line('Checked out', J.dayTime(outAt)),
            if (J.str(d, 'instructions') case final String s) ...[
              const SectionTitle('Instructions'),
              Text(s),
            ],
            if (J.list(d['co_invigilators']).isNotEmpty)
              const SectionTitle('In the same room'),
            for (final p in J.list(d['co_invigilators']))
              Line(J.str(p, 'name') ?? '', J.str(p, 'designation') ?? ''),
            if (J.list(d['officers']).isNotEmpty)
              const SectionTitle('Exam officers'),
            for (final p in J.list(d['officers']))
              Line(J.str(p, 'name') ?? '', J.humanize(J.str(p, 'role') ?? '')),
            if (J.list(d['requests']).isNotEmpty)
              const SectionTitle('My requests'),
            for (final r in J.list(d['requests']))
              TCard(
                  child: cardTitle(
                      context,
                      J.humanize(J.str(r, 'request_type') ?? 'Request'),
                      joinText([
                        J.str(r, 'target.name'),
                        J.str(r, 'reason'),
                        J.str(r, 'decision_remarks')
                      ]),
                      status: J.str(r, 'status'))),
            const SizedBox(height: Space.l),
            Wrap(spacing: Space.s, runSpacing: Space.s, children: [
              OutlinedButton.icon(
                  onPressed: () => openRemoteDocument(context, '$_path/letter',
                      title: 'Duty letter ${widget.id}'),
                  icon: const Icon(Icons.description_rounded),
                  label: const Text('Duty letter')),
              OutlinedButton.icon(
                  onPressed: busy ? null : _incident,
                  icon: const Icon(Icons.report_rounded),
                  label: const Text('Report incident')),
              if (inAt == null && !open) ...[
                OutlinedButton(
                    onPressed: busy ? null : () => _request(false),
                    child: const Text('Ask for replacement')),
                OutlinedButton(
                    onPressed: busy ? null : () => _request(true),
                    child: const Text('Exchange duty')),
              ],
            ]),
          ],
        ],
        onRefresh: init,
        bottom: duty.isEmpty ||
                outAt != null ||
                J.token(duty, 'status') == 'declined'
            ? null
            : go(inAt == null ? 'Check in' : 'Check out and finish',
                () => _check(inAt != null),
                icon:
                    inAt == null ? Icons.login_rounded : Icons.logout_rounded));
  }
}

/// Exchange requests from colleagues, and my own open ones.
class DutyRequestsPage extends StatefulWidget {
  const DutyRequestsPage({super.key});
  @override
  State<DutyRequestsPage> createState() => _DutyRequestsState();
}

class _DutyRequestsState extends FlowState<DutyRequestsPage> {
  String me = '';
  List<Json>? rows;

  @override
  Future<void> init() async {
    final d = await fetchMap('$_base/duty-requests', {'mine': 'true'});
    me = '${d['me'] ?? ''}';
    rows = J.list(d['requests']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Duty Requests',
      [
        if (rows?.isEmpty ?? false) const EmptyState(title: 'No requests'),
        for (final r in rows ?? const <Json>[])
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      joinText([
                        J.humanize(J.str(r, 'request_type') ?? ''),
                        J.str(r, 'requester.name')
                      ]),
                      joinText([
                        J.str(r, 'target.name'),
                        J.str(r, 'reason'),
                        J.str(r, 'decision_remarks')
                      ]),
                      status: J.str(r, 'status')),
                  Wrap(children: [
                    for (final (action, label) in [
                      if ('${r['target_employee_id']}' == me &&
                          J.token(r, 'status') ==
                              'pending_colleague') ...const [
                        ('agree', 'Agree'),
                        ('refuse', 'Refuse')
                      ],
                      if ('${r['requester_employee_id']}' == me &&
                          J.token(r, 'status').startsWith('pending'))
                        ('cancel', 'Cancel request'),
                    ])
                      TextButton(
                          onPressed: () => run(() async {
                                await Api.post(
                                    '$_base/duty-requests/${r['id']}/respond',
                                    {'action': action});
                                await init();
                              }, done: 'Saved'),
                          child: Text(label)),
                  ]),
                ]),
          ),
      ],
      onRefresh: init);
}
