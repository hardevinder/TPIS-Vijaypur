import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/family_kit.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';

/// Council posts held by the signed-in student.
class StudentLeadershipScreen extends StatelessWidget {
  const StudentLeadershipScreen({super.key});

  static String _place(Json a) => [
        J.str(a, 'wing.name'),
        J.str(a, 'leadershipHouse.house_name'),
      ].whereType<String>().join(' · ');

  static String _tenure(Json a) => [
        if (J.str(a, 'session.name') case final String s) 'Session $s',
        a['end_date'] == null
            ? 'Since ${J.day(a['start_date'])}'
            : '${J.day(a['start_date'])} to ${J.day(a['end_date'])}',
      ].join(' · ');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My leadership')),
        body: AsyncView<Json>(
          load: () async => J.map(await Api.get('/student-leadership/me')),
          errorText: friendlyError,
          builder: (context, d, reload) {
            final active = J.list(d['active']), past = J.list(d['history']);
            return FamilyPage(onRefresh: reload, children: [
              if (active.isEmpty)
                EmptyState(
                    icon: Icons.workspace_premium_rounded,
                    title: past.isEmpty
                        ? 'No leadership post yet'
                        : 'No current post',
                    message: 'Posts given by the school appear here.'),
              for (final a in active) ...[
                PageHero(
                    icon: Icons.workspace_premium_rounded,
                    title: J.str(a, 'position.name') ?? 'Leadership post',
                    subtitle: [_place(a), _tenure(a)]
                        .where((e) => e.isNotEmpty)
                        .join('\n')),
                ..._details(context, a),
                const SizedBox(height: Space.l),
              ],
              if (past.isNotEmpty) const SectionTitle('Earlier posts'),
              for (final a in past)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.m),
                  child: TCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(
                                    J.str(a, 'position.name') ??
                                        'Leadership post',
                                    style: context.text.titleSmall)),
                            if (J.str(a, 'status') case final String s)
                              StatusPill(J.humanize(s), tone: Tone.neutral),
                          ]),
                          if (_place(a).isNotEmpty) Text(_place(a)),
                          Text(_tenure(a),
                              style: context.text.bodySmall
                                  ?.copyWith(color: context.tpis.textSoft)),
                          ..._details(context, a),
                        ]),
                  ),
                ),
            ]);
          },
        ),
      );

  List<Widget> _details(BuildContext context, Json a) {
    final duties = J.list(a['duties']);
    return [
      if (J.str(a, 'appointment_note') case final String note)
        Padding(
            padding: const EdgeInsets.only(top: Space.m), child: Text(note)),
      if (duties.isNotEmpty) const SectionTitle('Responsibilities'),
      for (final d in duties)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
              J.token(d, 'status') == 'completed'
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: J.token(d, 'status') == 'completed'
                  ? context.tpis.success
                  : context.tpis.textSoft),
          title: Text(J.str(d, 'title') ?? 'Duty'),
          subtitle: J.str(d, 'status') == null
              ? null
              : Text(J.humanize(J.str(d, 'status')!)),
        ),
    ];
  }
}
