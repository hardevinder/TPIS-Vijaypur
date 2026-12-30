import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';

class StudentAssignmentsScreen extends StatefulWidget {
  const StudentAssignmentsScreen({super.key});
  @override
  State<StudentAssignmentsScreen> createState() =>
      _StudentAssignmentsScreenState();
}

class _StudentAssignmentsScreenState extends State<StudentAssignmentsScreen> {
  String _q = '', _status = 'all';

  static Future<List<Json>> _load() async {
    final rows = J.rows(await Api.get('/student-assignments/student'),
        const ['assignments', 'data', 'rows']);
    int rank(Json a) => const {'overdue': 0, 'pending': 1}[_statusOf(a)] ?? 2;
    final far = DateTime(9999);
    return rows
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        // Work still to do: nearest first. Finished work: newest first.
        final x = _due(a) ?? far, y = _due(b) ?? far;
        return rank(a) == 2 ? y.compareTo(x) : x.compareTo(y);
      });
  }

  static Json _mine(Json a) =>
      J.list(a['StudentAssignments']).firstOrNull ?? const {};
  static DateTime? _due(Json a) => J.date(J.raw(_mine(a), 'dueDate|due_date'));

  static String _statusOf(Json a) {
    final s = J.token(_mine(a), 'status');
    final due = _due(a);
    if (s != 'submitted' &&
        s != 'graded' &&
        due != null &&
        DateUtils.dateOnly(due).isBefore(DateUtils.dateOnly(DateTime.now()))) {
      return 'overdue';
    }
    return s.isEmpty ? 'pending' : s;
  }

  Future<void> _video(String url) async {
    final uri = Uri.tryParse(url);
    var ok = false;
    try {
      ok = uri != null &&
          (uri.isScheme('https') || uri.isScheme('http')) &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      toast(context, 'The video link could not be opened.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Assignments')),
        body: AsyncView<List<Json>>(
          load: _load,
          errorText: friendlyError,
          builder: (context, all, reload) {
            if (all.isEmpty) {
              return FamilyPage(onRefresh: reload, children: const [
                EmptyState(
                    icon: Icons.assignment_rounded,
                    title: 'No assignments yet',
                    message: 'Work set by teachers appears here.')
              ]);
            }
            final count = <String, int>{};
            for (final a in all) {
              count.update(_statusOf(a), (n) => n + 1, ifAbsent: () => 1);
            }
            final q = _q.trim().toLowerCase();
            final rows = [
              for (final a in all)
                if ((_status == 'all' || _statusOf(a) == _status) &&
                    '${a['title']} ${a['content']} ${J.str(a, 'subject.name')}'
                        .toLowerCase()
                        .contains(q))
                  a
            ];
            return FamilyPage(onRefresh: reload, children: [
              PageHero(
                title: '${(count['pending'] ?? 0) + (count['overdue'] ?? 0)}'
                    ' to do',
                subtitle: '${all.length} assignments in all',
                icon: Icons.assignment_rounded,
                child: HeroFigures({
                  'Overdue': '${count['overdue'] ?? 0}',
                  'Submitted': '${count['submitted'] ?? 0}',
                  'Graded': '${count['graded'] ?? 0}',
                }),
              ),
              const SizedBox(height: Space.m),
              TextField(
                  onChanged: (v) => setState(() => _q = v),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                      hintText: 'Search assignments',
                      prefixIcon: Icon(Icons.search_rounded))),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s),
                child: Wrap(spacing: Space.s, children: [
                  for (final s in {'all', ...count.keys, _status})
                    ChoiceChip(
                        label: Text(J.humanize(s)),
                        showCheckmark: false,
                        selected: _status == s,
                        onSelected: (_) => setState(() => _status = s)),
                ]),
              ),
              if (rows.isEmpty)
                const EmptyState(
                    icon: Icons.search_off_rounded, title: 'Nothing matches'),
              for (final a in rows) _card(context, a),
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, Json a) {
    final status = _statusOf(a);
    final video = J.str(a, 'youtubeUrl|youtube_url');
    final mark = J.str(_mine(a), 'grade|marks');
    final remark = J.str(_mine(a), 'remarks|feedback');
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(J.str(a, 'title') ?? 'Assignment',
                        style: context.text.titleSmall),
                    Text(
                        [
                          J.str(a, 'subject.name'),
                          J.str(a, 'Teacher.name'),
                          if (_due(a) != null) 'Due ${J.day(_due(a))}',
                        ].whereType<String>().join(' · '),
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                  ]),
            ),
            const SizedBox(width: Space.s),
            StatusPill(J.humanize(status)),
          ]),
          if (J.str(a, 'content') case final String text) ...[
            const SizedBox(height: Space.s),
            Text(text),
          ],
          if (mark != null || remark != null) ...[
            const SizedBox(height: Space.s),
            ToneNote(
                Icons.grade_rounded,
                [if (mark != null) 'Marks: $mark', if (remark != null) remark]
                    .join('\n'),
                tone: Tone.success),
          ],
          for (final f in J.list(a['AssignmentFiles']))
            if (J.str(f, 'filePath|file_path|url') case final String url)
              AttachmentButton(
                  url: url,
                  name: J.str(f, 'fileName|file_name|name') ??
                      url.split('/').last),
          if (video != null)
            TextButton.icon(
                onPressed: () => _video(video),
                icon: const Icon(Icons.play_circle_rounded),
                label: const Text('Watch video')),
        ]),
      ),
    );
  }
}
