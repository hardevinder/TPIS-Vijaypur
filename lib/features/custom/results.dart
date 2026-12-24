import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/catalog/catalog_masters.dart' as m;
import '../resources/resource_api.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

/// Classwise (one exam) and final (term-wise, several exams) result summaries.
class ResultSummaryPage extends StatefulWidget {
  final bool finalResult;
  final bool generator;
  const ResultSummaryPage(
      {super.key, required this.finalResult, this.generator = false});
  @override
  State<ResultSummaryPage> createState() => _ResultSummaryState();
}

class _ResultSummaryState extends FlowState<ResultSummaryPage> {
  List<RChoice> sessions = [], classes = [], sections = [], exams = [];
  List<Json> tree = [];
  String session = '', cls = '', section = '', exam = '';
  List<Json>? students;

  bool get _final => widget.finalResult;

  @override
  Future<void> init() async {
    final all = await fetchRows('/sessions');
    session = activeSession(all);
    sessions = choicesFrom(all, 'name');
    final r = await Future.wait([
      ResourceApi.options(m.classes),
      ResourceApi.options(m.sections),
      if (_final) ResourceApi.options(m.examSource),
    ]);
    classes = r[0];
    sections = r[1];
    if (_final) {
      exams = r[2];
    } else {
      await _tree();
    }
  }

  Future<void> _tree() async {
    tree = await fetchRows('/exams/class-exam-subjects', {
      if (session.isNotEmpty) 'session_id': session,
    });
    final own = choicesFrom(tree, 'class_name', 'class_id');
    if (own.isNotEmpty) classes = own;
  }

  List<Json> get _classExams => J.list(
      tree.where((c) => J.str(c, 'class_id') == cls).firstOrNull?['exams']);

  bool get _ready => ![session, cls, section, exam].any((e) => e.isEmpty);

  Future<void> _generate() async {
    final base = {
      'session_id': idOf(session),
      'class_id': idOf(cls),
      'section_id': idOf(section),
      'showSubjectTotals': true,
      'includeGrades': true,
    };
    final payload = <Json>[];
    dynamic root;
    if (_final) {
      final subjects = await fetchRows('/subjects',
          {'class_id': cls, 'session_id': session}, ['subjects', 'data']);
      final parts = await Future.wait([
        for (final s in subjects)
          if (J.str(s, 'id') case final String sid)
            fetchRows('/exam-schemes/components/term-wise', {
              'class_id': cls,
              'subject_id': sid,
              'session_id': session
            }).then((rows) => (sid, rows))
      ]);
      for (final (sid, rows) in parts) {
        final byTerm = <String, Set<String>>{};
        for (final c in rows) {
          final t = J.str(c, 'term_id'), id = J.str(c, 'component_id');
          if (t != null && id != null) (byTerm[t] ??= {}).add(id);
        }
        payload.add({
          'subject_id': idOf(sid),
          'selected_components':
              byTerm.map((k, v) => MapEntry(k, v.map(idOf).toList()))
        });
      }
      root = await Api.post('/report-card/detailed-summary', {
        ...base,
        'exam_ids': exam.split(',').map(idOf).toList(),
        'subjectComponents': payload,
        'sum': true
      });
    } else {
      final node =
          _classExams.where((e) => J.str(e, 'exam_id') == exam).firstOrNull;
      final parts = await Future.wait([
        for (final s in J.list(node?['subjects']))
          if (J.str(s, 'id') case final String sid)
            fetchRows('/exam-schemes/components', {
              'session_id': session,
              'class_id': cls,
              'subject_id': sid,
              'exam_id': exam
            }, [
              'components',
              'data'
            ]).then((rows) => (sid, rows))
      ]);
      for (final (sid, rows) in parts) {
        final ids = [
          for (final c in rows)
            if (J.str(c, 'component_id') case final String id) idOf(id)
        ];
        if (ids.isNotEmpty) {
          payload.add({'subject_id': idOf(sid), 'component_ids': ids});
        }
      }
      if (payload.isEmpty) {
        throw const ApiException(
            'No subjects with assessment components for this exam.');
      }
      root = await Api.post('/marks-entry/report-summary', {
        ...base,
        'exam_id': idOf(exam),
        'subjectComponents': payload,
        'sum': false
      });
    }
    students = J.list(J.map(root)['students']);
  }

  @override
  Widget build(BuildContext context) => flow(
          widget.generator
              ? 'Report Card Generator'
              : _final
                  ? 'Final Result Summary'
                  : 'Classwise Result Summary',
          [
            pick('Session', session, sessions, (v) {
              session = v;
              if (!_final) run(_tree);
            }, required: true),
            pick('Class', cls, classes, (v) {
              cls = v;
              if (!_final) exam = '';
              students = null;
            }, required: true),
            pick('Section', section, sections, (v) => section = v,
                required: true),
            pick(
                _final ? 'Exams' : 'Exam',
                exam,
                _final
                    ? exams
                    : choicesFrom(_classExams, 'exam_name|name', 'exam_id'),
                (v) => exam = v,
                required: true,
                multi: _final),
            go('Generate', _ready ? () => run(_generate) : null,
                icon: Icons.assessment_rounded),
            if (widget.generator)
              const Padding(
                  padding: EdgeInsets.only(top: Space.s),
                  child: Text(
                      'Shows each student’s term-wise report card data. Designed report-card PDFs are printed from the web portal.')),
            if (students != null) ...[
              SectionTitle('${students!.length} students'),
              if (students!.isEmpty)
                const EmptyState(title: 'No students for this selection'),
              for (final s in students!)
                Card(
                  child: ListTile(
                    title: Text(J.str(s, 'name|student_name') ?? 'Student'),
                    subtitle:
                        Text('Roll ${J.str(s, 'roll_number|roll_no') ?? '—'}'),
                    trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (J.str(s,
                                  'grand_percent_weighted|percentage|overall.percentage')
                              case final String p)
                            Text('$p%', style: context.text.titleMedium),
                          if (J.str(
                                  s, 'total_grade_weighted|grade|overall.grade')
                              case final String g)
                            StatusPill(g, tone: Tone.info),
                        ]),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => _ResultDetail(s))),
                  ),
                ),
            ],
          ]);
}

class _ResultDetail extends StatelessWidget {
  final Json s;
  const _ResultDetail(this.s);

  @override
  Widget build(BuildContext context) {
    final components = J.list(s['components']);
    final keys = [
      for (final e in s.entries)
        if (e.value != null &&
            e.value is! Map &&
            e.value is! List &&
            e.key != 'id')
          e.key
    ];
    return Scaffold(
      appBar: AppBar(title: Text(J.str(s, 'name|student_name') ?? 'Student')),
      body: ListView(padding: const EdgeInsets.all(Space.gutter), children: [
        for (final k in keys) Line(J.humanize(k), J.str(s, k) ?? ''),
        if (components.isNotEmpty) const SectionTitle('Components'),
        for (final c in components)
          Line(
              [
                J.str(c, 'subject_name'),
                J.str(c, 'component_name|name|abbreviation')
              ].whereType<String>().join(' · '),
              J.str(c, 'marks|weighted_marks|grade') ?? ''),
      ]),
    );
  }
}

// ---------------------------------------------------------------- analytics

class SubjectStat {
  final int id;
  final String name;
  final double average, passRate, highest;
  const SubjectStat(
      this.id, this.name, this.average, this.passRate, this.highest);
}

class StudentStat {
  final String name, admission, grade;
  final double percent;
  final int? rank;
  final Map<int, double> subjects;
  const StudentStat(this.name, this.admission, this.percent, this.rank,
      this.grade, this.subjects);
}

/// Statistics worked out from `/report-card/detailed-summary`.
class PerformanceReport {
  static const passMark = 33.0;
  final List<StudentStat> students;
  final List<SubjectStat> subjects;
  final double average, passRate;
  final List<(String, int)> bands;
  const PerformanceReport(
      this.students, this.subjects, this.average, this.passRate, this.bands);

  factory PerformanceReport.from(Json root) {
    final names = {
      for (final g in J.list(root['subjectComponentGroups']))
        J.integer(g, 'subject_id'):
            J.str(g, 'subject_name') ?? 'Subject ${g['subject_id']}'
    };
    final students = [
      for (final s in J.list(root['students']))
        StudentStat(
            J.str(s, 'name') ?? 'Student',
            J.str(s, 'admission_number') ?? '',
            J.number(s, 'grand_percent_weighted') ?? 0,
            J.number(s, 'rank')?.toInt(),
            J.str(s, 'total_grade_weighted') ?? '', {
          for (final e in J.map(s['subject_totals_weighted']).entries)
            if (int.tryParse(e.key) case final int id)
              if (num.tryParse('${e.value}') case final num got)
                if ((J.number(s, 'subject_max_weighted_$id') ?? 0) > 0)
                  id: got / J.number(s, 'subject_max_weighted_$id')! * 100
        })
    ]..sort((a, b) => b.percent.compareTo(a.percent));
    if (students.isEmpty) {
      return const PerformanceReport([], [], 0, 0, []);
    }
    double share(Iterable<double> v) =>
        v.where((x) => x >= passMark).length / v.length * 100;
    final all = students.map((s) => s.percent);
    final ids = {for (final s in students) ...s.subjects.keys};
    final subjects = [
      for (final id in ids)
        () {
          final v = [
            for (final s in students)
              if (s.subjects[id] case final double x) x
          ];
          return SubjectStat(
              id,
              names[id] ?? 'Subject $id',
              v.reduce((a, b) => a + b) / v.length,
              share(v),
              v.reduce((a, b) => a > b ? a : b));
        }()
    ]..sort((a, b) => a.name.compareTo(b.name));
    int band(double from, double to) =>
        all.where((p) => p >= from && p < to).length;
    return PerformanceReport(students, subjects,
        all.reduce((a, b) => a + b) / students.length, share(all), [
      ('90–100', band(90, 1e9)),
      ('75–89', band(75, 90)),
      ('60–74', band(60, 75)),
      ('33–59', band(33, 60)),
      ('Below 33', band(-1e9, 33)),
    ]);
  }
}

enum AnalyticsMode { student, classwise, teacher }

class PerformanceAnalyticsPage extends StatefulWidget {
  final AnalyticsMode mode;
  final String role;
  const PerformanceAnalyticsPage(
      {super.key, required this.mode, required this.role});
  @override
  State<PerformanceAnalyticsPage> createState() => _AnalyticsState();
}

class _AnalyticsState extends FlowState<PerformanceAnalyticsPage> {
  List<RChoice> sessions = [], classes = [], sections = [], exams = [];
  Map<int, Set<int>> mine = {};
  String session = '', cls = '', section = '', exam = '';
  PerformanceReport? report;

  bool get _own =>
      widget.mode == AnalyticsMode.teacher &&
      AppRoles.normalize(widget.role) == AppRoles.teacher;

  @override
  Future<void> init() async {
    final all = await fetchRows('/sessions');
    session = activeSession(all);
    sessions = choicesFrom(all, 'name');
    final r = await Future.wait([
      ResourceApi.options(m.classes),
      ResourceApi.options(m.sections),
      ResourceApi.options(m.examSource),
    ]);
    classes = r[0];
    sections = r[1];
    exams = r[2];
    if (_own) {
      final root =
          await fetchMap('/class-subject-teachers/teacher/class-subjects');
      for (final a in J.list(root['assignments'])) {
        (mine[J.integer(a, 'class.id')] ??= {}).add(J.integer(a, 'subject.id'));
      }
      classes = [
        for (final c in classes)
          if (mine.containsKey(int.tryParse(c.value))) c
      ];
    }
  }

  Future<void> _analyse() async {
    final rows = await fetchRows('/subjects',
        {'class_id': cls, 'session_id': session}, ['subjects', 'data']);
    final ids = [
      for (final s in rows)
        if (J.str(s, 'id|subject_id') case final String id) idOf(id)
    ];
    if (ids.isEmpty) {
      throw const ApiException('No subjects found for the selected class.');
    }
    report = PerformanceReport.from(
        J.map(await Api.post('/report-card/detailed-summary', {
      'session_id': idOf(session),
      'class_id': idOf(cls),
      'section_id': idOf(section),
      'exam_ids': exam.split(',').map(idOf).toList(),
      'subject_ids': ids,
      'subjectComponents': [
        for (final id in ids) {'subject_id': id}
      ],
      'sum': true,
      'showSubjectTotals': true,
      'includeGrades': true
    })));
  }

  @override
  Widget build(BuildContext context) {
    final r = report;
    final subjects = [
      for (final s in r?.subjects ?? const <SubjectStat>[])
        if (!_own || (mine[int.tryParse(cls)]?.contains(s.id) ?? false)) s
    ];
    final students = r == null
        ? const <StudentStat>[]
        : widget.mode == AnalyticsMode.student || r.students.length <= 10
            ? r.students
            : [
                ...r.students.take(5),
                ...r.students.skip(r.students.length - 5)
              ];
    return flow(
        switch (widget.mode) {
          AnalyticsMode.student => 'Student Performance',
          AnalyticsMode.classwise => 'Class Performance',
          AnalyticsMode.teacher => 'Teacher Performance Analytics'
        },
        [
          pick('Session', session, sessions, (v) => session = v,
              required: true),
          pick('Class', cls, classes, (v) => cls = v, required: true),
          pick('Section', section, sections, (v) => section = v,
              required: true),
          pick('Exams', exam, exams, (v) => exam = v,
              required: true, multi: true),
          go(
              'Analyse',
              [session, cls, section, exam].any((e) => e.isEmpty)
                  ? null
                  : () => run(_analyse),
              icon: Icons.insights_rounded),
          if (r != null && r.students.isEmpty)
            const EmptyState(
                title: 'No marks found', message: 'Try another exam or class.'),
          if (r != null && r.students.isNotEmpty) ...[
            const SizedBox(height: Space.l),
            TileGrid(children: [
              StatTile(
                  label: 'Class average',
                  value: pct(r.average),
                  icon: Icons.bar_chart_rounded),
              StatTile(
                  label: 'Pass rate',
                  value: pct(r.passRate),
                  icon: Icons.verified_rounded),
            ]),
            SectionTitle(_own ? 'My subjects' : 'Subject averages'),
            for (final s in subjects)
              Bar(s.name, s.average,
                  text:
                      '${pct(s.average)} · pass ${s.passRate.round()}% · top ${s.highest.round()}%'),
            if (widget.mode != AnalyticsMode.student) ...[
              const SectionTitle('Score distribution'),
              for (final (label, n) in r.bands)
                Bar(label, n.toDouble(),
                    max: r.students.length.toDouble(), text: '$n students'),
            ],
            SectionTitle(widget.mode == AnalyticsMode.student
                ? 'Students'
                : 'Highest and lowest'),
            for (final s in students)
              Card(
                  child: ListTile(
                title: Text(s.name),
                subtitle: Text([
                  s.admission,
                  if (s.rank != null) 'Rank ${s.rank}'
                ].join(' · ')),
                trailing: Text(pct(s.percent), style: context.text.titleMedium),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _StudentAgainstClass(s, r))),
              )),
          ],
        ]);
  }
}

class _StudentAgainstClass extends StatelessWidget {
  final StudentStat s;
  final PerformanceReport r;
  const _StudentAgainstClass(this.s, this.r);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(s.name)),
        body: ListView(padding: const EdgeInsets.all(Space.gutter), children: [
          Line('Overall', pct(s.percent)),
          Line('Grade', s.grade),
          for (final x in r.subjects) ...[
            SectionTitle(x.name),
            Bar('Student', s.subjects[x.id] ?? 0,
                text: s.subjects[x.id] == null ? '—' : pct(s.subjects[x.id])),
            Bar('Class average', x.average,
                text: pct(x.average), color: context.tpis.textSoft),
          ],
        ]),
      );
}

// ------------------------------------------------- report card subject order

class SubjectOrderPage extends StatefulWidget {
  const SubjectOrderPage({super.key});
  @override
  State<SubjectOrderPage> createState() => _SubjectOrderState();
}

class _SubjectOrderState extends FlowState<SubjectOrderPage> {
  List<RChoice> sessions = [], classes = [];
  String session = '', cls = '', targets = '';
  List<Json> subjects = [];

  @override
  Future<void> init() async {
    final all = await fetchRows('/sessions');
    session = activeSession(all);
    sessions = choicesFrom(all, 'name');
    classes = await ResourceApi.options(m.classes);
  }

  Future<void> _load() async {
    subjects = [];
    dirty = false;
    if (session.isEmpty || cls.isEmpty) return;
    subjects = J.list((await fetchMap('/report-card-subject-order',
        {'session_id': session, 'class_id': cls}))['subjects']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Report Card Subject Order',
      [
        pick('Session', session, sessions, (v) {
          session = v;
          run(_load);
        }, required: true),
        pick('Class', cls, classes, (v) {
          cls = v;
          run(_load);
        }, required: true),
        if (subjects.isNotEmpty) ...[
          const Text('Hold and drag a subject to move it.'),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorder: (from, to) => setState(() {
              dirty = true;
              subjects.insert(to > from ? to - 1 : to, subjects.removeAt(from));
            }),
            children: [
              for (final (i, s) in subjects.indexed)
                ListTile(
                    key: ValueKey(s['id']),
                    leading: Text('${i + 1}'),
                    title: Text(J.str(s, 'name|subject_name') ?? 'Subject'),
                    trailing: const Icon(Icons.drag_handle_rounded)),
            ],
          ),
          pick(
              'Also apply to classes',
              targets,
              [
                for (final c in classes)
                  if (c.value != cls) c
              ],
              (v) => targets = v,
              multi: true),
        ],
      ],
      bottom: subjects.isEmpty
          ? null
          : go(
              'Save order',
              () => run(() async {
                    await Api.put('/report-card-subject-order', {
                      'session_id': idOf(session),
                      'class_id': idOf(cls),
                      'subject_ids': [
                        for (final s in subjects) idOf(J.str(s, 'id'))
                      ],
                      'target_class_ids': [
                        for (final t in targets.split(','))
                          if (t.isNotEmpty) idOf(t)
                      ]
                    });
                    dirty = false;
                  }, done: 'Subject order saved'),
              icon: Icons.save_rounded));
}
