import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/family_kit.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';

/// "9:30 AM" from "09:30:00".
String examTime(Object? v) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch('${v ?? ''}'.trim());
  return m == null
      ? '${v ?? ''}'
      : DateFormat('h:mm a')
          .format(DateTime(2000, 1, 1, int.parse(m[1]!), int.parse(m[2]!)));
}

String examHours(Object? start, Object? end) =>
    [examTime(start), examTime(end)].where((t) => t.isNotEmpty).join(' – ');

/// "Today", "Tomorrow" or "In 5 days"; null for a past or missing date.
String? examCountdown(DateTime? d) {
  if (d == null) return null;
  final now = DateTime.now();
  final days = DateTime.utc(d.year, d.month, d.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  return switch (days) {
    < 0 => null,
    0 => 'Today',
    1 => 'Tomorrow',
    _ => 'In $days days'
  };
}

class StudentDateSheetScreen extends StatelessWidget {
  const StudentDateSheetScreen({super.key});

  static Future<List<Json>> _load() async => J.rows(
      await Api.get('/exam-schedules/my-date-sheet', {'upcoming': 'false'}),
      const ['schedules', 'data', 'rows'])
    ..sort((a, b) => '${a['exam_date']} ${a['start_time']}'
        .compareTo('${b['exam_date']} ${b['start_time']}'));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Date sheet')),
        body: AsyncView<List<Json>>(
          load: _load,
          errorText: friendlyError,
          builder: (context, all, reload) {
            bool ahead(Json r) => examCountdown(J.date(r['exam_date'])) != null;
            final next = all.where(ahead).toList();
            final past = all.reversed.where((r) => !ahead(r)).toList();
            return FamilyPage(onRefresh: reload, children: [
              if (all.isEmpty)
                const EmptyState(
                    icon: Icons.event_note_rounded,
                    title: 'No date sheet yet',
                    message:
                        'Exam dates appear here when the school publishes them.'),
              if (next.isNotEmpty) ...[
                PageHero(
                    title: J.str(next.first, 'subject.name') ?? 'Next exam',
                    subtitle: [
                      examCountdown(J.date(next.first['exam_date']))!,
                      examHours(
                          next.first['start_time'], next.first['end_time']),
                    ].where((t) => t.isNotEmpty).join(' · '),
                    icon: Icons.event_note_rounded),
                const SectionTitle('Coming up'),
                for (final r in next) _card(context, r),
              ],
              if (past.isNotEmpty) ...[
                const SectionTitle('Finished'),
                for (final r in past) _card(context, r),
              ],
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, Json r) {
    final d = J.date(r['exam_date']);
    final soft = context.text.bodySmall?.copyWith(color: context.tpis.textSoft);
    final about = [J.str(r, 'exam.name'), J.str(r, 'term.name')]
        .whereType<String>()
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child: Row(children: [
          SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(children: [
                Text(d == null ? '–' : '${d.day}',
                    style: context.text.headlineSmall
                        ?.copyWith(color: context.scheme.primary)),
                Text(d == null ? '' : DateFormat('MMM').format(d), style: soft),
              ]),
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(J.str(r, 'subject.name') ?? 'Subject',
                  style: context.text.titleSmall),
              if (about.isNotEmpty) Text(about, style: soft),
              Text(
                  [
                    if (d != null) DateFormat('EEEE').format(d),
                    examHours(r['start_time'], r['end_time']),
                  ].where((t) => t.isNotEmpty).join(', '),
                  style: context.text.bodyMedium),
              if (examCountdown(d) case final String c)
                Padding(
                  padding: const EdgeInsets.only(top: Space.xs),
                  child: StatusPill(c,
                      tone: c.startsWith('In') ? Tone.info : Tone.warning),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
