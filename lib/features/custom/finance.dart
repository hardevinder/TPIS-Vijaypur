import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/catalog/catalog_masters.dart' as m;
import '../resources/resource_api.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

class BulkPromotionPage extends StatefulWidget {
  const BulkPromotionPage({super.key});
  @override
  State<BulkPromotionPage> createState() => _BulkPromotionState();
}

class _BulkPromotionState extends FlowState<BulkPromotionPage> {
  List<RChoice> sessions = [], classes = [], sections = [];
  final v = <String, String>{};
  List<Json>? rows;
  Set<String> selected = {};

  @override
  Future<void> init() async {
    final r = await Future.wait([
      ResourceApi.options(m.sessions),
      ResourceApi.options(m.classes),
      ResourceApi.options(m.sections),
    ]);
    sessions = r[0];
    classes = r[1];
    sections = r[2];
  }

  static const _keys = [
    'from_session_id', 'from_class_id', 'from_section_id', //
    'to_session_id', 'to_class_id', 'to_section_id'
  ];
  bool get _ready => _keys.every((k) => (v[k] ?? '').isNotEmpty);
  Json get _body => {for (final k in _keys) k: idOf(v[k])};

  Future<void> _preview() async {
    rows = J.rows(await Api.post('/students/bulk-promotion/preview', _body),
        const ['students', 'data', 'records', 'preview']);
    selected = {for (final r in rows!) '${r['id']}'};
  }

  Future<void> _execute() async {
    if (!await confirm(context,
        title: 'Promote ${selected.length} students?',
        message: 'Their class, section and session will be changed.',
        action: 'Promote',
        destructive: true)) {
      return;
    }
    await run(() async {
      await Api.post('/students/bulk-promotion/execute',
          {..._body, 'student_ids': selected.map(idOf).toList()});
      rows = null;
      selected = {};
    }, done: 'Students promoted');
  }

  List<Widget> _side(String p) => [
        for (final (k, label, options) in [
          ('session', 'Session', sessions),
          ('class', 'Class', classes),
          ('section', 'Section', sections)
        ])
          pick(label, v['${p}_${k}_id'] ?? '', options, (x) {
            v['${p}_${k}_id'] = x;
            rows = null;
          }, required: true)
      ];

  @override
  Widget build(BuildContext context) => flow(
      'Bulk Promotion',
      [
        const SectionTitle('From'),
        ..._side('from'),
        const SectionTitle('To'),
        ..._side('to'),
        go('Preview students', _ready ? () => run(_preview) : null),
        if (rows != null) ...[
          SectionTitle('${selected.length} of ${rows!.length} selected'),
          if (rows!.isEmpty)
            const EmptyState(title: 'No students in the current class'),
          for (final r in rows!)
            CheckboxListTile(
                value: selected.contains('${r['id']}'),
                title: Text(J.str(r, 'name') ?? 'Student'),
                subtitle: Text([
                  J.str(r, 'admission_number'),
                  J.str(r, 'father_name')
                ].whereType<String>().join(' · ')),
                onChanged: (on) => setState(() => on!
                    ? selected.add('${r['id']}')
                    : selected.remove('${r['id']}'))),
        ],
      ],
      bottom: rows == null || selected.isEmpty
          ? null
          : go('Promote ${selected.length} students', _execute,
              icon: Icons.moving_rounded));
}

class BulkConcessionPage extends StatefulWidget {
  const BulkConcessionPage({super.key});
  @override
  State<BulkConcessionPage> createState() => _BulkConcessionState();
}

class _BulkConcessionState extends FlowState<BulkConcessionPage> {
  static const _none = '__none__';
  List<RChoice> sessions = [], classes = [], sections = [], concessions = [];
  String session = '', cls = '', section = '', current = '', apply = '';
  String q = '';
  List<Json>? students;
  Set<String> selected = {};

  @override
  Future<void> init() async {
    final r = await Future.wait([
      fetchRows('/sessions'),
      fetchRows('/concessions', const {}, ['data', 'concessions']),
    ]);
    session = activeSession(r[0]);
    sessions = choicesFrom(r[0], 'name');
    concessions = [
      for (final c in r[1])
        RChoice(
            '${c['id']}',
            [
              J.str(c, 'concession_name|name') ?? 'Concession',
              if (J.str(c, 'concession_percentage') case final String p) '($p%)'
            ].join(' '))
    ];
    final o = await Future.wait(
        [ResourceApi.options(m.classes), ResourceApi.options(m.sections)]);
    classes = o[0];
    sections = o[1];
  }

  Future<void> _load() async {
    students = await fetchRows('/students', const {}, ['data', 'students']);
    selected = {};
  }

  List<Json> get _visible => [
        for (final s in students ?? const <Json>[])
          if ((session.isEmpty || J.str(s, 'session_id') == session) &&
              J.str(s, 'class_id') == cls &&
              (section.isEmpty || J.str(s, 'section_id') == section) &&
              _matches(J.str(s, 'concession_id')) &&
              (q.isEmpty ||
                  '${s['name']} ${s['admission_number']} ${s['father_name']}'
                      .toLowerCase()
                      .contains(q)))
            s
      ];

  bool _matches(String? id) => switch (current) {
        '' => true,
        _none => id == null || id == '0',
        _ => id == current
      };

  String _name(String? id) =>
      concessions.where((c) => c.value == id).firstOrNull?.label ??
      'No concession';

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final ids = {for (final s in visible) '${s['id']}'};
    return flow(
        'Bulk Concession',
        [
          pick('Session', session, sessions, (v) => session = v),
          pick('Class', cls, classes, (v) {
            cls = v;
            selected = {};
          }, required: true),
          pick('Section', section, sections, (v) => section = v),
          pick(
              'Current concession',
              current,
              [RChoice(_none, 'No concession'), ...concessions],
              (v) => current = v),
          go('Load students', cls.isEmpty ? null : () => run(_load)),
          if (students != null) ...[
            const SizedBox(height: Space.l),
            TextField(
                decoration: const InputDecoration(
                    hintText: 'Name, admission no. or father',
                    prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
            CheckboxListTile(
                title: Text('Select all ${visible.length}'),
                value: ids.isNotEmpty && selected.containsAll(ids),
                onChanged: (on) => setState(() =>
                    on! ? selected.addAll(ids) : selected.removeAll(ids))),
            if (visible.isEmpty)
              const EmptyState(title: 'No students match these filters'),
            for (final s in visible)
              CheckboxListTile(
                  value: selected.contains('${s['id']}'),
                  title: Text(J.str(s, 'name') ?? 'Student'),
                  subtitle: Text(
                      '${J.str(s, 'admission_number') ?? ''} · ${_name(J.str(s, 'concession_id'))}'),
                  onChanged: (on) => setState(() => on!
                      ? selected.add('${s['id']}')
                      : selected.remove('${s['id']}'))),
          ],
        ],
        bottom: selected.isEmpty
            ? null
            : Column(mainAxisSize: MainAxisSize.min, children: [
                pick('New concession', apply, concessions, (v) => apply = v,
                    required: true),
                go(
                    'Apply to ${selected.length} students',
                    apply.isEmpty
                        ? null
                        : () async {
                            if (await confirm(context,
                                title: 'Change concession?',
                                message:
                                    '${_name(apply)} will be set for ${selected.length} students.',
                                action: 'Apply')) {
                              await run(() async {
                                await Api.put('/students/bulk/concession', {
                                  'student_ids': selected.map(idOf).toList(),
                                  'concession_id': idOf(apply)
                                });
                                await _load();
                              }, done: 'Concession updated');
                            }
                          },
                    icon: Icons.percent_rounded),
              ]));
  }
}

/// Transactions for `/transactions/bulk`, one per head with an amount.
List<Json> transportTransactions(
        Json student, Map<String, double> amounts, dynamic session) =>
    [
      for (final h in J.list(student['heads']))
        if ((amounts['${h['fee_heading_id']}'] ?? 0) > 0)
          {
            'AdmissionNumber': J.str(student, 'admission_number'),
            'Student_ID': student['student_id'],
            'Class_ID': student['class_id'],
            'Section_ID': null,
            'DateOfTransaction': '${todayIso()}T12:00:00',
            'Fee_Head': h['fee_heading_id'],
            'Fee_Recieved': 0,
            'Concession': 0,
            'VanFee': amounts['${h['fee_heading_id']}'],
            'Van_Fee_Concession': 0,
            'Route_ID': h['route_id'] ?? student['route_id'],
            'PaymentMode': 'Cash',
            'Fine_Amount': 0,
            'session_id': session,
            'Remarks': 'Transport fee collection'
          }
    ];

class TransportFeeCollectionPage extends StatefulWidget {
  const TransportFeeCollectionPage({super.key});
  @override
  State<TransportFeeCollectionPage> createState() => _TransportFeeState();
}

class _TransportFeeState extends FlowState<TransportFeeCollectionPage> {
  List<Json>? rows;
  dynamic session;
  String q = '';

  @override
  Future<void> init() async {
    final d = J.map(await Api.get(
        '/transport/pending-per-head', {'includeZeroPending': 'false'}));
    session = d['session_id'];
    rows = [
      for (final r in J.rows(d))
        if ((J.number(r, 'totalPending') ?? 0) > 0) r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows ?? const <Json>[])
        if (q.isEmpty ||
            '${r['name']} ${r['admission_number']} ${r['routeName']} ${r['routeNumber']}'
                .toLowerCase()
                .contains(q))
          r
    ];
    return flow(
        'Collect Transport Fee',
        [
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Student, admission no. or route',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          const SizedBox(height: Space.m),
          if (rows != null && shown.isEmpty)
            const EmptyState(title: 'No pending transport fees'),
          for (final r in shown)
            Card(
                child: ListTile(
              title: Text(J.str(r, 'name') ?? 'Student'),
              subtitle: Text(
                  '${J.str(r, 'admission_number') ?? ''} · ${J.str(r, 'routeName') ?? ''}'),
              trailing: Text(J.money(J.number(r, 'totalPending') ?? 0),
                  style: context.text.titleMedium
                      ?.copyWith(color: context.tpis.danger)),
              onTap: () async {
                final done = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                        builder: (_) => _CollectTransport(r, session)));
                if (done == true) await run(init);
              },
            )),
        ],
        onRefresh: init);
  }
}

class _CollectTransport extends StatefulWidget {
  final Json student;
  final dynamic session;
  const _CollectTransport(this.student, this.session);
  @override
  State<_CollectTransport> createState() => _CollectTransportState();
}

class _CollectTransportState extends FlowState<_CollectTransport> {
  final amounts = <String, double>{};

  /// The request may have been recorded. Sending it again could charge twice.
  bool unknown = false;

  @override
  Future<void> init() async {}

  double get _total => amounts.values.fold(0, (a, b) => a + b);

  Future<void> _collect() async {
    if (!await confirm(context,
        title: 'Collect ${J.money(_total)} in cash?',
        message: 'From ${J.str(widget.student, 'name')}.',
        action: 'Collect')) {
      return;
    }
    String? slip;
    final ok = await run(() async {
      try {
        final r = J.map(await Api.post('/transactions/bulk', {
          'transactions':
              transportTransactions(widget.student, amounts, widget.session)
        }));
        slip = J.str(r, 'slipId|slip_id');
      } on ApiException catch (e) {
        unknown = e.uncertain;
        rethrow;
      }
    });
    if (ok && mounted) {
      dirty = false;
      toast(context, 'Fee collected${slip == null ? '' : ' · slip $slip'}');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      J.str(widget.student, 'name') ?? 'Collect',
      [
        Line('Admission no.', J.str(widget.student, 'admission_number') ?? ''),
        Line('Route', J.str(widget.student, 'routeName') ?? ''),
        for (final h in J.list(widget.student['heads'])) ...[
          SectionTitle(J.str(h, 'fee_heading_name') ?? 'Fee head'),
          Text(
              'Due ${J.money(J.number(h, 'due') ?? 0)} · paid ${J.money(J.number(h, 'paid') ?? 0)} · pending ${J.money(J.number(h, 'pending') ?? 0)}'),
          const SizedBox(height: Space.s),
          entry('${h['fee_heading_id']}', 'Amount received', '', (v) {
            setState(() =>
                amounts['${h['fee_heading_id']}'] = double.tryParse(v) ?? 0);
          }, number: true),
        ],
        if (unknown)
          const Padding(
              padding: EdgeInsets.only(top: Space.l),
              child: Text(
                  'We could not confirm whether this payment was saved. Check the Day-wise Report for this student before collecting again.')),
      ],
      bottom: go('Collect ${J.money(_total)}',
          _total <= 0 || unknown ? null : _collect,
          icon: Icons.payments_rounded));
}
