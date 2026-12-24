import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

const _base = '/admission-assessments';

class AdmissionAssessmentsPage extends StatefulWidget {
  const AdmissionAssessmentsPage({super.key});
  @override
  State<AdmissionAssessmentsPage> createState() => _ListState();
}

class _ListState extends FlowState<AdmissionAssessmentsPage> {
  List<Json>? rows;

  @override
  Future<void> init() async =>
      rows = await fetchRows(_base, const {}, ['assessments', 'data']);

  Future<void> _edit([Json? r]) async {
    if (await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (_) => _Editor(id: r == null ? null : '${r['id']}'))) ==
        true) {
      await run(init);
    }
  }

  Future<void> _attempts(Json r) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => _Attempts('${r['id']}')));

  Future<void> _login() async {
    if (await openForm(context,
        title: 'Candidate Login',
        message: 'Creates a sign-in for a candidate taking the test.',
        submit: 'Create',
        fields: [
          textField('name', 'Name', required: true),
          textField('username', 'Username', required: true),
          textField('email', 'Email', kind: RKind.email),
          textField('password', 'Password',
              required: true, kind: RKind.password),
          textField('admission_number', 'Admission number'),
        ],
        onSubmit: (v, _) => Api.post('$_base/create-student-login', v))) {
      if (mounted) toast(context, 'Login created');
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Admission Assessments',
      [
        if (rows?.isEmpty ?? false)
          const EmptyState(
              title: 'No entrance tests',
              message: 'Write questions yourself or draft them with AI.'),
        for (final r in rows ?? const <Json>[])
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      J.str(r, 'title') ?? 'Assessment',
                      joinText([
                        J.str(r, 'applyingClass.class_name'),
                        J.str(r, 'subject.name'),
                        J.humanize((J.str(r, 'type') ?? '').toLowerCase()),
                        if (J.str(r, 'totalMarks|total_marks')
                            case final String m)
                          '$m marks'
                      ]),
                      status: J.str(r, 'status')),
                  Wrap(children: [
                    if (J.token(r, 'status') == 'draft') ...[
                      TextButton(
                          onPressed: () => _edit(r), child: const Text('Edit')),
                      TextButton(
                          onPressed: () async {
                            if (await confirm(context,
                                title: 'Publish this test?',
                                message: 'Candidates can then take it.',
                                action: 'Publish')) {
                              await run(() async {
                                await Api.post('$_base/${r['id']}/publish');
                                await init();
                              }, done: 'Published');
                            }
                          },
                          child: const Text('Publish')),
                    ],
                    TextButton(
                        onPressed: () => _attempts(r),
                        child: const Text('Results')),
                    for (final (label, answers) in const [
                      ('Paper', false),
                      ('Answer key', true)
                    ])
                      TextButton(
                          onPressed: () => openRemoteDocument(
                              context, '$_base/${r['id']}/pdf',
                              query: answers ? const {'answers': '1'} : null,
                              title: '$label ${r['id']}'),
                          child: Text(label)),
                    TextButton(
                        onPressed: () async {
                          if (await confirm(context,
                              title: 'Delete this assessment?',
                              action: 'Delete',
                              destructive: true)) {
                            await run(() async {
                              await Api.delete('$_base/${r['id']}');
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
      actions: [
        IconButton(
            tooltip: 'Create candidate login',
            onPressed: _login,
            icon: const Icon(Icons.person_add_rounded))
      ],
      floating: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New test')));
}

class _Attempts extends StatefulWidget {
  final String id;
  const _Attempts(this.id);
  @override
  State<_Attempts> createState() => _AttemptsState();
}

class _AttemptsState extends FlowState<_Attempts> {
  Json analytics = {};
  List<Json>? rows;

  @override
  Future<void> init() async {
    final d = await fetchMap('$_base/${widget.id}/analytics');
    analytics = J.map(d['analytics'] ?? d['summary'] ?? d);
    rows = await fetchRows(
        '$_base/${widget.id}/attempts', const {}, ['attempts', 'data']);
  }

  @override
  Widget build(BuildContext context) => flow(
      'Test Results',
      [
        TileGrid(children: [
          for (final e in analytics.entries)
            if (e.value is num)
              StatTile(
                  label: J.humanize(e.key),
                  value: '${e.value}',
                  icon: Icons.insights_rounded)
        ]),
        if (rows?.isEmpty ?? false) const EmptyState(title: 'No attempts yet'),
        for (final r in rows ?? const <Json>[])
          TCard(
              child: cardTitle(
                  context,
                  J.str(r,
                          'user.name|student.name|candidate.name|candidate_name|name') ??
                      'Candidate',
                  joinText([
                    if (J.str(r,
                            'score|obtained_marks|obtainedMarks|marks_obtained')
                        case final String s)
                      'Score $s',
                    J.dayTime(r['submitted_at'] ?? r['submittedAt'],
                        fallback: '')
                  ]),
                  status: J.str(r, 'result|status'))),
      ],
      onRefresh: init);
}

/// One question while it is being edited.
class AssessmentQuestion {
  String type, question, answer, marks, difficulty, topic;
  List<String> options;
  int correct;
  AssessmentQuestion(
      {this.type = 'MCQ',
      this.question = '',
      this.answer = '',
      this.marks = '1',
      this.difficulty = 'MEDIUM',
      this.topic = '',
      List<String>? options,
      this.correct = 0})
      : options = options ?? ['', '', '', ''];

  factory AssessmentQuestion.from(Json q) {
    final raw = q['options'];
    final options = raw is List
        ? [
            for (final o in raw)
              o is Map
                  ? '${o['text'] ?? o['option'] ?? o['label'] ?? ''}'
                  : '$o'
          ]
        : <String>[];
    final type = (J.str(q, 'type|question_type') ?? 'MCQ').toUpperCase();
    final answer = J.str(q, 'answerKey|answer_key|answer|correctAnswer') ?? '';
    final at = J.number(q, 'correctIndex|correct_index')?.toInt() ??
        options.indexOf(answer);
    return AssessmentQuestion(
        type: type,
        question: J.str(q, 'question|question_text') ?? '',
        answer: answer,
        marks: J.str(q, 'marks') ?? '1',
        difficulty: (J.str(q, 'difficulty') ?? 'MEDIUM').toUpperCase(),
        topic: J.str(q, 'topic') ?? '',
        options: options.isEmpty ? null : options,
        correct: at < 0 ? 0 : at);
  }

  bool get objective => type == 'MCQ' || type == 'TRUE_FALSE';

  String? get problem {
    if (question.trim().isEmpty) return 'the question is empty';
    if ((num.tryParse(marks) ?? 0) <= 0) return 'marks must be more than zero';
    if (type == 'MCQ') {
      if (options.where((o) => o.trim().isNotEmpty).length < 2) {
        return 'add at least two options';
      }
      if (correct >= options.length || options[correct].trim().isEmpty) {
        return 'choose the correct option';
      }
    }
    return null;
  }

  Json toJson(int order) {
    final opts = type == 'TRUE_FALSE'
        ? ['True', 'False']
        : type == 'MCQ'
            ? [
                for (final o in options)
                  if (o.trim().isNotEmpty) o.trim()
              ]
            : <String>[];
    // Blank options are dropped, so the answer is found again by its text.
    final chosen = type == 'MCQ' ? options[correct].trim() : null;
    final index =
        objective ? (chosen == null ? correct : opts.indexOf(chosen)) : null;
    return {
      'sortOrder': order,
      'type': type,
      'question': question.trim(),
      'marks': num.tryParse(marks) ?? 1,
      'difficulty': difficulty,
      'topic': topic,
      'subtopic': '',
      'answerKey': index != null ? opts[index] : answer.trim(),
      'options': opts,
      'correctIndex': index
    };
  }
}

class _Editor extends StatefulWidget {
  final String? id;
  const _Editor({this.id});
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends FlowState<_Editor> {
  final v = <String, String>{
    'type': 'OBJECTIVE',
    'durationMinutes': '60',
    'passingMarks': '0',
    'maxAttempts': '1',
    'language': 'en',
    'difficulty': 'MEDIUM',
    'count': '10'
  };
  final flags = <String, bool>{
    'allowRetake': false,
    'shuffleQuestions': true,
    'shuffleOptions': true,
    'showResultInstantly': false
  };
  List<Json> syllabi = [];
  List<AssessmentQuestion> items = [];
  int version = 0;

  @override
  Future<void> init() async {
    syllabi = await fetchRows(
        '/admission-syllabus', const {}, ['data', 'syllabuses', 'rows']);
    if (widget.id == null) return;
    final d = await fetchMap('$_base/${widget.id}');
    final a = J.map(d['assessment'] ?? d['data'] ?? d);
    String? get(String k, String snake) => J.str(a, '$k|$snake');
    v['syllabus'] = get('admissionSyllabusId', 'admission_syllabus_id') ?? '';
    v['class'] = get('applyingClassId', 'applying_class_id') ?? '';
    v['subject'] = get('subjectId', 'subject_id') ?? '';
    for (final (k, s) in const [
      ('title', 'title'),
      ('description', 'description'),
      ('instructions', 'instructions'),
      ('type', 'type'),
      ('durationMinutes', 'duration_minutes'),
      ('passingMarks', 'passing_marks'),
      ('maxAttempts', 'max_attempts')
    ]) {
      v[k] = get(k, s) ?? v[k] ?? '';
    }
    for (final (k, s) in const [
      ('allowRetake', 'allow_retake'),
      ('shuffleQuestions', 'shuffle_questions'),
      ('shuffleOptions', 'shuffle_options'),
      ('showResultInstantly', 'show_result_instantly')
    ]) {
      flags[k] = J.truthy(J.raw(a, '$k|$s'));
    }
    items = [
      for (final q in J.list(a['items'] ?? a['Items'] ?? a['questions']))
        AssessmentQuestion.from(q)
    ];
    version++;
  }

  num get total => items.fold(0, (a, q) => a + (num.tryParse(q.marks) ?? 0));

  void _syllabus(String id) {
    v['syllabus'] = id;
    final s = syllabi.where((s) => '${s['id']}' == id).firstOrNull;
    if (s == null) return;
    v['class'] =
        J.str(s, 'applyingClassId|applying_class_id|ApplyingClass.id') ?? '';
    v['subject'] = J.str(s, 'subjectId|subject_id|Subject.id') ?? '';
  }

  void _check() {
    if ((v['class'] ?? '').isEmpty || (v['subject'] ?? '').isEmpty) {
      throw const ApiException('Choose an admission syllabus.');
    }
    if ((v['title'] ?? '').trim().isEmpty) {
      throw const ApiException('Enter a title.');
    }
  }

  Future<void> _ai() => run(() async {
        _check();
        final count = int.tryParse(v['count']!) ?? 10;
        final d =
            J.map(await Api.post('/api/ai/admission-assessment/questions', {
          'admissionSyllabusId': idOf(v['syllabus']),
          'applyingClassId': idOf(v['class']),
          'baseClassId': null,
          'subjectId': idOf(v['subject']),
          'title': v['title']!.trim(),
          'language': v['language'],
          'type': v['type'],
          'difficulty': v['difficulty'],
          'totalMarks': count,
          'questionCount': count,
          'academicSession': null
        }));
        final q = J.list(d['questions'] ?? d['items']);
        if (q.isEmpty) {
          throw const ApiException('No questions were returned. Try again.');
        }
        items.addAll(q.map(AssessmentQuestion.from));
        version++;
        dirty = true;
      }, done: 'Questions added. Check every answer before saving.');

  Future<void> _save() async {
    if (await run(() async {
          _check();
          if (items.isEmpty) throw const ApiException('Add a question.');
          for (final (i, q) in items.indexed) {
            if (q.problem case final String p) {
              throw ApiException('Question ${i + 1}: $p.');
            }
          }
          final pass = num.tryParse(v['passingMarks'] ?? '') ?? 0;
          if (pass > total) {
            throw ApiException('Passing marks cannot exceed $total.');
          }
          final body = {
            'schoolId': null,
            'admissionSyllabusId': idOf(v['syllabus']),
            'applyingClassId': idOf(v['class']),
            'baseClassId': null,
            'subjectId': idOf(v['subject']),
            'academicSession': null,
            'title': v['title']!.trim(),
            'description': v['description'] ?? '',
            'instructions': v['instructions'] ?? '',
            'type': v['type'],
            'durationMinutes': int.tryParse(v['durationMinutes'] ?? '') ?? 60,
            'totalMarks': total,
            'passingMarks': pass,
            'maxAttempts': int.tryParse(v['maxAttempts'] ?? '') ?? 1,
            ...flags,
            'items': [for (final (i, q) in items.indexed) q.toJson(i + 1)]
          };
          widget.id == null
              ? await Api.post(_base, body)
              : await Api.put('$_base/${widget.id}', body);
          dirty = false;
        }, done: 'Test saved') &&
        mounted) {
      Navigator.pop(context, true);
    }
  }

  Widget _text(String k, String label, {int lines = 1, bool number = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: Space.l),
          child: entry('$version-$k', label, v[k] ?? '', (x) => v[k] = x,
              lines: lines, number: number));

  @override
  Widget build(BuildContext context) => flow(
      widget.id == null ? 'New Admission Test' : 'Edit Admission Test',
      [
        pick(
            'Admission syllabus',
            v['syllabus'] ?? '',
            [
              for (final s in syllabi)
                RChoice(
                    '${s['id']}',
                    joinText([
                      J.str(s, 'title'),
                      J.str(s, 'ApplyingClass.class_name'),
                      J.str(s, 'Subject.name')
                    ]))
            ],
            _syllabus,
            required: true),
        _text('title', 'Title *'),
        _text('description', 'Description', lines: 3),
        _text('instructions', 'Instructions', lines: 4),
        pick(
            'Type',
            v['type']!,
            plainChoices(['OBJECTIVE', 'SUBJECTIVE', 'MIXED']),
            (x) => v['type'] = x,
            required: true),
        _text('durationMinutes', 'Minutes', number: true),
        _text('passingMarks', 'Passing marks', number: true),
        _text('maxAttempts', 'Attempts allowed', number: true),
        for (final (k, l) in const [
          ('allowRetake', 'Allow retakes'),
          ('shuffleQuestions', 'Shuffle questions'),
          ('shuffleOptions', 'Shuffle options'),
          ('showResultInstantly', 'Show the result immediately')
        ])
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l),
              value: flags[k]!,
              onChanged: (x) => setState(() {
                    dirty = true;
                    flags[k] = x;
                  })),
        Card(
          child: ExpansionTile(
              leading: const Icon(Icons.auto_awesome_rounded),
              title: const Text('Draft questions with AI'),
              childrenPadding: const EdgeInsets.all(Space.l),
              children: [
                _text('count', 'Number of questions', number: true),
                pick(
                    'Language',
                    v['language']!,
                    [
                      RChoice('en', 'English'),
                      RChoice('hi', 'Hindi'),
                      RChoice('pa', 'Punjabi')
                    ],
                    (x) => v['language'] = x,
                    required: true),
                pick(
                    'Difficulty',
                    v['difficulty']!,
                    plainChoices(['EASY', 'MEDIUM', 'HARD']),
                    (x) => v['difficulty'] = x,
                    required: true),
                go('Draft questions', _ai, icon: Icons.auto_awesome_rounded),
              ]),
        ),
        SectionTitle('${items.length} questions · $total marks'),
        for (final (i, q) in items.indexed) _question(i, q),
        TextButton.icon(
            onPressed: () => setState(() {
                  dirty = true;
                  items.add(AssessmentQuestion());
                }),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add question')),
      ],
      bottom: go('Save test', _save, icon: Icons.save_rounded));

  Widget _question(int i, AssessmentQuestion q) {
    String k(String s) => '$version-$i-$s';
    return TCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child:
                  Text('Question ${i + 1}', style: context.text.titleMedium)),
          IconButton(
              tooltip: 'Remove question ${i + 1}',
              onPressed: () => setState(() {
                    dirty = true;
                    items.removeAt(i);
                    version++;
                  }),
              icon: const Icon(Icons.delete_outline_rounded)),
        ]),
        pick('Type', q.type, [
          RChoice('MCQ', 'Multiple choice'),
          RChoice('TRUE_FALSE', 'True or false'),
          RChoice('FILL_BLANKS', 'Fill in the blanks'),
          RChoice('SHORT', 'Short answer'),
          RChoice('LONG', 'Long answer'),
          RChoice('MATCH', 'Match')
        ], (x) {
          dirty = true;
          q.type = x;
          q.correct = 0;
        }, required: true),
        entry(k('q'), 'Question', q.question, (x) => q.question = x, lines: 5),
        const SizedBox(height: Space.m),
        if (q.objective)
          RadioGroup<int>(
            groupValue: q.correct,
            onChanged: (x) => setState(() {
              dirty = true;
              q.correct = x ?? 0;
            }),
            child: Column(children: [
              for (final (o, text)
                  in (q.type == 'MCQ' ? q.options : const ['True', 'False'])
                      .indexed)
                Row(children: [
                  Radio<int>(value: o),
                  Expanded(
                      child: q.type == 'MCQ'
                          ? entry(k('o$o'), 'Option ${o + 1}', text,
                              (x) => q.options[o] = x)
                          : Text(text)),
                ]),
            ]),
          )
        else
          entry(k('a'), 'Answer', q.answer, (x) => q.answer = x, lines: 4),
        const SizedBox(height: Space.m),
        entry(k('m'), 'Marks', q.marks, (x) => setState(() => q.marks = x),
            number: true),
        const SizedBox(height: Space.m),
        entry(k('t'), 'Topic', q.topic, (x) => q.topic = x),
      ]),
    );
  }
}
