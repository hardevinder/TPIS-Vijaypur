import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/family_kit.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import 'student_date_sheet_screen.dart';

class StudentExamSeatScreen extends StatelessWidget {
  const StudentExamSeatScreen({super.key});

  static Future<List<Json>> _load() async => J.rows(
      await Api.get('/exam-seating/student/my-seats', {'upcoming': 'false'}),
      const ['seats', 'data', 'rows'])
    ..sort((a, b) => _key(a).compareTo(_key(b)));

  static String _key(Json s) =>
      '${J.str(s, 'plan.exam_date')} ${J.str(s, 'plan.start_time')}';
  static DateTime? _date(Json s) => J.date(J.raw(s, 'plan.exam_date'));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Exam seat')),
        body: AsyncView<List<Json>>(
          load: _load,
          errorText: friendlyError,
          builder: (context, all, reload) {
            final next =
                all.where((s) => examCountdown(_date(s)) != null).toList();
            final past = all.reversed
                .where((s) => examCountdown(_date(s)) == null)
                .toList();
            return FamilyPage(onRefresh: reload, children: [
              if (all.isEmpty)
                const EmptyState(
                    icon: Icons.event_seat_rounded,
                    title: 'No seating plan yet',
                    message:
                        'Your room and seat appear here when the school publishes the plan.'),
              if (next.isNotEmpty) const SectionTitle('Coming up'),
              for (final s in next) _card(context, s, true),
              if (past.isNotEmpty) const SectionTitle('Finished'),
              for (final s in past) _card(context, s, false),
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, Json s, bool ahead) {
    final d = _date(s);
    final soft = context.text.bodySmall?.copyWith(color: context.tpis.textSoft);
    final exam = J.str(s, 'plan.exam.name|plan.name');
    final status = J.str(s, 'attendance_status');
    Widget fact(String label, String? value) => Expanded(
          child: MergeSemantics(
            child: Column(children: [
              Text(label, style: soft),
              Text(value ?? '–',
                  textAlign: TextAlign.center, style: context.text.titleLarge),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        J.str(s, 'schedule.subject.name') ??
                            exam ??
                            'Examination',
                        style: context.text.titleMedium),
                    if (exam != null) Text(exam, style: soft),
                    Text(
                        [
                          if (d != null)
                            DateFormat('EEE, d MMM yyyy').format(d),
                          examHours(J.raw(s, 'plan.start_time'),
                              J.raw(s, 'plan.end_time')),
                        ].where((t) => t.isNotEmpty).join(' · '),
                        style: context.text.bodyMedium),
                  ]),
            ),
            const SizedBox(width: Space.s),
            if (ahead)
              StatusPill(examCountdown(d)!, tone: Tone.info)
            else if (status != null && status.toLowerCase() != 'pending')
              StatusPill(J.humanize(status)),
          ]),
          const SizedBox(height: Space.m),
          Container(
            padding: const EdgeInsets.all(Space.m),
            decoration: BoxDecoration(
                color: context.tpis.muted,
                borderRadius: BorderRadius.circular(Corner.s)),
            child: Row(children: [
              fact('Room',
                  J.str(s, 'planRoom.room.name|planRoom.room.room_code')),
              fact('Seat', J.str(s, 'seat_number')),
            ]),
          ),
          if (J.str(s, 'attendance_remark') case final String r) ...[
            const SizedBox(height: Space.m),
            ToneNote(Icons.info_outline_rounded, r, tone: Tone.warning),
          ],
        ]),
      ),
    );
  }
}
