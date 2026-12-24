import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

/// Same arithmetic as the web portal's collectionOutlook.js.
class CollectionOutlook {
  static double money(num v) => (v * 100).round() / 100;
  static double _n(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  static List<Json> rows(Json payload, [String feeType = 'all']) {
    final out = <String, Json>{};
    final admissions = <String, String>{};
    final till = '${payload['tillDate'] ?? ''}';
    for (final s in J.list(payload['students'])) {
      final adm = '${s['admissionNumber'] ?? ''}';
      final key = '${s['studentId'] ?? s['id'] ?? 'admission:$adm'}';
      double pending = 0, whole = 0;
      for (final h in J.list(s['heads'])) {
        if (feeType != 'all' &&
            J.truthy(h['isTransport']) != (feeType == 'van')) {
          continue;
        }
        double pos(double v) => v < 0 ? 0 : v;
        final due =
            pos(_n(h['remaining'])) + pos(_n(h['fine'] ?? h['fineAmount']));
        whole += due;
        final date = '${h['dueDate'] ?? ''}'.split('T').first;
        if (J.truthy(h['isOpeningBalance']) ||
            (date.isNotEmpty && date.compareTo(till) <= 0)) {
          pending += due;
        }
      }
      if (feeType == 'all') {
        pending = _n(s['totalDueTillDate']);
        whole = _n(s['totalDueAllTime']);
      }
      out[key] = {
        'name': s['name'],
        'admissionNumber': adm,
        'className': s['className'] ?? '',
        'sectionName': s['sectionName'] ?? '',
        'pending': pending,
        'sessionPending': whole,
        'received': 0.0
      };
      if (adm.isNotEmpty) admissions[adm] = key;
    }
    for (final (i, r) in J.list(payload['receipts']).indexed) {
      final s = J.map(r['Student']);
      final adm = '${r['AdmissionNumber'] ?? s['admission_number'] ?? ''}';
      final id = r['Student_ID'] ?? s['id'];
      final key = id != null && out.containsKey('$id')
          ? '$id'
          : admissions[adm] ??
              (id != null
                  ? '$id'
                  : adm.isNotEmpty
                      ? 'admission:$adm'
                      : 'unlinked:$i');
      final row = out[key] ??= {
        'name': s['name'] ?? 'Student record unavailable',
        'admissionNumber': adm,
        'className': J.str(s, 'Class.class_name') ?? '',
        'sectionName': J.str(s, 'Section.section_name') ?? '',
        'pending': 0.0,
        'sessionPending': 0.0,
        'received': 0.0
      };
      row['received'] = (row['received'] as double) +
          (feeType != 'van' ? _n(r['Fee_Recieved']) : 0) +
          (feeType != 'academic' ? _n(r['VanFee']) : 0);
    }
    for (final r in out.values) {
      for (final k in ['received', 'pending', 'sessionPending']) {
        r[k] = money(r[k] as double);
      }
      r['expected'] = money(r['received'] + r['sessionPending']);
      r['tillTotal'] = money(r['received'] + r['pending']);
    }
    return out.values.toList()
      ..sort((a, b) {
        final c = '${a['className']}'.compareTo('${b['className']}');
        return c != 0 ? c : '${a['name']}'.compareTo('${b['name']}');
      });
  }

  static double total(List<Json> rows, String key) =>
      money(rows.fold<double>(0, (a, r) => a + _n(r[key])));
}

/// Fee insights (`outlook: false`) and collection outlook. Read only.
class FeeReportPage extends StatefulWidget {
  final bool outlook;
  const FeeReportPage({super.key, required this.outlook});
  @override
  State<FeeReportPage> createState() => _FeeReportState();
}

class _FeeReportState extends FlowState<FeeReportPage> {
  List<RChoice> sessions = [];
  String session = '', till = todayIso(), type = 'all', cls = '', q = '';
  late String mode = widget.outlook ? 'all' : 'past';
  Json d = {};

  static const _outlook = [
    ('received', 'Received'),
    ('pending', 'Pending till date'),
    ('sessionPending', 'Whole session pending'),
    ('expected', 'Expected collection'),
  ];
  static const _insight = [
    ('past', 'Past due'),
    ('critical', 'Critical (over 60 days)'),
    ('current', 'Due this month'),
    ('upcoming', 'Upcoming'),
    ('advance', 'Paid in advance'),
    ('collected', 'Collected'),
  ];
  static const _aging = [
    ('opening', 'Opening balance'),
    ('age1', '1–30 days'),
    ('age2', '31–60 days'),
    ('age3', '61–90 days'),
    ('age4', 'Over 90 days'),
    ('undated', 'No due date'),
  ];

  @override
  Future<void> init() async {
    final s = await fetchRows('/sessions', const {}, ['sessions', 'data']);
    session = activeSession(s);
    sessions = choicesFrom(s, 'name');
    await _load();
  }

  Future<void> _load() async {
    if (session.isEmpty) throw const ApiException('Choose a session.');
    d = await fetchMap(
        widget.outlook
            ? '/reports/collection-outlook'
            : '/reports/fee-insights',
        {'session_id': session, if (widget.outlook) 'tillDate': till});
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.outlook
        ? CollectionOutlook.rows(d, type)
        : J.list(d['students']);
    final classes = {
      for (final r in all)
        if ('${r['className'] ?? ''}'.isNotEmpty) '${r['className']}'
    }.toList()
      ..sort();
    final rows = [
      for (final r in all)
        if ((cls.isEmpty || r['className'] == cls) &&
            (q.isEmpty ||
                '${r['name']} ${r['admissionNumber']}'
                    .toLowerCase()
                    .contains(q)))
          r
    ];
    double sum(String k) => CollectionOutlook.total(rows, k);
    final cards = widget.outlook ? _outlook : _insight;
    final shown = [
      for (final r in rows)
        if (mode == 'all' || (J.number(r, mode) ?? 0) != 0) r
    ];
    return flow(
        widget.outlook ? 'Collection Outlook' : 'Fee Insights',
        [
          pick('Session', session, sessions, (v) {
            session = v;
            run(_load);
          }, required: true),
          if (widget.outlook) ...[
            dateField('Due till', till, (v) {
              if (v.isEmpty) return;
              till = v;
              run(_load);
            }),
            pick(
                'Fee type',
                type,
                [
                  RChoice('all', 'All fees'),
                  RChoice('academic', 'Academic'),
                  RChoice('van', 'Van')
                ],
                (v) => type = v,
                required: true),
          ],
          pick('Class', cls, sameChoices(classes), (v) => cls = v),
          if (d.isNotEmpty) ...[
            TileGrid(children: [
              for (final (k, l) in cards)
                StatTile(
                    label: l,
                    value: J.money(sum(k)),
                    icon: mode == k
                        ? Icons.check_circle_rounded
                        : Icons.currency_rupee_rounded,
                    onTap: () => setState(() => mode = mode == k ? 'all' : k))
            ]),
            if (!widget.outlook) ...[
              const SectionTitle('How long overdue'),
              for (final (k, l) in _aging)
                InkWell(
                    onTap: () => setState(() => mode = k),
                    child: Bar(l, sum(k),
                        max: sum('past') + sum('undated'),
                        text: J.money(sum(k)))),
              const SectionTitle('Outstanding by class'),
              for (final c in classes)
                if (cls.isEmpty || cls == c)
                  Line(
                      c,
                      J.money(CollectionOutlook.total([
                            for (final r in rows)
                              if (r['className'] == c) r
                          ], 'past') +
                          CollectionOutlook.total([
                            for (final r in rows)
                              if (r['className'] == c) r
                          ], 'current'))),
            ],
            SectionTitle('${shown.length} students'),
            TextField(
                decoration: const InputDecoration(
                    hintText: 'Name or admission no.',
                    prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
            const SizedBox(height: Space.s),
          ],
          for (final r in shown)
            Card(
              child: ExpansionTile(
                title: Text('${r['name'] ?? 'Student'}'),
                subtitle: Text(joinText([
                  J.str(r, 'admissionNumber'),
                  J.str(r, 'className'),
                  J.str(r, 'sectionName'),
                  if (r['oldest'] != null) '${r['oldest']} days overdue'
                ])),
                childrenPadding: const EdgeInsets.all(Space.l),
                children: [
                  for (final (k, l) in cards) Line(l, J.money(r[k] ?? 0)),
                  for (final h in J.list(r['heads']))
                    Line(
                        joinText([
                          J.str(h, 'name'),
                          if (h['date'] != null) J.day(h['date'])
                        ]),
                        'due ${J.money(h['pending'] ?? 0)}'),
                ],
              ),
            ),
        ],
        onRefresh: _load);
  }
}
