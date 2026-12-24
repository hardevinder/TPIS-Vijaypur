import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/resource_form.dart';
import '../resources/resource_spec.dart';
import 'flow.dart';

// ---------------------------------------------------------- access control

/// Granular permissions for roles and people (`/rbac`). The server refuses
/// anyone but a Super Admin and records every change with its reason.
class AccessControlPage extends StatefulWidget {
  const AccessControlPage({super.key});
  @override
  State<AccessControlPage> createState() => _AccessState();
}

class _AccessState extends FlowState<AccessControlPage> {
  List<Json> roles = [], users = [], audit = [];
  int tab = 0;
  String q = '';

  @override
  Future<void> init() async {
    switch (tab) {
      case 0:
        roles = await fetchRows('/rbac/roles', const {}, ['roles']);
      case 1:
        users = await fetchRows('/rbac/users',
            {if (q.isNotEmpty) 'q': q, 'limit': '50'}, ['users']);
      default:
        audit = await fetchRows(
            '/rbac/audit', {if (q.isNotEmpty) 'q': q}, ['rows']);
    }
  }

  void _open(bool user, Json r) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _AccessEditor(
          user: user, id: '${r['id']}', title: J.str(r, 'name') ?? '')));

  @override
  Widget build(BuildContext context) => flow(
      'Access Control',
      [
        SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Roles')),
              ButtonSegment(value: 1, label: Text('People')),
              ButtonSegment(value: 2, label: Text('History')),
            ],
            selected: {tab},
            onSelectionChanged: (s) {
              tab = s.first;
              run(init);
            }),
        const SizedBox(height: Space.m),
        if (tab > 0)
          TextField(
              decoration: InputDecoration(
                  hintText: tab == 1
                      ? 'Staff name, username or email'
                      : 'Permission, person or reason',
                  prefixIcon: const Icon(Icons.search_rounded)),
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                q = v.trim();
                run(init);
              }),
        const SizedBox(height: Space.m),
        if (tab == 0)
          for (final r in roles)
            TCard(
                onTap: () => _open(false, r),
                child: cardTitle(context, J.str(r, 'name|slug') ?? 'Role',
                    '${J.integer(r, 'users')} people · ${J.integer(r, 'granted')} permissions',
                    status: r['isSuper'] == true ? 'Full access' : null,
                    tone: Tone.info)),
        if (tab == 1)
          for (final u in users)
            TCard(
                onTap: () => _open(true, u),
                child: cardTitle(
                    context,
                    J.str(u, 'name') ?? J.str(u, 'username') ?? 'User',
                    joinText([
                      J.str(u, 'username'),
                      (u['roles'] is List ? u['roles'] as List : const [])
                          .join(', ')
                    ]),
                    status: J.integer(u, 'overrides') > 0
                        ? '${J.integer(u, 'overrides')} exceptions'
                        : null,
                    tone: Tone.warning)),
        if (tab == 2)
          for (final a in audit)
            TCard(
                child: cardTitle(
                    context,
                    J.str(a, 'permission_slug') ?? '',
                    joinText([
                      J.humanize(J.str(a, 'operation|action') ?? ''),
                      J.str(a, 'target_label'),
                      if (J.str(a, 'actor_name') case final String n) 'by $n',
                      J.dayTime(a['created_at']),
                      J.str(a, 'reason')
                    ]))),
      ],
      onRefresh: init);
}

/// Pending edits for a role or a person, and the bodies they turn into.
class AccessDraft {
  final bool user;
  final Set<String> inherited;

  /// Role: 'grant' or absent. Person: 'grant', 'deny' or absent.
  final Map<String, String> saved;
  final Map<String, String> next;
  AccessDraft(this.user, this.inherited, this.saved) : next = {...saved};

  List<String> get changed =>
      {...saved.keys, ...next.keys}.where((k) => saved[k] != next[k]).toList()
        ..sort();

  bool allowed(String slug) => user
      ? next[slug] == 'grant' ||
          next[slug] != 'deny' && inherited.contains(slug)
      : next[slug] == 'grant';

  Json body(String reason) => user
      ? {
          'changes': [
            for (final k in changed)
              {'permission': k, 'effect': next[k] ?? 'inherit'}
          ],
          'reason': reason
        }
      : {
          'grant': [
            for (final k in changed)
              if (next[k] == 'grant') k
          ],
          'revoke': [
            for (final k in changed)
              if (next[k] != 'grant') k
          ],
          'reason': reason
        };
}

class _AccessEditor extends StatefulWidget {
  final bool user;
  final String id, title;
  const _AccessEditor(
      {required this.user, required this.id, required this.title});
  @override
  State<_AccessEditor> createState() => _AccessEditorState();
}

class _AccessEditorState extends FlowState<_AccessEditor> {
  List<Json> modules = [];
  AccessDraft draft = AccessDraft(false, {}, {});
  bool editable = false;
  String q = '';

  String get _path =>
      widget.user ? '/rbac/users/${widget.id}' : '/rbac/roles/${widget.id}';

  static Set<String> _slugs(dynamic v) =>
      v is List ? {for (final e in v) '$e'} : {};

  @override
  Future<void> init() async {
    final r = await Future.wait(
        [fetchMap('/rbac/catalog'), fetchMap('$_path/permissions')]);
    modules = J.list(r[0]['modules']);
    final d = r[1];
    editable = d['editable'] == true;
    final o = d['overrides'];
    draft = widget.user
        ? AccessDraft(true, _slugs(d['inherited']), {
            // Either {slug: effect} or [{permission|slug, effect}].
            if (o is Map)
              for (final e in o.entries) '${e.key}': '${e.value}'
            else
              for (final e in J.list(o))
                J.str(e, 'permission|slug') ?? '': J.str(e, 'effect') ?? ''
          })
        : AccessDraft(
            false, {}, {for (final s in _slugs(d['granted'])) s: 'grant'});
    dirty = false;
  }

  void _set(String slug, String? v) => setState(() {
        v == null ? draft.next.remove(slug) : draft.next[slug] = v;
        dirty = draft.changed.isNotEmpty;
      });

  Future<void> _save() async {
    if (await openForm(context,
        title: 'Save Access Changes',
        message:
            '${draft.changed.length} changes for ${widget.title}. They apply immediately.',
        fields: [textField('reason', 'Reason', required: true, long: true)],
        onSubmit: (v, _) => Api.put(
            '$_path/${widget.user ? 'overrides' : 'permissions'}',
            draft.body(v['reason']!)))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      widget.title,
      [
        if (modules.isNotEmpty && !editable)
          const Text(
              'This access cannot be changed: Super Admins always have full access, and nobody can edit their own.'),
        TextField(
            decoration: const InputDecoration(
                hintText: 'Search permissions',
                prefixIcon: Icon(Icons.search_rounded)),
            onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
        const SizedBox(height: Space.m),
        for (final m in modules)
          () {
            final all = J.list(m['permissions']);
            final ps = [
              for (final p in all)
                if (q.isEmpty ||
                    '${m['label']} ${p['label']} ${p['slug']}'
                        .toLowerCase()
                        .contains(q))
                  p
            ];
            if (ps.isEmpty) return const SizedBox.shrink();
            return Card(
              child: ExpansionTile(
                key: PageStorageKey('${m['key']}'),
                title: Text(J.str(m, 'label') ?? ''),
                subtitle: Text(
                    '${all.where((p) => draft.allowed('${p['slug']}')).length} of ${all.length} allowed'),
                children: [
                  for (final p in ps)
                    () {
                      final slug = '${p['slug']}';
                      final sub = joinText([
                        J.str(p, 'label'),
                        if (p['sensitive'] == true) 'sensitive'
                      ]);
                      if (!widget.user) {
                        return CheckboxListTile(
                            title: Text(J.str(p, 'actionLabel|label') ?? slug),
                            subtitle: Text(sub),
                            value: draft.next[slug] == 'grant',
                            onChanged: editable
                                ? (on) => _set(slug, on! ? 'grant' : null)
                                : null);
                      }
                      return ListTile(
                        title: Text(J.str(p, 'actionLabel|label') ?? slug),
                        subtitle: Text(sub),
                        trailing: DropdownButton<String>(
                            value: draft.next[slug] ?? 'inherit',
                            items: [
                              DropdownMenuItem(
                                  value: 'inherit',
                                  child: Text(draft.inherited.contains(slug)
                                      ? 'From role: yes'
                                      : 'From role: no')),
                              const DropdownMenuItem(
                                  value: 'grant', child: Text('Allow')),
                              const DropdownMenuItem(
                                  value: 'deny', child: Text('Deny')),
                            ],
                            onChanged: editable
                                ? (v) => _set(slug, v == 'inherit' ? null : v)
                                : null),
                      );
                    }(),
                ],
              ),
            );
          }(),
      ],
      bottom: draft.changed.isEmpty
          ? null
          : go('Review ${draft.changed.length} changes', _save,
              icon: Icons.save_rounded));
}

// --------------------------------------------------------- chat moderation

class ChatModerationPage extends StatefulWidget {
  const ChatModerationPage({super.key});
  @override
  State<ChatModerationPage> createState() => _ModerationState();
}

class _ModerationState extends FlowState<ChatModerationPage> {
  String status = 'open';
  List<Json>? rows;

  @override
  Future<void> init() async => rows = await fetchRows(
      '/api/school-chat/reports', {'status': status}, ['reports']);

  Future<void> _review(Json r, String next, {bool remove = false}) async {
    if (remove &&
        !await confirm(context,
            title: 'Remove this message?',
            message: 'It disappears for everyone in the conversation.',
            action: 'Remove',
            destructive: true)) {
      return;
    }
    await run(() async {
      await Api.patch('/api/school-chat/reports/${r['id']}',
          {'status': next, 'deleteMessage': remove});
      await init();
    }, done: remove ? 'Message removed' : 'Report updated');
  }

  @override
  Widget build(BuildContext context) => flow(
      'Chat Moderation',
      [
        pick('Show', status,
            plainChoices(['open', 'actioned', 'dismissed', 'all']), (v) {
          status = v;
          run(init);
        }, required: true),
        if (rows?.isEmpty ?? false)
          const EmptyState(
              icon: Icons.verified_user_rounded, title: 'No reports'),
        for (final r in rows ?? const <Json>[])
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      J.humanize(J.str(r, 'reason') ?? 'Report'),
                      joinText([
                        'Reported by ${J.str(r, 'reporter.name') ?? 'unknown'}',
                        J.dayTime(r['createdAt'])
                      ]),
                      status: J.str(r, 'status')),
                  const SizedBox(height: Space.s),
                  if (r['message'] == null)
                    const Text('The whole conversation was reported.')
                  else
                    Text(
                        '${J.str(r, 'message.sender.name') ?? 'Unknown'}: ${J.truthy(J.raw(r, 'message.deleted')) ? '(already deleted)' : J.str(r, 'message.body') ?? '(attachment only)'}'),
                  if (J.str(r, 'details') case final String d)
                    Text('Note: $d', style: context.text.bodySmall),
                  if (J.token(r, 'status') == 'open')
                    Wrap(children: [
                      if (r['message'] != null &&
                          !J.truthy(J.raw(r, 'message.deleted')))
                        TextButton(
                            onPressed: () =>
                                _review(r, 'actioned', remove: true),
                            child: const Text('Remove message')),
                      TextButton(
                          onPressed: () => _review(r, 'actioned'),
                          child: const Text('Mark actioned')),
                      TextButton(
                          onPressed: () => _review(r, 'dismissed'),
                          child: const Text('Dismiss')),
                    ]),
                ]),
          ),
      ],
      onRefresh: init);
}

// ---------------------------------------------------- student 360 timeline

class StudentTimelinePage extends StatefulWidget {
  final String? studentId;
  const StudentTimelinePage({super.key, this.studentId});
  @override
  State<StudentTimelinePage> createState() => _TimelineState();
}

class _TimelineState extends FlowState<StudentTimelinePage> {
  late String student = widget.studentId ?? '';
  String category = '', q = '';
  Json d = {};
  List<Json> events = [];

  @override
  Future<void> init() => _load();

  Future<void> _load([bool more = false]) async {
    if (student.isEmpty) return;
    d = await fetchMap('/student-360-timeline/$student/timeline', {
      if (category.isNotEmpty) 'categories': category,
      if (q.isNotEmpty) 'q': q,
      'limit': 50,
      'offset': more ? events.length : 0
    });
    events = [if (more) ...events, ...J.list(d['events'])];
  }

  @override
  Widget build(BuildContext context) => flow(
      'Student 360',
      [
        ResourceInput(
            label: 'Student',
            kind: RKind.search(studentSource, param: 'q'),
            choices: store,
            value: student,
            onChanged: (v) {
              student = v;
              setState(() => events = []);
              run(_load);
            }),
        if (student.isEmpty)
          const EmptyState(
              icon: Icons.person_search_rounded,
              title: 'Find a student',
              message:
                  'See attendance, results, health, conduct and documents on one timeline.')
        else ...[
          if (d['student'] is Map)
            TCard(
                child: cardTitle(
                    context,
                    J.str(d, 'student.name') ?? '',
                    joinText([
                      J.str(d, 'student.admission_number'),
                      J.str(d, 'student.class.name'),
                      J.str(d, 'student.section.name'),
                      if (J.str(d, 'student.roll_number') case final String r)
                        'Roll $r'
                    ]),
                    status: J.str(d, 'student.status'))),
          pick('Category', category, [
            for (final e in J.map(d['category_meta']).entries)
              RChoice(e.key, J.str(J.map(e.value), 'label') ?? e.key)
          ], (v) {
            category = v;
            run(_load);
          }),
          TextField(
              decoration: const InputDecoration(
                  hintText: 'Search the timeline',
                  prefixIcon: Icon(Icons.search_rounded)),
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                q = v.trim();
                run(_load);
              }),
          const SizedBox(height: Space.m),
          if (events.isEmpty && !busy) const EmptyState(title: 'No events'),
          for (final e in events)
            TCard(
                child: cardTitle(
                    context,
                    J.str(e, 'title') ?? '',
                    joinText([
                      J.day(e['date']),
                      J.str(e, 'category_label'),
                      J.str(e, 'subtitle'),
                      J.str(e, 'detail')
                    ]),
                    status: J.humanize(J.str(e, 'status') ?? ''),
                    tone: switch (J.token(e, 'severity')) {
                      'danger' || 'critical' => Tone.danger,
                      'warning' => Tone.warning,
                      'success' => Tone.success,
                      _ => Tone.info
                    })),
          if (J.truthy(J.raw(d, 'pagination.has_more')))
            TextButton(
                onPressed: () => run(() => _load(true)),
                child: const Text('Show more')),
        ],
      ],
      onRefresh: _load);
}

// --------------------------------------------------------- website manager

class WebsiteManagerPage extends StatefulWidget {
  const WebsiteManagerPage({super.key});
  @override
  State<WebsiteManagerPage> createState() => _WebsiteState();
}

class _WebsiteState extends FlowState<WebsiteManagerPage> {
  static const _base = '/api/smart-campus';
  static const _next = {
    'draft': ['review'],
    'review': ['draft', 'published'],
    'published': ['archived'],
    'archived': ['draft']
  };
  List<Json>? items;

  @override
  Future<void> init() async =>
      items = await fetchRows('$_base/publications', const {}, ['items']);

  Future<void> _edit([Json? r]) async {
    var full = r ?? <String, dynamic>{};
    if (r != null &&
        !await run(() async =>
            full = await fetchMap('$_base/publications/${r['id']}'))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: r == null ? 'New Content' : 'Edit Content',
        fields: [
          textField('title', 'Title', required: true),
          textField('source_module', 'Source module'),
          textField('content', 'Content', long: true),
        ],
        initial: {
          'title': J.str(full, 'title') ?? '',
          'source_module': J.str(full, 'source_module') ?? 'general',
          'content': J.str(full, 'content') ?? ''
        }, onSubmit: (v, _) async {
      final body = {
        'title': v['title'],
        'source_module':
            (v['source_module'] ?? '').isEmpty ? 'general' : v['source_module'],
        'content': v['content'] ?? ''
      };
      r == null
          ? await Api.post('$_base/publications', body)
          : await Api.put('$_base/publications/${r['id']}', body);
    })) {
      await run(init);
    }
  }

  Future<void> _move(Json r, String to) async {
    if (to == 'published' &&
        !await confirm(context,
            title: 'Publish on the school website?',
            message: 'Everyone can read it.',
            action: 'Publish')) {
      return;
    }
    await run(() async {
      await Api.post('$_base/publications/${r['id']}/status', {'status': to});
      await init();
    }, done: 'Moved to $to');
  }

  Future<void> _import(String module) async {
    late List<Json> rows;
    if (!await run(() async => rows =
        await fetchRows('$_base/sources/$module', const {}, ['items']))) {
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: 'Import into a Draft',
        submit: 'Create draft',
        fields: [
          textField('id', 'School record',
              required: true,
              kind: RKind.select(choicesFrom(rows, 'title|name')))
        ],
        onSubmit: (v, _) =>
            Api.post('$_base/sources/$module/${v['id']}/draft', {}))) {
      await run(init);
    }
  }

  @override
  Widget build(BuildContext context) => flow(
      'Website Manager',
      [
        if (items?.isEmpty ?? false) const EmptyState(title: 'No content yet'),
        for (final r in items ?? const <Json>[])
          TCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cardTitle(
                      context,
                      J.str(r, 'title') ?? '',
                      joinText([
                        J.humanize(J.str(r, 'source_module') ?? ''),
                        J.day(r['updated_at'] ?? r['updatedAt'], fallback: '')
                      ]),
                      status: J.str(r, 'status')),
                  Wrap(children: [
                    TextButton(
                        onPressed: () => _edit(r), child: const Text('Edit')),
                    for (final s
                        in _next[J.token(r, 'status')] ?? const <String>[])
                      TextButton(
                          onPressed: () => _move(r, s),
                          child: Text(switch (s) {
                            'review' => 'Send for review',
                            'published' => 'Publish',
                            'archived' => 'Archive',
                            _ => 'Back to draft'
                          })),
                  ]),
                ]),
          ),
      ],
      onRefresh: init,
      actions: [
        PopupMenuButton<String>(
            tooltip: 'Import from school records',
            icon: const Icon(Icons.download_rounded),
            onSelected: _import,
            itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'school', child: Text('School information')),
                  PopupMenuItem(
                      value: 'calendar', child: Text('Academic calendar')),
                ])
      ],
      floating: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New content')));
}

// ---------------------------------------------------------- library members

class LibraryMembersPage extends StatefulWidget {
  const LibraryMembersPage({super.key});
  @override
  State<LibraryMembersPage> createState() => _MembersState();
}

class _MembersState extends FlowState<LibraryMembersPage> {
  String type = 'student', q = '';
  List<Json>? rows;

  @override
  Future<void> init() async {
    if (q.length < 2) return;
    rows = await fetchRows(
        '/api/library/search/borrowers', {'q': q, 'type': type});
  }

  @override
  Widget build(BuildContext context) => flow('Library Members', [
        pick('Type', type, plainChoices(['student', 'employee']), (v) {
          type = v;
          run(init);
        }, required: true),
        TextField(
            decoration: const InputDecoration(
                hintText: 'Name, admission no. or phone',
                prefixIcon: Icon(Icons.search_rounded)),
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              q = v.trim();
              run(init);
            }),
        const SizedBox(height: Space.m),
        if (rows == null)
          const EmptyState(
              title: 'Search for a member',
              message: 'Type at least two letters and press search.'),
        if (rows?.isEmpty ?? false) const EmptyState(title: 'No matches'),
        for (final r in rows ?? const <Json>[])
          TCard(
              child: cardTitle(
                  context,
                  J.str(r, 'name') ?? '',
                  joinText([
                    J.str(r, 'identifier'),
                    J.str(r, 'detail'),
                    J.str(r, 'phone')
                  ]))),
      ]);
}

// -------------------------------------------------------------------- help

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _topics = [
    (
      'Find anything',
      'Use Search at the bottom of the screen. It finds modules, and, where your role allows, students, employees, books and more.'
    ),
    (
      'Favourites and recent modules',
      'Press and hold a module, or tap its star, to keep it on your home screen. Recently opened modules appear there too.'
    ),
    (
      'Notifications',
      'Open the bell to read, search and filter notifications. Tapping one opens the matching screen. Turn categories off in Settings.'
    ),
    (
      'School Chat',
      'Message the people your school allows. Press and hold a message to reply, react, edit, forward, delete or report it.'
    ),
    (
      'Tasks and notes',
      'My Tasks is your private list, shared with the web portal. Give a task a date to make it a reminder.'
    ),
    (
      'App lock',
      'In Settings you can require your fingerprint, face or screen lock to open the app.'
    ),
    (
      'Working without internet',
      'Timetable, homework, circulars and similar pages you opened before stay readable. Saving, attendance and payments need a connection, so nothing is recorded twice.'
    ),
    (
      'Privacy and permissions',
      'What you see depends on your role and is checked by the server on every request. Ask your administrator if a module is missing.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Help')),
        body: ListView(padding: const EdgeInsets.all(Space.gutter), children: [
          for (final (t, b) in _topics)
            Card(
              child: ExpansionTile(
                title: Text(t),
                childrenPadding:
                    const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
                expandedAlignment: Alignment.centerLeft,
                children: [Text(b)],
              ),
            ),
        ]),
      );
}
