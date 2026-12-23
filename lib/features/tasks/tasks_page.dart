import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/resource_form.dart';
import '../resources/resource_spec.dart';

final _taskFields = [
  const RField(key: 'title', label: 'Title', required: true),
  const RField(key: 'notes', label: 'Notes', kind: RKind.multiline),
  RField(
      key: 'kind',
      label: 'Type',
      required: true,
      kind: RKind.select(plainChoices(['task', 'reminder', 'note']))),
  RField(
      key: 'priority',
      label: 'Priority',
      required: true,
      kind: RKind.select(plainChoices(['low', 'normal', 'high']))),
  const RField(key: 'dueAt', label: 'Due date', kind: RKind.date),
  const RField(key: 'pinned', label: 'Pin to top', kind: RKind.flag),
];

/// The user's own tasks and reminders, shared with the web portal
/// (`/api/me/tasks`).
class TasksPage extends StatefulWidget {
  final bool embedded;
  const TasksPage({super.key, this.embedded = false});
  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final _choices = ChoiceStore();
  String _filter = 'open';
  int _version = 0;

  @override
  void dispose() {
    _choices.dispose();
    super.dispose();
  }

  Future<void> _edit([Json? task]) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        settings: const RouteSettings(name: '/task-form'),
        builder: (_) => ResourceFormPage(
              title: task == null ? 'New task' : 'Edit task',
              fields: _taskFields,
              choices: _choices,
              editing: task != null,
              draftKey: task == null ? '/my-tasks' : null,
              initial: {
                'kind': J.str(task ?? {}, 'kind') ?? 'task',
                'priority': J.str(task ?? {}, 'priority') ?? 'normal',
                if (task != null) ...{
                  'title': J.str(task, 'title') ?? '',
                  'notes': J.str(task, 'notes') ?? '',
                  'dueAt': J.date(task['dueAt']) == null
                      ? ''
                      : J.iso(J.date(task['dueAt'])!),
                  'pinned': '${task['pinned'] == true}',
                }
              },
              onSubmit: (values, _) async {
                final body = _body(values);
                task == null
                    ? await Api.post('/api/me/tasks', body)
                    : await Api.patch('/api/me/tasks/${task['id']}', body);
              },
            )));
    if (ok == true) setState(() => _version++);
  }

  static Map<String, dynamic> _body(Map<String, String> v) => {
        'title': (v['title'] ?? '').trim(),
        'notes': (v['notes'] ?? '').trim(),
        'kind': v['kind'],
        'priority': v['priority'],
        'dueAt': (v['dueAt'] ?? '').isEmpty ? null : v['dueAt'],
        'pinned': v['pinned'] == 'true',
      };

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
      if (mounted) setState(() => _version++);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('My Tasks'),
            automaticallyImplyLeading: !widget.embedded),
        floatingActionButton: FloatingActionButton.extended(
            heroTag: 'tasks',
            onPressed: _edit,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Task')),
        body: AsyncView<Json>(
          reloadKey: _version,
          errorText: friendlyError,
          load: () async => J.map(await Api.get('/api/me/tasks')),
          builder: (context, data, _) {
            final all = J.list(data['tasks']);
            final s = J.map(data['summary']);
            final shown = [
              for (final t in all)
                if (switch (_filter) {
                  'open' => J.str(t, 'status') != 'done',
                  'overdue' => _overdue(t),
                  _ => J.str(t, 'status') == 'done'
                })
                  t
            ];
            return ListView(
              padding: const EdgeInsets.all(Space.gutter).copyWith(bottom: 96),
              children: [
                Readable(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(spacing: Space.s, children: [
                          for (final f in const ['open', 'overdue', 'done'])
                            ChoiceChip(
                                label: Text(
                                    '${J.humanize(f)} (${J.integer(s, f)})'),
                                selected: _filter == f,
                                onSelected: (_) => setState(() => _filter = f)),
                        ]),
                        const SizedBox(height: Space.m),
                        if (shown.isEmpty)
                          EmptyState(
                              icon: Icons.task_alt_rounded,
                              title: _filter == 'open'
                                  ? 'Nothing to do'
                                  : 'No ${_filter == 'done' ? 'finished' : 'overdue'} tasks',
                              message: _filter == 'open'
                                  ? 'Add tasks and reminders here. They also appear on the web portal.'
                                  : null),
                        for (final t in shown) _tile(t),
                      ]),
                ),
              ],
            );
          },
        ),
      );

  static bool _overdue(Json t) {
    final d = J.date(t['dueAt']);
    final now = DateTime.now();
    return J.str(t, 'status') != 'done' &&
        d != null &&
        d.isBefore(DateTime(now.year, now.month, now.day));
  }

  Widget _tile(Json t) {
    final done = J.str(t, 'status') == 'done';
    final notes = J.str(t, 'notes') ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: TCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          onTap: () => _edit(t),
          leading: J.str(t, 'kind') == 'note'
              ? const Icon(Icons.sticky_note_2_outlined)
              : Checkbox(
                  semanticLabel: done ? 'Mark as not done' : 'Mark as done',
                  value: done,
                  onChanged: (_) => _run(() => Api.patch(
                      '/api/me/tasks/${t['id']}',
                      {'status': done ? 'open' : 'done'}))),
          title: Text(J.str(t, 'title') ?? '',
              style: done
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null),
          subtitle: Wrap(
              spacing: Space.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (notes.isNotEmpty)
                  Text(notes, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (t['dueAt'] != null)
                  Text(J.day(t['dueAt']),
                      style: _overdue(t)
                          ? TextStyle(color: context.tpis.danger)
                          : null),
                if (J.str(t, 'priority') == 'high')
                  const StatusPill('High', tone: Tone.danger),
                if (t['pinned'] == true)
                  const Icon(Icons.push_pin_rounded, size: 14),
              ]),
          trailing: IconButton(
              tooltip: 'Delete task',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                if (await confirm(context,
                    title: 'Delete this task?',
                    action: 'Delete',
                    destructive: true)) {
                  await _run(() => Api.delete('/api/me/tasks/${t['id']}'));
                }
              }),
        ),
      ),
    );
  }
}
