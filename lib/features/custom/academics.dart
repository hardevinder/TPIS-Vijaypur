import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../auth/role_manager.dart';
import '../../constants/constants.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/catalog/catalog_masters.dart' as m;
import '../resources/resource_api.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

final _terms = [
  RChoice('FULL_YEAR', 'Full year'),
  RChoice('TERM1', 'Term 1'),
  RChoice('TERM2', 'Term 2')
];

// ------------------------------------------ academic intelligence & tracker

class AcademicInsightsPage extends StatefulWidget {
  /// false: academic intelligence, true: syllabus tracker.
  final bool tracker;
  const AcademicInsightsPage({super.key, this.tracker = false});
  @override
  State<AcademicInsightsPage> createState() => _InsightsState();
}

class _InsightsState extends FlowState<AcademicInsightsPage> {
  List<RChoice> classes = [];
  String cls = '', term = '';
  Json? root;

  @override
  Future<void> init() async {
    classes = await ResourceApi.options(m.classes);
    await _load();
  }

  Future<void> _load() async => root = await fetchMap(
      widget.tracker
          ? '/syllabus-breakdowns/tracker'
          : '/academic-intelligence/overview',
      {if (cls.isNotEmpty) 'classId': cls, if (term.isNotEmpty) 'term': term});

  @override
  Widget build(BuildContext context) => flow(
      widget.tracker ? 'Syllabus Tracker' : 'Academic Intelligence',
      [
        pick('Class', cls, classes, (v) {
          cls = v;
          run(_load);
        }),
        pick('Term', term, _terms, (v) {
          term = v;
          run(_load);
        }),
        if (root != null) ...(widget.tracker ? _tracker() : _intelligence()),
      ],
      onRefresh: _load);

  Widget _tiles(List<(String, String?, IconData)> items) => TileGrid(children: [
        for (final (label, value, icon) in items)
          if (value != null) StatTile(label: label, value: value, icon: icon)
      ]);

  List<Widget> _intelligence() {
    final s = J.map(root!['summary']);
    final classRows = J.list(root!['classes']);
    final topics = J.list(root!['attentionTopics']);
    final support = J.list(root!['supportStudents']);
    return [
      _tiles([
        (
          'Topics completed',
          '${J.integer(s, 'completedTopics')}/${J.integer(s, 'totalTopics')}',
          Icons.checklist_rounded
        ),
        ('Completion', pct(s['completionPercent']), Icons.pie_chart_rounded),
        (
          'Average performance',
          pct(s['averagePerformance']),
          Icons.speed_rounded
        ),
        (
          'Need reinforcement',
          J.str(s, 'reinforcementTopics'),
          Icons.warning_amber_rounded
        ),
        (
          'Awaiting evaluation',
          J.str(s, 'awaitingEvaluationTopics'),
          Icons.hourglass_empty_rounded
        ),
        (
          'Students needing support',
          J.str(s, 'studentsNeedingSupport'),
          Icons.support_rounded
        ),
      ]),
      if (classRows.isEmpty && topics.isEmpty)
        const EmptyState(
            title: 'No syllabus data yet',
            message:
                'Insights appear once syllabus plans, lesson plans and assessments are recorded.'),
      if (classRows.isNotEmpty) const SectionTitle('Classes'),
      for (final c in classRows)
        Card(
          child: ExpansionTile(
            title: Text(J.str(c, 'class.name') ?? 'Class'),
            subtitle: Text(
                '${pct(c['completionPercent'])} done · average ${pct(c['averagePerformance'])}'),
            childrenPadding: const EdgeInsets.symmetric(horizontal: Space.l),
            children: [
              for (final x in J.list(c['subjects']))
                Line(
                    joinText(
                        [J.str(x, 'subject.name'), J.str(x, 'teacher.name')]),
                    '${pct(x['completionPercent'])} · avg ${pct(x['averagePerformance'])}'),
            ],
          ),
        ),
      if (topics.isNotEmpty) const SectionTitle('Topics needing attention'),
      for (final t in topics)
        TCard(
            child: cardTitle(
                context,
                J.str(t, 'topic') ?? 'Topic',
                joinText([
                  J.str(t, 'class.name'),
                  J.str(t, 'subject.name'),
                  'average ${pct(t['averagePerformance'])}',
                  '${J.integer(t, 'supportStudents')} below target',
                  joinText(
                      J
                          .list(t['weakConcepts'])
                          .map((w) => J.str(w, 'concept|name|label')),
                      ', ')
                ]),
                status: J.str(t, 'status'))),
      if (support.isNotEmpty) const SectionTitle('Students needing support'),
      for (final x in support)
        Card(
          child: ExpansionTile(
            title: Text(J.str(x, 'name') ?? 'Student'),
            subtitle: Text(
                '${J.str(x, 'admissionNumber') ?? ''} · average ${pct(x['averagePerformance'])} · ${J.integer(x, 'weakTopicCount')} weak topics'),
            childrenPadding: const EdgeInsets.symmetric(horizontal: Space.l),
            children: [
              for (final w in J.list(x['weakTopics']))
                Line(joinText([J.str(w, 'subjectName'), J.str(w, 'topic')]),
                    pct(w['percentage'])),
            ],
          ),
        ),
    ];
  }

  List<Widget> _tracker() {
    final s = J.map(root!['summary']);
    final rows = J.list(root!['data']);
    return [
      _tiles([
        (
          'Items completed',
          '${J.integer(s, 'completedItems')}/${J.integer(s, 'totalItems')}',
          Icons.checklist_rounded
        ),
        ('Completion', pct(s['completionPercent']), Icons.pie_chart_rounded),
        (
          'Need reinforcement',
          J.str(s, 'needsReinforcementItems'),
          Icons.warning_amber_rounded
        ),
        (
          'Average performance',
          pct(s['averagePerformance']),
          Icons.speed_rounded
        ),
        ('Worksheets', J.str(s, 'worksheets'), Icons.description_rounded),
        ('Tests', J.str(s, 'tests'), Icons.quiz_rounded),
      ]),
      const SectionTitle('By class'),
      for (final c in J.list(root!['classSummary']))
        Bar(J.str(c, 'class.name') ?? 'Class',
            J.number(c, 'completionPercent') ?? 0,
            text:
                '${J.integer(c, 'completedItems')}/${J.integer(c, 'totalItems')}'),
      if (rows.isEmpty)
        const EmptyState(
            title: 'No syllabus breakdowns',
            message: 'Approved breakdowns appear here with topic progress.'),
      for (final b in rows)
        Card(
          child: ExpansionTile(
            title: Text(
                joinText([J.str(b, 'class.name'), J.str(b, 'subject.name')])),
            subtitle: Text(joinText([
              J.str(b, 'teacher.name'),
              pct(b['completionPercent']),
              J.humanize((J.str(b, 'workflowStatus') ?? '').toLowerCase())
            ])),
            childrenPadding: const EdgeInsets.all(Space.l),
            children: [
              for (final i in J.list(b['items']))
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.m),
                  child: cardTitle(
                      context,
                      '${J.integer(i, 'sequence')}. ${J.str(i, 'unitTitle') ?? ''}',
                      joinText([
                        J.str(i, 'topics'),
                        'plans ${J.integer(i, 'completedLessonPlanCount')}/${J.integer(i, 'lessonPlanCount')}',
                        'worksheets ${J.integer(i, 'worksheetCount')}',
                        'tests ${J.integer(i, 'testCount')}'
                      ]),
                      status: J.str(i, 'completionStatus')),
                ),
            ],
          ),
        ),
    ];
  }
}

// --------------------------------------------------------- notebook checking

class NotebookCheckingPage extends StatefulWidget {
  final String role;
  const NotebookCheckingPage({super.key, required this.role});
  @override
  State<NotebookCheckingPage> createState() => _NotebookState();
}

class _NotebookState extends FlowState<NotebookCheckingPage> {
  List<Json>? rows;
  bool pending = false;

  bool get _leads => const {
        AppRoles.departmentHod,
        AppRoles.principal,
        AppRoles.coordinator,
        AppRoles.superadmin,
        AppRoles.admin
      }.contains(AppRoles.normalize(widget.role));

  @override
  Future<void> init() async => rows = await fetchRows(
      '/notebook-checking/sessions',
      {if (pending) 'pending_only': 'true'},
      ['sessions']);

  Future<void> _edit([Json? row]) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _NotebookEditor(row == null ? null : '${row['id']}')));
    if (ok == true) await run(init);
  }

  Future<void> _verify(Json r) async {
    final ok = await openForm(context,
        title: 'Verify checking',
        fields: [
          textField('verification_status', 'Verification',
              required: true,
              kind: RKind.select([
                RChoice('satisfactory', 'Satisfactory'),
                RChoice('improvement_required', 'Improvement required'),
                RChoice('recheck', 'Recheck')
              ])),
          textField('verification_remarks', 'Remarks', long: true),
        ],
        initial: const {'verification_status': 'satisfactory'},
        onSubmit: (v, _) =>
            Api.post('/notebook-checking/sessions/${r['id']}/verify', v));
    if (ok) await run(init);
  }

  Future<void> _delete(Json r) async {
    if (await confirm(context,
        title: 'Delete this checking record?',
        action: 'Delete',
        destructive: true)) {
      await run(() async {
        await Api.delete('/notebook-checking/sessions/${r['id']}');
        await init();
      }, done: 'Record deleted');
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Notebook Checking',
      [
        SwitchListTile(
            title: const Text('Waiting for verification only'),
            value: pending,
            onChanged: (v) {
              pending = v;
              run(init);
            }),
        if (rows?.isEmpty ?? false)
          const EmptyState(
              title: 'No checking records',
              message:
                  'Record which notebooks you checked and each student’s status.'),
        for (final r in rows ?? const <Json>[])
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      J.str(r, 'topic|chapter_unit') ?? 'Notebook check',
                      joinText([
                        J.str(r, 'work_type'),
                        J.str(r, 'Class.class_name|class.class_name'),
                        J.str(r, 'Section.section_name|section.section_name'),
                        J.str(r, 'Subject.name|subject.name'),
                        J.day(r['check_date'], fallback: '')
                      ]),
                      status: J.str(r, 'status')),
                  if (J.list(r['entries']).isNotEmpty)
                    Text(
                        '${J.list(r['entries']).where((e) => e['status'] == 'checked').length} checked · ${J.list(r['entries']).where((e) => e['status'] != 'checked').length} need attention'),
                  if (J.str(r, 'verification_status') case final String v)
                    Text('Verification: ${J.humanize(v)}'),
                  Wrap(children: [
                    TextButton(
                        onPressed: () => _edit(r), child: const Text('Edit')),
                    if (_leads)
                      TextButton(
                          onPressed: () => _verify(r),
                          child: const Text('Verify')),
                    TextButton(
                        onPressed: () => _delete(r),
                        child: const Text('Delete')),
                  ]),
                ]),
          ),
      ],
      onRefresh: init,
      floating: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Record check')));
}

class _NotebookEditor extends StatefulWidget {
  final String? id;
  const _NotebookEditor(this.id);
  @override
  State<_NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends FlowState<_NotebookEditor> {
  static final _statuses = plainChoices([
    'checked',
    'not_submitted',
    'incomplete',
    'correction_required',
    'recheck_required'
  ]);
  Json meta = {};
  final v = <String, String>{'work_type': 'Notebook', 'check_date': todayIso()};
  List<Json> entries = [];
  int version = 0;

  @override
  Future<void> init() async {
    if (widget.id != null) {
      final d = await fetchMap('/notebook-checking/sessions/${widget.id}');
      final s = J.map(d['session'] ?? d);
      for (final k in const [
        'class_id', 'section_id', 'subject_id', 'lesson_plan_id', //
        'syllabus_item_id', 'chapter_unit', 'topic', 'work_type',
        'general_remarks'
      ]) {
        v[k] = J.str(s, k) ?? v[k] ?? '';
      }
      v['check_date'] = (J.str(s, 'check_date') ?? todayIso()).split('T').first;
      entries = [
        for (final e in J.list(s['entries']))
          {
            'student_id': e['student_id'],
            'name': J.str(e, 'student.name|Student.name') ?? 'Student',
            'status': J.str(e, 'status') ?? 'checked',
            'remarks': J.str(e, 'remarks') ?? ''
          }
      ];
      version++;
    }
    await _meta();
  }

  Future<void> _meta() async =>
      meta = await fetchMap('/notebook-checking/meta', {
        for (final k in ['class_id', 'subject_id'])
          if ((v[k] ?? '').isNotEmpty) k: v[k]
      });

  Future<void> _students() async {
    entries = [
      for (final s in await fetchRows(
          '/notebook-checking/students',
          {'class_id': v['class_id']!, 'section_id': v['section_id']!},
          ['students']))
        {
          'student_id': s['id'],
          'name': J.str(s, 'name'),
          'status': 'checked',
          'remarks': ''
        }
    ];
    version++;
    if (entries.isEmpty) {
      throw const ApiException('No active students in this class and section.');
    }
  }

  Future<void> _submit(String status) async {
    if (['class_id', 'section_id', 'subject_id']
        .any((k) => (v[k] ?? '').isEmpty)) {
      throw const ApiException('Choose class, section and subject.');
    }
    if ('${v['topic'] ?? ''}${v['chapter_unit'] ?? ''}'.trim().isEmpty) {
      throw const ApiException('Enter the lesson or topic you checked.');
    }
    if (entries.isEmpty) throw const ApiException('Load the students first.');
    final body = {
      for (final e in v.entries) e.key: e.value.isEmpty ? null : e.value,
      'status': status,
      'entries': [
        for (final e in entries)
          {
            'student_id': e['student_id'],
            'status': e['status'],
            'remarks': e['remarks']
          }
      ]
    };
    widget.id == null
        ? await Api.post('/notebook-checking/sessions', body)
        : await Api.put('/notebook-checking/sessions/${widget.id}', body);
    dirty = false;
  }

  Future<void> _finish(String status) async {
    if (await run(() => _submit(status),
            done: status == 'draft' ? 'Draft saved' : 'Check completed') &&
        mounted) {
      Navigator.pop(context, true);
    }
  }

  void _set(String k, String x) {
    dirty = true;
    v[k] = x;
  }

  @override
  Widget build(BuildContext context) => flow(
      widget.id == null ? 'Record Check' : 'Edit Check',
      [
        pick('Class', v['class_id'] ?? '',
            choicesFrom(J.list(meta['classes']), 'class_name|name'), (x) {
          _set('class_id', x);
          v['section_id'] = '';
          run(_meta);
        }, required: true),
        pick(
            'Section',
            v['section_id'] ?? '',
            choicesFrom([
              for (final s in J.list(meta['sections']))
                if (s['class_id'] == null ||
                    '${s['class_id']}' == v['class_id'])
                  s
            ], 'section_name|name'),
            (x) => _set('section_id', x),
            required: true),
        pick('Subject', v['subject_id'] ?? '',
            choicesFrom(J.list(meta['subjects']), 'name'), (x) {
          _set('subject_id', x);
          run(_meta);
        }, required: true),
        if (J.list(meta['lessons']).isNotEmpty)
          pick('Lesson plan', v['lesson_plan_id'] ?? '',
              choicesFrom(J.list(meta['lessons']), 'topic|name'), (x) {
            _set('lesson_plan_id', x);
            final l = J
                .list(meta['lessons'])
                .where((l) => '${l['id']}' == x)
                .firstOrNull;
            if (l != null) {
              v['topic'] =
                  joinText([J.str(l, 'topic'), J.str(l, 'subtopic')], ' — ');
              version++;
            }
          }),
        if (J.list(meta['syllabusItems']).isNotEmpty)
          pick('Syllabus unit', v['syllabus_item_id'] ?? '',
              choicesFrom(J.list(meta['syllabusItems']), 'unitTitle|name'),
              (x) {
            _set('syllabus_item_id', x);
            final u = J
                .list(meta['syllabusItems'])
                .where((l) => '${l['id']}' == x)
                .firstOrNull;
            if (u != null) {
              v['chapter_unit'] = joinText(
                  [J.str(u, 'unitNumber'), J.str(u, 'unitTitle')], ' - ');
              v['topic'] = J.str(u, 'topics') ?? v['topic'] ?? '';
              version++;
            }
          }),
        for (final (k, label) in const [
          ('chapter_unit', 'Chapter / unit'),
          ('topic', 'Lesson / topic checked')
        ])
          Padding(
              padding: const EdgeInsets.only(bottom: Space.l),
              child: entry('$version-$k', label, v[k] ?? '', (x) => v[k] = x)),
        pick(
            'Work type',
            v['work_type']!,
            sameChoices([
              'Notebook',
              'Classwork',
              'Homework',
              'Worksheet',
              'Practical File',
              'Project Work'
            ]),
            (x) => _set('work_type', x),
            required: true),
        dateField('Checked on', v['check_date']!, (x) => _set('check_date', x)),
        entry('$version-gr', 'General remarks', v['general_remarks'] ?? '',
            (x) => v['general_remarks'] = x,
            lines: 3),
        const SizedBox(height: Space.l),
        OutlinedButton(
            onPressed: busy ||
                    (v['class_id'] ?? '').isEmpty ||
                    (v['section_id'] ?? '').isEmpty
                ? null
                : () => run(_students),
            child: Text(entries.isEmpty ? 'Load students' : 'Reload students')),
        for (final e in entries) ...[
          SectionTitle(e['name'] ?? 'Student'),
          pick('Status', e['status'], _statuses, (x) {
            dirty = true;
            e['status'] = x;
          }, required: true),
          if (e['status'] != 'checked')
            entry('$version-${e['student_id']}', 'Remarks', e['remarks'] ?? '',
                (x) => e['remarks'] = x),
        ],
      ],
      bottom: Row(children: [
        Expanded(
            child: OutlinedButton(
                onPressed: busy ? null : () => _finish('draft'),
                child: const Text('Save draft'))),
        const SizedBox(width: Space.s),
        Expanded(
            child: go('Complete', () => _finish('completed'),
                icon: Icons.check_rounded)),
      ]));
}

// ------------------------------- syllabus breakdown and admission syllabus

/// Both editors are a header plus an ordered list of rows.
class SyllabusPage extends StatefulWidget {
  final bool admission;
  final String role;
  const SyllabusPage({super.key, required this.admission, this.role = ''});
  @override
  State<SyllabusPage> createState() => _SyllabusState();
}

class _SyllabusState extends FlowState<SyllabusPage> {
  List<Json>? rows;
  String status = '';

  String get _base =>
      widget.admission ? '/admission-syllabus' : '/syllabus-breakdowns';

  @override
  Future<void> init() async => rows = await fetchRows(
      widget.admission ? _base : '$_base/my',
      {if (status.isNotEmpty) 'status': status});

  Future<void> _edit([Json? r]) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _SyllabusEditor(
            admission: widget.admission, id: r == null ? null : '${r['id']}')));
    if (ok == true) await run(init);
  }

  @override
  Widget build(BuildContext context) => flow(
      widget.admission ? 'Admission Syllabus' : 'Syllabus Breakdown',
      [
        if (widget.admission)
          pick('Status', status,
              plainChoices(['DRAFT', 'SUBMITTED', 'APPROVED', 'REJECTED']),
              (v) {
            status = v;
            run(init);
          }),
        if (rows?.isEmpty ?? false)
          EmptyState(
              title: 'Nothing here yet',
              message: widget.admission
                  ? 'Create the entrance syllabus for a class and subject.'
                  : 'Plan your subject unit by unit, then submit it for approval.'),
        for (final r in rows ?? const <Json>[])
          () {
            final st = (J.str(r, 'status') ?? 'DRAFT').toUpperCase();
            final open = !const {'APPROVED', 'SUBMITTED'}.contains(st);
            final canSubmit = open &&
                (widget.admission ||
                    AppRoles.normalize(widget.role) == AppRoles.teacher);
            return TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(r, 'title') ??
                            joinText([
                              J.str(r,
                                  'Class.class_name|class.class_name|class.name|ApplyingClass.class_name'),
                              J.str(r, 'Subject.name|subject.name')
                            ]),
                        joinText([
                          J.str(r, 'ApplyingClass.class_name'),
                          J.str(r, 'Subject.name|subject.name'),
                          J.str(r, 'academicSession|academic_session'),
                          if (J.str(r, 'term') case final String t)
                            J.humanize(t.toLowerCase())
                        ]),
                        status: st),
                    if (J.str(r, 'returnReason|return_reason')
                        case final String why)
                      Text('Returned: $why',
                          style: TextStyle(color: context.tpis.danger)),
                    Wrap(children: [
                      if (open)
                        TextButton(
                            onPressed: () => _edit(r),
                            child: const Text('Edit')),
                      if (canSubmit)
                        TextButton(
                            onPressed: () async {
                              if (await confirm(context,
                                  title: 'Submit for approval?',
                                  message:
                                      'You cannot edit it unless it is returned.',
                                  action: 'Submit')) {
                                await run(() async {
                                  await Api.post('$_base/${r['id']}/submit');
                                  await init();
                                }, done: 'Submitted');
                              }
                            },
                            child: const Text('Submit')),
                      if (!widget.admission)
                        TextButton(
                            onPressed: () => openRemoteDocument(
                                context, '$_base/${r['id']}/pdf',
                                title: 'Syllabus ${r['id']}'),
                            child: const Text('PDF')),
                    ]),
                  ]),
            );
          }(),
      ],
      onRefresh: init,
      floating: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New syllabus')));
}

class _SyllabusEditor extends StatefulWidget {
  final bool admission;
  final String? id;
  const _SyllabusEditor({required this.admission, this.id});
  @override
  State<_SyllabusEditor> createState() => _SyllabusEditorState();
}

class _SyllabusEditorState extends FlowState<_SyllabusEditor> {
  /// camelCase key sent, label, long text, number.
  static const _unit = [
    ('unitNumber', 'Unit no.', false, false),
    ('unitTitle', 'Unit / chapter title', false, false),
    ('topics', 'Topics', true, false),
    ('subtopics', 'Sub-topics', true, false),
    ('periods', 'Periods', false, true),
    ('plannedMonth', 'Planned month', false, false),
    ('remarks', 'Remarks', false, false),
  ];
  static const _topic = [
    ('topic', 'Topic', false, false),
    ('subtopic', 'Sub-topic', false, false),
    ('weightage', 'Weightage', false, true),
    ('remarks', 'Remarks', false, false),
  ];
  static const _snake = {
    'unitNumber': 'unit_no|unit_number',
    'unitTitle': 'unit_title',
    'plannedMonth': 'planned_month',
    'plannedFrom': 'planned_from',
    'plannedTo': 'planned_to'
  };

  final v = <String, String>{'term': 'FULL_YEAR'};
  List<RChoice> pairs = [], classes = [], subjects = [];
  List<Json> rows = [{}];
  int version = 0;

  bool get _adm => widget.admission;
  String get _base => _adm ? '/admission-syllabus' : '/syllabus-breakdowns';
  List<(String, String, bool, bool)> get _cols => _adm ? _topic : _unit;

  Json _row(Json it) => {
        'id': it['id'],
        for (final (k, _, _, _) in _cols)
          k: J.str(it, '$k${_snake[k] == null ? '' : '|${_snake[k]}'}') ?? '',
        if (_adm) ...{
          'difficulty': (J.str(it, 'difficulty') ?? 'MEDIUM').toUpperCase(),
          'isActive': J.raw(it, 'is_active|isActive') == null ||
              J.truthy(J.raw(it, 'is_active|isActive')),
        } else
          for (final k in ['plannedFrom', 'plannedTo'])
            k: (J.str(it, '$k|${_snake[k]}') ?? '').split('T').first,
      };

  @override
  Future<void> init() async {
    if (_adm) {
      final r = await Future.wait([
        ResourceApi.options(m.classes),
        ResourceApi.options(const RSource(
            path: '/subjects', label: 'name', keys: ['data', 'subjects']))
      ]);
      classes = r[0];
      subjects = r[1];
    } else {
      pairs = [
        for (final a in await fetchRows(
            '/class-subject-syllabus-teachers/teacher/syllabus-assignments',
            const {},
            ['assignments', 'data']))
          RChoice(
              '${J.str(a, 'class_id|classId|class.id|Class.id')}:${J.str(a, 'subject_id|subjectId|subject.id|Subject.id')}',
              joinText([
                J.str(a, 'class.class_name|Class.class_name'),
                J.str(a, 'subject.name|Subject.name')
              ]))
      ];
    }
    if (widget.id == null) return;
    final d = await fetchMap('$_base/${widget.id}');
    final b = d['data'] is Map ? J.map(d['data']) : d;
    v
      ..['session'] = J.str(b, 'academicSession|academic_session') ?? ''
      ..['term'] = J.str(b, 'term') ?? 'FULL_YEAR'
      ..['pair'] =
          '${J.str(b, 'classId|class_id')}:${J.str(b, 'subjectId|subject_id')}'
      ..['class'] = J.str(b, 'applyingClassId|applying_class_id') ?? ''
      ..['base'] = J.str(b, 'baseClassId|base_class_id') ?? ''
      ..['subject'] = J.str(b, 'subjectId|subject_id') ?? ''
      ..['book'] = J.str(b, 'bookReference|book_reference') ?? ''
      ..['objectives'] = J.str(b, 'objectives') ?? ''
      ..['title'] = J.str(b, 'title') ?? ''
      ..['description'] = J.str(b, 'description') ?? '';
    final items =
        J.list(b['Items'] ?? b['items'] ?? b['SyllabusBreakdownItems']);
    if (items.isNotEmpty) rows = [for (final i in items) _row(i)];
    version++;
  }

  Future<void> _ai() async {
    final f = await ResourceApi.pick(RAccept.document);
    if (f == null) return;
    await run(() async {
      final p = v['pair']!.split(':');
      final r = J.map(await Api.send('POST', '$_base/ai-analyze', body: {
        'classId': p[0],
        'subjectId': p[1],
        'academicSession': v['session'] ?? '',
        'term': v['term']
      }, files: [
        ApiFile('syllabus_document', f.name, f.bytes)
      ]));
      final units = J.list(r['units']);
      if (units.isEmpty) {
        throw const ApiException(
            'No units were found. Try a clearer scan or PDF.');
      }
      rows = [
        for (final u in units)
          {..._row(u), 'id': null, 'plannedFrom': '', 'plannedTo': ''}
      ];
      v['book'] = J.str(r, 'book_reference') ?? v['book'] ?? '';
      v['objectives'] = J.str(r, 'objectives') ?? v['objectives'] ?? '';
      version++;
      dirty = true;
    }, done: 'Draft ready. Check every unit before saving.');
  }

  String? _or(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();

  Future<void> _submit() async {
    final required = _adm ? 'topic' : 'unitTitle';
    if (_adm
        ? _or(v['class']) == null || _or(v['subject']) == null
        : _or(v['pair']) == null) {
      throw const ApiException('Choose the class and subject.');
    }
    if (rows.any((r) => _or(r[required]) == null)) {
      throw ApiException('Every row needs a ${_adm ? 'topic' : 'unit title'}.');
    }
    final items = [
      for (final (i, r) in rows.indexed)
        {
          ...r,
          for (final (k, _, _, number) in _cols)
            k: number ? num.tryParse(r[k] ?? '') : _or(r[k]),
          if (!_adm) ...{
            'plannedFrom': _or(r['plannedFrom']),
            'plannedTo': _or(r['plannedTo'])
          },
          'sequence': i + 1
        }
    ];
    await Api.post(_base, {
      'academicSession': _or(v['session']),
      'items': items,
      if (_adm) ...{
        'schoolId': null,
        'applyingClassId': idOf(v['class']),
        'baseClassId': idOf(v['base']),
        'subjectId': idOf(v['subject']),
        'title': _or(v['title']),
        'description': _or(v['description'])
      } else ...{
        'classId': idOf(v['pair']!.split(':').first),
        'subjectId': idOf(v['pair']!.split(':').last),
        'term': v['term'],
        'bookReference': _or(v['book']),
        'objectives': _or(v['objectives'])
      }
    });
    dirty = false;
  }

  Widget _text(String k, String label, [int lines = 1]) => Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: entry('$version-$k', label, v[k] ?? '', (x) => v[k] = x,
          lines: lines));

  @override
  Widget build(BuildContext context) => flow(
      widget.id == null ? 'New Syllabus' : 'Edit Syllabus',
      [
        if (_adm) ...[
          pick('Applying class', v['class'] ?? '', classes,
              (x) => v['class'] = x,
              required: true),
          pick('Base class', v['base'] ?? '', classes, (x) => v['base'] = x),
          pick('Subject', v['subject'] ?? '', subjects, (x) => v['subject'] = x,
              required: true),
          _text('session', 'Academic session (e.g. 2027-28)'),
          _text('title', 'Title'),
          _text('description', 'Description', 4),
        ] else ...[
          pick('Class & subject', v['pair'] ?? '', pairs, (x) => v['pair'] = x,
              required: true),
          pick('Term', v['term']!, _terms, (x) => v['term'] = x,
              required: true),
          _text('session', 'Academic session (e.g. 2026-27)'),
          _text('book', 'Book reference'),
          _text('objectives', 'Objectives', 4),
          OutlinedButton.icon(
              onPressed: busy || (v['pair'] ?? '').isEmpty ? null : _ai,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Fill units from a PDF or photo with AI')),
        ],
        for (final (i, r) in rows.indexed) ...[
          Row(children: [
            Expanded(
                child: SectionTitle('${_adm ? 'Topic' : 'Unit'} ${i + 1}')),
            if (rows.length > 1)
              IconButton(
                  tooltip: 'Remove',
                  onPressed: () => setState(() {
                        dirty = true;
                        rows.removeAt(i);
                        version++;
                      }),
                  icon: const Icon(Icons.delete_outline_rounded)),
          ]),
          for (final (k, label, long, number) in _cols)
            Padding(
                padding: const EdgeInsets.only(bottom: Space.m),
                child: entry(
                    '$version-$i-$k', label, r[k] ?? '', (x) => r[k] = x,
                    lines: long ? 4 : 1, number: number)),
          if (_adm) ...[
            pick('Difficulty', r['difficulty'] ??= 'MEDIUM',
                plainChoices(['EASY', 'MEDIUM', 'HARD']), (x) {
              dirty = true;
              r['difficulty'] = x;
            }, required: true),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: r['isActive'] ??= true,
                onChanged: (x) => setState(() {
                      dirty = true;
                      r['isActive'] = x;
                    })),
          ] else ...[
            dateField('Planned from', r['plannedFrom'] ?? '', (x) {
              dirty = true;
              r['plannedFrom'] = x;
            }),
            dateField('Planned to', r['plannedTo'] ?? '', (x) {
              dirty = true;
              r['plannedTo'] = x;
            }),
          ],
        ],
        TextButton.icon(
            onPressed: () => setState(() {
                  dirty = true;
                  rows.add({});
                }),
            icon: const Icon(Icons.add_rounded),
            label: Text(_adm ? 'Add topic' : 'Add unit')),
      ],
      bottom: go('Save', () async {
        if (await run(_submit, done: 'Syllabus saved') && mounted) {
          Navigator.pop(this.context, true);
        }
      }, icon: Icons.save_rounded));
}

// -------------------------------------------------------- learning resources

/// Opens a link or uploaded file from the server.
Future<void> openLink(BuildContext context, String raw, String title) async {
  if (raw.isEmpty) return;
  final uri = Uri.tryParse(raw);
  final own = uri != null &&
      (!uri.hasScheme || uri.host == Uri.parse(Constants.apiBase).host);
  if (own) {
    final path = uri.hasScheme ? uri.path : raw;
    return openRemoteDocument(context, path.startsWith('/') ? path : '/$path',
        title: title, fallbackExtension: raw.split('.').last.toLowerCase());
  }
  if (uri == null || !const {'https', 'http'}.contains(uri.scheme)) return;
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    toast(context, 'No app can open this link.', error: true);
  }
}

class LearningResourcesPage extends StatefulWidget {
  final String role;
  const LearningResourcesPage({super.key, required this.role});
  @override
  State<LearningResourcesPage> createState() => _ResourcesState();
}

class _ResourcesState extends FlowState<LearningResourcesPage> {
  List<Json>? rows;
  String q = '';
  bool get _student => AppRoles.normalize(widget.role) == AppRoles.student;

  @override
  Future<void> init() async => rows = await fetchRows(
      _student ? '/learning-resources/my' : '/learning-resources',
      const {},
      ['resources', 'data', 'rows']);

  Future<void> _create() async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const _ResourceEditor()));
    if (ok == true) await run(init);
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rows ?? const <Json>[])
        if (q.isEmpty ||
            '${r['title']} ${r['chapter_unit']} ${J.str(r, 'subject.name|Subject.name|subject_name')}'
                .toLowerCase()
                .contains(q))
          r
    ];
    return flow(
        'Study Material',
        [
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Title, subject or chapter',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          const SizedBox(height: Space.m),
          if (rows != null && shown.isEmpty)
            EmptyState(
                icon: Icons.menu_book_rounded,
                title: 'No study material',
                message: _student
                    ? 'Your teachers have not shared material yet.'
                    : 'Share notes, worksheets, files and links with classes.'),
          for (final r in shown)
            TCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cardTitle(
                        context,
                        J.str(r, 'title') ?? 'Material',
                        joinText([
                          J.str(r, 'material_type'),
                          J.str(r, 'subject.name|Subject.name|subject_name'),
                          J.str(r, 'chapter_unit')
                        ]),
                        status: _student ? null : J.str(r, 'status')),
                    if (J.str(r, 'description') case final String d)
                      Padding(
                          padding: const EdgeInsets.only(top: Space.s),
                          child: Text(d)),
                    for (final f in J.list(r['files']))
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.description_rounded),
                          title: Text(J.str(f, 'file_name') ?? 'File'),
                          onTap: () => openLink(
                              context,
                              J.str(f, 'file_url') ?? '',
                              J.str(f, 'file_name') ?? 'File')),
                    for (final l in J.list(r['links']))
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.link_rounded),
                          title: Text(J.str(l, 'title|url') ?? 'Link'),
                          onTap: () => openLink(context, J.str(l, 'url') ?? '',
                              J.str(l, 'title') ?? '')),
                    if (!_student)
                      Wrap(children: [
                        if (J.str(r, 'status') == 'draft')
                          TextButton(
                              onPressed: () => run(() async {
                                    await Api.post(
                                        '/learning-resources/${r['id']}/publish');
                                    await init();
                                  }, done: 'Published'),
                              child: const Text('Publish')),
                        TextButton(
                            onPressed: () async {
                              if (await confirm(context,
                                  title: 'Delete this material?',
                                  action: 'Delete',
                                  destructive: true)) {
                                await run(() async {
                                  await Api.delete(
                                      '/learning-resources/${r['id']}');
                                  await init();
                                }, done: 'Deleted');
                              }
                            },
                            child: const Text('Delete')),
                      ]),
                  ]),
            ),
        ],
        onRefresh: init,
        floating: _student
            ? null
            : FloatingActionButton.extended(
                onPressed: _create,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add material')));
  }
}

class _ResourceEditor extends StatefulWidget {
  const _ResourceEditor();
  @override
  State<_ResourceEditor> createState() => _ResourceEditorState();
}

class _ResourceEditorState extends FlowState<_ResourceEditor> {
  final v = <String, String>{'material_type': 'Notes', 'notify': 'true'};
  List<RChoice> classes = [], subjects = [];
  List<Json> sections = [];
  final audiences = <(String, String)>[];
  final files = <PickedFile>[];
  final links = <Json>[];

  @override
  Future<void> init() async {
    final r = await Future.wait([
      ResourceApi.options(m.classes),
      ResourceApi.options(const RSource(
          path: '/subjects', label: 'name', keys: ['data', 'subjects']))
    ]);
    classes = r[0];
    subjects = r[1];
    sections = await fetchRows('/sections', const {}, ['data', 'sections']);
  }

  String _label((String, String) a) => joinText([
        classes.where((c) => c.value == a.$1).firstOrNull?.label,
        a.$2.isEmpty
            ? 'All sections'
            : J.str(
                sections.where((s) => '${s['id']}' == a.$2).firstOrNull ?? {},
                'section_name')
      ]);

  Future<void> _save(String status) async {
    final ok = await run(() async {
      if ((v['title'] ?? '').trim().isEmpty) {
        throw const ApiException('Enter a title.');
      }
      if (audiences.isEmpty) {
        throw const ApiException('Add at least one class.');
      }
      if (files.isEmpty && links.isEmpty) {
        throw const ApiException('Add a file or a link.');
      }
      await Api.send('POST', '/learning-resources', body: {
        'title': v['title']!.trim(),
        'description': (v['description'] ?? '').trim(),
        'material_type': v['material_type'],
        'chapter_unit': (v['chapter'] ?? '').trim(),
        if ((v['subject'] ?? '').isNotEmpty) 'subject_id': v['subject'],
        'status': status,
        'notify_students': v['notify'],
        'audiences': [
          for (final a in audiences)
            {'class_id': idOf(a.$1), 'section_id': idOf(a.$2)}
        ],
        'links': links
      }, files: [
        for (final f in files) ApiFile('files', f.name, f.bytes)
      ]);
      dirty = false;
    }, done: status == 'published' ? 'Published' : 'Draft saved');
    if (ok && mounted) Navigator.pop(context, true);
  }

  Widget _text(String k, String label, [int lines = 1]) => Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: entry(k, label, '', (x) => v[k] = x, lines: lines));

  @override
  Widget build(BuildContext context) => flow(
      'Add Material',
      [
        _text('title', 'Title *'),
        _text('description', 'Description', 4),
        pick(
            'Type',
            v['material_type']!,
            sameChoices([
              'Notes',
              'Worksheet',
              'Revision Material',
              'Sample Paper',
              'Question Bank',
              'Presentation',
              'Video Resource',
              'Reference Material',
              'Other'
            ]),
            (x) => v['material_type'] = x,
            required: true),
        pick('Subject', v['subject'] ?? '', subjects, (x) => v['subject'] = x),
        _text('chapter', 'Chapter / unit'),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notify students'),
            value: v['notify'] == 'true',
            onChanged: (x) => setState(() => v['notify'] = '$x')),
        const SectionTitle('Who can see it'),
        pick('Class', v['cls'] ?? '', classes, (x) {
          v['cls'] = x;
          v['sec'] = '';
        }),
        pick(
            'Section (blank for all)',
            v['sec'] ?? '',
            choicesFrom([
              for (final s in sections)
                if (s['class_id'] == null || '${s['class_id']}' == v['cls']) s
            ], 'section_name'),
            (x) => v['sec'] = x),
        OutlinedButton(
            onPressed: (v['cls'] ?? '').isEmpty
                ? null
                : () => setState(() {
                      final a = (v['cls']!, v['sec'] ?? '');
                      if (!audiences.contains(a)) audiences.add(a);
                      dirty = true;
                    }),
            child: const Text('Add class')),
        Wrap(spacing: Space.s, children: [
          for (final a in audiences)
            InputChip(
                label: Text(_label(a)),
                onDeleted: () => setState(() => audiences.remove(a)))
        ]),
        const SectionTitle('Files and links'),
        for (final f in files)
          ListTile(
              leading: const Icon(Icons.description_rounded),
              title: Text(f.name),
              trailing: IconButton(
                  tooltip: 'Remove ${f.name}',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => files.remove(f)))),
        for (final l in links)
          ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text('${l['title'] ?? l['url']}'),
              trailing: IconButton(
                  tooltip: 'Remove link',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => links.remove(l)))),
        Wrap(spacing: Space.s, children: [
          OutlinedButton.icon(
              onPressed: () => run(() async {
                    final f = await ResourceApi.pick(RAccept.any);
                    if (f != null) {
                      files.add(f);
                      dirty = true;
                    }
                  }),
              icon: const Icon(Icons.attach_file_rounded),
              label: const Text('Add file')),
          OutlinedButton.icon(
              onPressed: () async {
                if (await openForm(context,
                    title: 'Add link',
                    submit: 'Add',
                    fields: [
                      textField('title', 'Title'),
                      textField('url', 'Address (https://…)', required: true),
                    ], onSubmit: (x, _) async {
                  final u = Uri.tryParse((x['url'] ?? '').trim());
                  if (u == null ||
                      !const {'http', 'https'}.contains(u.scheme)) {
                    throw const ApiException('Links must start with https://');
                  }
                  links.add({'title': x['title'] ?? '', 'url': '$u'});
                })) {
                  setState(() => dirty = true);
                }
              },
              icon: const Icon(Icons.link_rounded),
              label: const Text('Add link')),
        ]),
      ],
      bottom: Row(children: [
        Expanded(
            child: OutlinedButton(
                onPressed: busy ? null : () => _save('draft'),
                child: const Text('Save draft'))),
        const SizedBox(width: Space.s),
        Expanded(
            child: go('Publish', () => _save('published'),
                icon: Icons.publish_rounded)),
      ]));
}
