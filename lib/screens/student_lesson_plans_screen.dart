import 'package:flutter/material.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';
import '../models/student_lesson_plan_model.dart';
import '../services/student_lesson_plan_api.dart';

String _errorText(Object e) => e is ApiException
    ? friendlyError(e)
    : '$e'.startsWith('Exception: ')
        ? '$e'.substring('Exception: '.length)
        : friendlyError(e);

String _term(String t) => switch (t.trim().toUpperCase()) {
      'TERM1' => 'Term 1',
      'TERM2' => 'Term 2',
      'FULL_YEAR' || '' => 'Full year',
      _ => J.humanize(t),
    };

String _week(StudentLessonPlan p) {
  final days = {
    for (final d in [p.weekStart, p.weekEnd])
      if (d.isNotEmpty) J.day(d, fallback: d)
  };
  return days.isEmpty ? 'Week not set' : days.join(' to ');
}

String _num(num? v) => v == null
    ? '—'
    : v == v.roundToDouble()
        ? '${v.toInt()}'
        : v.toStringAsFixed(1);

/// What the teachers plan to teach, with the tests set for each lesson.
class StudentLessonPlansScreen extends StatefulWidget {
  const StudentLessonPlansScreen({super.key});

  @override
  State<StudentLessonPlansScreen> createState() =>
      _StudentLessonPlansScreenState();
}

class _StudentLessonPlansScreenState extends State<StudentLessonPlansScreen> {
  static const _terms = {
    '': 'All',
    'FULL_YEAR': 'Full year',
    'TERM1': 'Term 1',
    'TERM2': 'Term 2'
  };
  String _chosen = '', _q = '';

  static String _words(StudentLessonPlan p) => [
        p.subjectName, p.teacherName, p.topic, p.subtopic, //
        p.specificObjectives, p.homework, p.activities, p.resources,
        p.assessmentPlan
      ].join(' ').toLowerCase();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Lesson plans')),
        body: AsyncView<StudentLessonPlanResponse>(
          reloadKey: _chosen,
          load: () => StudentLessonPlanApi.fetchMyLessonPlans(
              term: _chosen.isEmpty ? null : _chosen),
          errorText: _errorText,
          builder: (context, d, reload) {
            final q = _q.trim().toLowerCase();
            final rows =
                d.lessonPlans.where((p) => _words(p).contains(q)).toList();
            return FamilyPage(onRefresh: reload, children: [
              const SizedBox(height: Space.s),
              TextFormField(
                  initialValue: _q,
                  onChanged: (v) => setState(() => _q = v),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                      hintText: 'Search subject, topic or homework',
                      prefixIcon: Icon(Icons.search_rounded))),
              const SizedBox(height: Space.s),
              Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
                for (final e in _terms.entries)
                  ChoiceChip(
                      label: Text(e.value),
                      showCheckmark: false,
                      selected: _chosen == e.key,
                      onSelected: (_) => setState(() => _chosen = e.key)),
              ]),
              const SizedBox(height: Space.m),
              if (rows.isEmpty)
                q.isEmpty && _chosen.isEmpty
                    ? const EmptyState(
                        icon: Icons.auto_stories_rounded,
                        title: 'No lesson plans yet',
                        message:
                            'Plans that teachers share with the class appear here.')
                    : const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Nothing matches'),
              for (final p in rows) _card(context, p),
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, StudentLessonPlan p) {
    final learn =
        p.specificObjectives.isNotEmpty ? p.specificObjectives : p.activities;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => _PlanSheet(p)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconBadge(Icons.auto_stories_rounded),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall),
              Text(
                  [p.subjectName, p.teacherName, _week(p)]
                      .where((e) => e.isNotEmpty)
                      .join(' · '),
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
              if (learn.isNotEmpty) ...[
                const SizedBox(height: Space.xs),
                Text(learn, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              if (p.homework.isNotEmpty) ...[
                const SizedBox(height: Space.s),
                const StatusPill('Homework', tone: Tone.warning),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Bottom sheet body, scrolled as one piece.
class _Sheet extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  const _Sheet(
      {required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xxl),
        child: Readable(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: context.text.titleLarge),
                const SizedBox(height: Space.xs),
                Text(subtitle,
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.tpis.textSoft)),
                ...children,
              ]),
        ),
      );
}

class _PlanSheet extends StatelessWidget {
  final StudentLessonPlan p;
  const _PlanSheet(this.p);

  @override
  Widget build(BuildContext context) => _Sheet(
        title: p.title,
        subtitle: [
          p.subjectName,
          p.teacherName,
          [p.className, p.sectionsLabel].where((e) => e.isNotEmpty).join(' - '),
          _week(p),
          [_term(p.term), p.academicSession]
              .where((e) => e.isNotEmpty)
              .join(' '),
        ].where((e) => e.isNotEmpty).join('\n'),
        children: [
          for (final (title, text) in [
            ('What you will learn', p.specificObjectives),
            ('Class activities', p.activities),
            ('Study resources', p.resources),
            ('Homework', p.homework),
            (
              'How it is assessed',
              p.assessmentPlan.isNotEmpty
                  ? p.assessmentPlan
                  : p.evaluationMethod
            ),
          ])
            if (text.isNotEmpty) ...[SectionTitle(title), SelectableText(text)],
          const SectionTitle('Tests'),
          _Tests(p),
        ],
      );
}

class _Tests extends StatefulWidget {
  final StudentLessonPlan plan;
  const _Tests(this.plan);

  @override
  State<_Tests> createState() => _TestsState();
}

class _TestsState extends State<_Tests> {
  late Future<List<StudentLessonPlanEvaluation>> _rows = _load();

  Future<List<StudentLessonPlanEvaluation>> _load() =>
      StudentLessonPlanApi.fetchEvaluations(widget.plan.id);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _rows,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Skeleton(count: 1);
          }
          // The plan itself may already carry its tests.
          final rows = s.data ?? widget.plan.evaluations;
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s.hasError)
                  ToneNote(Icons.error_outline_rounded, _errorText(s.error!),
                      tone: Tone.danger,
                      trailing: TextButton(
                          onPressed: () => setState(() => _rows = _load()),
                          child: const Text('Retry')))
                else if (rows.isEmpty)
                  Text('No test for this lesson yet.',
                      style: TextStyle(color: context.tpis.textSoft)),
                for (final e in rows)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s),
                    child: TCard(
                      onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => _TestSheet(e)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.displayTitle,
                                style: context.text.titleSmall),
                            const SizedBox(height: Space.s),
                            _facts(e),
                          ]),
                    ),
                  ),
              ]);
        },
      );
}

Widget _facts(StudentLessonPlanEvaluation e) {
  final got = e.result?.marksObtained, percent = e.percentage;
  return Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
    StatusPill(J.humanize(e.type), tone: Tone.info),
    if (got == null)
      StatusPill('${_num(e.effectiveTotalMarks)} marks', tone: Tone.neutral)
    else
      StatusPill(
          'You got ${_num(got)} of ${_num(e.effectiveTotalMarks)}'
          '${percent == null ? '' : ' (${_num(percent)}%)'}',
          tone: Tone.success),
    if (e.timeMinutes != null)
      StatusPill('${e.timeMinutes} minutes', tone: Tone.neutral),
    if (e.answersVisibleToStudents)
      const StatusPill('Answers available', tone: Tone.warning),
  ]);
}

class _TestSheet extends StatefulWidget {
  final StudentLessonPlanEvaluation seed;
  const _TestSheet(this.seed);

  @override
  State<_TestSheet> createState() => _TestSheetState();
}

class _TestSheetState extends State<_TestSheet> {
  StudentLessonPlanEvaluation? _full;
  bool _loading = true, _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final e = await StudentLessonPlanApi.fetchEvaluation(widget.seed.id);
      if (mounted) setState(() => _full = e);
    } catch (_) {
      // What came with the list is shown, with a note.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pdf() async {
    setState(() => _opening = true);
    try {
      await StudentLessonPlanApi.openEvaluationPdf(_full ?? widget.seed);
    } catch (e) {
      if (mounted) toast(context, _errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _full ?? widget.seed;
    return _Sheet(
      title: e.displayTitle,
      subtitle: e.answersVisibleToStudents
          ? 'Question paper with answers'
          : 'Question paper. Answers appear when the teacher shares them.',
      children: [
        const SizedBox(height: Space.m),
        _facts(e),
        if (e.result?.remark case final String r when r.isNotEmpty) ...[
          const SizedBox(height: Space.m),
          ToneNote(Icons.rate_review_rounded, r, tone: Tone.success),
        ],
        if (e.instructions.isNotEmpty) ...[
          const SectionTitle('Instructions'),
          Text(e.instructions),
        ],
        const SectionTitle('Questions'),
        if (_loading)
          const Skeleton(count: 3)
        else ...[
          if (_full == null)
            ToneNote(Icons.error_outline_rounded,
                'The full question paper could not be loaded.',
                tone: Tone.danger,
                trailing:
                    TextButton(onPressed: _load, child: const Text('Retry')))
          else if (e.items.isEmpty)
            Text('This test has no questions to show.',
                style: TextStyle(color: context.tpis.textSoft)),
          for (final (i, q) in e.items.indexed)
            _question(context, i + 1, q, e.answersVisibleToStudents),
        ],
        const SizedBox(height: Space.l),
        OutlinedButton.icon(
            onPressed: _opening ? null : _pdf,
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: Text(_opening ? 'Opening…' : 'Open as PDF')),
      ],
    );
  }

  Widget _question(BuildContext context, int n,
      StudentLessonPlanEvaluationItem q, bool answers) {
    final choice = q.type.toUpperCase() == 'MCQ';
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('$n. ${q.question.isEmpty ? 'Question' : q.question}',
              style: context.text.titleSmall),
          if (q.marks != null)
            Text(q.marks == 1 ? '1 mark' : '${_num(q.marks)} marks',
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft)),
          if (choice)
            for (final (i, option) in q.options.indexed)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Row(children: [
                  Expanded(
                      child: Text('${String.fromCharCode(65 + i)}.  $option')),
                  if (answers && q.correctIndex == i)
                    Icon(Icons.check_circle_rounded,
                        semanticLabel: 'Correct answer',
                        size: 20,
                        color: context.tpis.success),
                ]),
              )
          else if (answers && q.answerKey.isNotEmpty) ...[
            const SizedBox(height: Space.s),
            ToneNote(Icons.check_circle_rounded, q.answerKey,
                tone: Tone.success),
          ],
        ]),
      ),
    );
  }
}
