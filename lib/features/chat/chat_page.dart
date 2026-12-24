import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/session/realtime_hub.dart';
import '../../core/session/session_controller.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../custom/academics.dart' show openLink;
import '../custom/flow.dart';
import '../resources/resource_spec.dart';
import 'chat_unread.dart';

const _base = '/api/school-chat';

String chatTitle(Json t) =>
    J.str(t, 'group.name|otherParticipant.name|subject') ?? 'Chat';

/// Adds, or replaces in place, a message; optimistic copies share the nonce.
void mergeMessage(List<Json> list, Json m) {
  final i = list.indexWhere((x) =>
      '${x['id']}' == '${m['id']}' ||
      m['clientNonce'] != null && x['clientNonce'] == m['clientNonce']);
  if (i >= 0) {
    // A broadcast may not know which side is mine.
    list[i] = {...m, 'own': m['own'] == true || list[i]['own'] == true};
  } else {
    list.add(m);
    // Unsent messages have no id yet and stay at the end.
    int rank(Json x) =>
        switch (J.integer(x, 'id')) { 0 => 1 << 52, final n => n };
    list.sort((a, b) => rank(a).compareTo(rank(b)));
  }
}

class ChatListPage extends StatefulWidget {
  final int? openThreadId;
  const ChatListPage({super.key, this.openThreadId});
  @override
  State<ChatListPage> createState() => _ChatListState();
}

class _ChatListState extends State<ChatListPage> {
  List<Json>? threads;
  List<Json> hits = [];
  String? error;
  String q = '';
  bool archived = false;
  late int? _pendingOpen = widget.openThreadId;
  StreamSubscription<HubEvent>? _sub;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    RealtimeHub.instance.connect();
    _sub = RealtimeHub.instance.events.listen((e) {
      if (e.name == 'schoolchat:presence-changed') return _presence(e.data);
      if (e.name == 'schoolchat:typing' || e.name == 'schoolchat:error') return;
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), _load);
    });
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  void _presence(Json p) {
    final student = J.str(p, 'identity.studentId');
    final user = J.str(p, 'identity.userId');
    if (!mounted) return;
    setState(() {
      for (final t in threads ?? const <Json>[]) {
        final id = J.str(t, 'otherParticipant.id');
        if (id != null &&
            id ==
                (J.str(t, 'otherParticipant.kind') == 'student'
                    ? student
                    : user)) {
          t['online'] = p['online'] == true;
        }
      }
    });
  }

  Future<void> _load() async {
    try {
      final r = await fetchRows('$_base/threads', const {}, ['threads']);
      if (!mounted) return;
      setState(() {
        threads = r;
        error = null;
      });
      final id = _pendingOpen;
      if (id != null) {
        _pendingOpen = null;
        final t = r.where((t) => '${t['id']}' == '$id').firstOrNull;
        if (t != null) unawaited(_open(t));
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
  }

  Future<void> _open(Json t) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ChatThreadPage(thread: t)));
    ChatUnread.instance.refresh();
    if (mounted) await _load();
  }

  Future<void> _search(String text) async {
    setState(() => q = text.trim());
    if (q.length < 2) return setState(() => hits = []);
    try {
      final r = await fetchRows('$_base/search', {'q': q}, ['results']);
      if (mounted) setState(() => hits = r);
    } catch (_) {
      // Names are still filtered locally.
    }
  }

  Future<void> _new() async {
    final r = await Navigator.of(context).push<List<Json>>(
        MaterialPageRoute(builder: (_) => const _PeoplePicker()));
    if (r == null || r.isEmpty) return;
    try {
      final d = J.map(await Api.post(
          '$_base/threads', {'kind': r.first['kind'], 'id': r.first['id']}));
      if (mounted) await _open(J.map(d['thread']));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _group() async {
    final people = await Navigator.of(context).push<List<Json>>(
        MaterialPageRoute(builder: (_) => const _PeoplePicker(multi: true)));
    if (people == null || people.isEmpty || !mounted) return;
    if (await openForm(context,
        title: 'New Group',
        submit: 'Create',
        message: '${people.length} members selected.',
        fields: [
          textField('name', 'Group name', required: true),
          textField('only', 'Only administrators can post', kind: RKind.flag)
        ],
        onSubmit: (v, _) => Api.post('$_base/groups', {
              'name': v['name'],
              'kind': 'custom',
              'members': [for (final p in people) identityKey(p)],
              'onlyAdminsPost': v['only'] == 'true'
            }))) {
      await _load();
    }
  }

  Future<void> _prefs(Json t, Json body) async {
    try {
      await Api.put('$_base/threads/${t['id']}/prefs', body);
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  void _menu(Json t) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (icon, label, body) in [
                (
                  Icons.push_pin_rounded,
                  t['pinnedAt'] == null ? 'Pin' : 'Unpin',
                  {'pinned': t['pinnedAt'] == null}
                ),
                (
                  Icons.notifications_off_rounded,
                  t['mutedUntil'] == null ? 'Mute for 8 hours' : 'Unmute',
                  {'muteHours': t['mutedUntil'] == null ? 8 : 0}
                ),
                if (t['mutedUntil'] == null)
                  (
                    Icons.notifications_off_outlined,
                    'Mute for a week',
                    {'muteHours': 168}
                  ),
                (
                  Icons.archive_rounded,
                  t['archivedAt'] == null ? 'Archive' : 'Unarchive',
                  {'archived': t['archivedAt'] == null}
                ),
              ])
                ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    onTap: () {
                      Navigator.pop(ctx);
                      _prefs(t, body);
                    }),
            ]),
          ));

  @override
  Widget build(BuildContext context) {
    final student = SessionController.instance.role == AppRoles.student;
    final shown = [
      for (final t in threads ?? const <Json>[])
        if ((t['archivedAt'] != null) == archived &&
            (q.isEmpty || chatTitle(t).toLowerCase().contains(q.toLowerCase())))
          t
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('School Chat'), actions: [
        IconButton(
            tooltip: archived ? 'Show active chats' : 'Show archived chats',
            isSelected: archived,
            onPressed: () => setState(() => archived = !archived),
            icon: const Icon(Icons.archive_outlined),
            selectedIcon: const Icon(Icons.archive_rounded)),
        if (!student)
          IconButton(
              tooltip: 'New group',
              onPressed: _group,
              icon: const Icon(Icons.group_add_rounded)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _new,
          icon: const Icon(Icons.add_comment_rounded),
          label: const Text('New chat')),
      body: Column(children: [
        const _Offline(),
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: TextField(
              decoration: const InputDecoration(
                  hintText: 'Search people and messages',
                  prefixIcon: Icon(Icons.search_rounded)),
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => q = v.trim()),
              onSubmitted: _search),
        ),
        Expanded(
          child: threads == null
              ? error != null
                  ? Center(child: ErrorState(error!, onRetry: _load))
                  : const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [
                        if (error != null) ErrorState(error!, onRetry: _load),
                        if (shown.isEmpty && hits.isEmpty)
                          EmptyState(
                              icon: Icons.forum_rounded,
                              title: archived
                                  ? 'No archived chats'
                                  : q.isEmpty
                                      ? 'No chats yet'
                                      : 'No matches',
                              message: archived || q.isNotEmpty
                                  ? null
                                  : 'Start a conversation with someone at school.'),
                        for (final t in shown) _tile(t),
                        if (hits.isNotEmpty && q.isNotEmpty)
                          const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: Space.gutter),
                              child: SectionTitle('Messages')),
                        if (q.isNotEmpty)
                          for (final h in hits)
                            ListTile(
                                title:
                                    Text(J.str(h, 'message.sender.name') ?? ''),
                                subtitle: Text(J.str(h, 'message.body') ?? '',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                onTap: () {
                                  final t = threads!
                                      .where((t) =>
                                          '${t['id']}' == '${h['threadId']}')
                                      .firstOrNull;
                                  if (t != null) _open(t);
                                }),
                      ]),
                ),
        ),
      ]),
    );
  }

  Widget _tile(Json t) {
    final unread = J.integer(t, 'unreadCount');
    final name = chatTitle(t);
    final last = J.map(t['lastMessage']);
    return ListTile(
      onTap: () => _open(t),
      onLongPress: () => _menu(t),
      leading: Stack(children: [
        t['isGroup'] == true
            ? const CircleAvatar(child: Icon(Icons.groups_rounded))
            : Monogram(name),
        if (t['online'] == true)
          Positioned(
              right: 0,
              bottom: 0,
              child: Semantics(
                label: 'Online',
                child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                        color: context.tpis.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            width: 2))),
              )),
      ]),
      title: Row(children: [
        Expanded(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: unread > 0
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null)),
        if (t['pinnedAt'] != null) const Icon(Icons.push_pin_rounded, size: 16),
        if (t['mutedUntil'] != null)
          const Icon(Icons.notifications_off_rounded, size: 16),
      ]),
      subtitle: Text(
          last['deleted'] == true
              ? 'Message deleted'
              : J.str(last, 'body') ??
                  (J.list(last['attachments']).isNotEmpty
                      ? 'Attachment'
                      : 'Start the conversation'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(J.dayTime(t['lastMessageAt'], fallback: ''),
                style: context.text.bodySmall),
            if (unread > 0) Badge(label: Text('$unread')),
          ]),
    );
  }
}

/// The key the server uses for a person: "s:12" or "u:34".
String identityKey(Json p) =>
    '${p['kind'] == 'student' ? 's' : 'u'}:${p['id']}';

class _Offline extends StatelessWidget {
  const _Offline();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: RealtimeHub.instance.online,
      builder: (context, online, _) => online
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              child: Container(
                  width: double.infinity,
                  color: context.scheme.surfaceContainerHighest,
                  padding: const EdgeInsets.all(6),
                  child:
                      const Text('Connecting…', textAlign: TextAlign.center)),
            ));
}

class _PeoplePicker extends StatefulWidget {
  final bool multi;
  const _PeoplePicker({this.multi = false});
  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  final selected = <String, Json>{};
  String q = '';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.multi ? 'Group Members' : 'New Chat'),
            actions: [
              if (widget.multi)
                TextButton(
                    onPressed: selected.isEmpty
                        ? null
                        : () =>
                            Navigator.pop(context, selected.values.toList()),
                    child: Text('Next (${selected.length})'))
            ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(Space.m),
            child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Name or username',
                    prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
          ),
          Expanded(
            child: AsyncView<List<Json>>(
              errorText: friendlyError,
              load: () =>
                  fetchRows('$_base/recipients', const {}, ['recipients']),
              builder: (context, all, _) {
                final rows = [
                  for (final r in all)
                    if (q.isEmpty ||
                        '${r['name']} ${r['username']}'
                            .toLowerCase()
                            .contains(q))
                      r
                ];
                if (rows.isEmpty) {
                  return const EmptyState(title: 'Nobody found');
                }
                return ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final r = rows[i];
                      final key = identityKey(r);
                      final name = J.str(r, 'name') ?? 'User';
                      return ListTile(
                          leading: Monogram(name),
                          title: Text(name),
                          subtitle: Text(joinText(
                              [J.str(r, 'group'), J.str(r, 'username')])),
                          selected: selected.containsKey(key),
                          trailing: selected.containsKey(key)
                              ? const Icon(Icons.check_circle_rounded)
                              : null,
                          onTap: () => widget.multi
                              ? setState(() => selected.containsKey(key)
                                  ? selected.remove(key)
                                  : selected[key] = r)
                              : Navigator.pop(context, [r]));
                    });
              },
            ),
          ),
        ]),
      );
}

class ChatThreadPage extends StatefulWidget {
  final Json thread;
  const ChatThreadPage({super.key, required this.thread});
  @override
  State<ChatThreadPage> createState() => _ChatThreadState();
}

class _ChatThreadState extends State<ChatThreadPage> {
  final hub = RealtimeHub.instance;
  final input = TextEditingController();
  final messages = <Json>[];
  late final int id = J.integer(widget.thread, 'id');
  bool loading = true, more = false, uploading = false;
  String? error, typing;
  Json? reply, editing;
  bool _typingSent = false;
  Timer? _typingTimer, _typingShown;
  StreamSubscription<HubEvent>? _sub;
  List<String> emojis = const ['👍', '❤️', '😂', '😮', '😢', '🙏', '✅', '👏'];
  List<String> reasons = const [
    'spam', 'abuse', 'harassment', 'inappropriate', 'privacy', 'other' //
  ];

  Json get t => widget.thread;
  bool get _readOnly =>
      J.raw(t, 'group.onlyAdminsPost') == true &&
      J.raw(t, 'group.canManage') != true;

  @override
  void initState() {
    super.initState();
    _sub = hub.events.listen(_event);
    _load();
  }

  @override
  void dispose() {
    hub.emit('schoolchat:leave', {'threadId': id});
    _sub?.cancel();
    _typingTimer?.cancel();
    _typingShown?.cancel();
    input.dispose();
    super.dispose();
  }

  void _event(HubEvent e) {
    if (!mounted) return;
    // Reconnected: join again and fetch what was missed.
    if (e.name == 'schoolchat:ready') {
      _load();
      return;
    }
    if ('${e.data['threadId']}' != '$id') return;
    switch (e.name) {
      case 'schoolchat:message' || 'schoolchat:message-updated':
        final m = J.map(e.data['message']);
        if (m.isEmpty) return;
        setState(() => mergeMessage(messages, m));
        if (e.name == 'schoolchat:message') _seen();
      case 'schoolchat:typing':
        _typingShown?.cancel();
        setState(() => typing = e.data['isTyping'] == true
            ? '${e.data['name'] ?? 'Someone'} is typing…'
            : null);
        _typingShown = Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => typing = null);
        });
      case 'schoolchat:seen' || 'schoolchat:delivered':
        _load();
    }
  }

  List<Json> get _stored => [
        for (final m in messages)
          if (J.integer(m, 'id') > 0) m
      ];

  void _seen() {
    final last = _stored.lastOrNull;
    if (last != null && last['own'] != true) {
      hub.emit('schoolchat:seen', {'threadId': id, 'messageId': last['id']});
    }
  }

  Future<void> _load({bool older = false}) async {
    try {
      final d = await fetchMap('$_base/threads/$id/messages', {
        'limit': 50,
        if (older && _stored.isNotEmpty) 'beforeId': _stored.first['id']
      });
      if (!mounted) return;
      setState(() {
        for (final m in J.list(d['messages'])) {
          mergeMessage(messages, m);
        }
        if (older || loading) more = J.truthy(d['hasMore']);
        loading = false;
        error = null;
      });
      hub.emit('schoolchat:join', {
        'threadId': id,
        if (_stored.isNotEmpty) 'uptoMessageId': _stored.last['id']
      });
      _seen();
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = friendlyError(e);
        });
      }
    }
  }

  void _typing(String v) {
    if (!_typingSent && v.isNotEmpty) {
      _typingSent = true;
      hub.emit('schoolchat:typing', {'threadId': id, 'isTyping': true});
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 1200), _stopTyping);
  }

  void _stopTyping() {
    if (!_typingSent) return;
    _typingSent = false;
    hub.emit('schoolchat:typing', {'threadId': id, 'isTyping': false});
  }

  Future<void> _send() async {
    final body = input.text.trim();
    if (body.isEmpty) return;
    if (editing != null) {
      final m = editing!;
      try {
        await Api.patch('$_base/messages/${m['id']}', {'body': body});
        setState(() {
          mergeMessage(messages, {
            ...m,
            'body': body,
            'editedAt': DateTime.now().toIso8601String()
          });
          editing = null;
          input.clear();
        });
      } catch (e) {
        if (mounted) toast(context, friendlyError(e), error: true);
      }
      return;
    }
    final m = <String, dynamic>{
      'id': 0,
      'clientNonce': 'android-${DateTime.now().microsecondsSinceEpoch}',
      'body': body,
      'own': true,
      'createdAt': DateTime.now().toIso8601String(),
      'deliveryStatus': 'sending',
      'replyToMessageId': reply?['id']
    };
    setState(() {
      messages.add(m);
      input.clear();
      reply = null;
    });
    _stopTyping();
    await _deliver(m);
  }

  /// The nonce makes sending again safe: the server returns the first copy.
  Future<void> _deliver(Json m) async {
    setState(() => m['deliveryStatus'] = 'sending');
    try {
      final r = await hub.request('schoolchat:send', {
        'threadId': id,
        'body': m['body'],
        'clientNonce': m['clientNonce'],
        if (m['replyToMessageId'] != null)
          'replyToMessageId': m['replyToMessageId']
      });
      if (r['ok'] != true) {
        throw ApiException(J.str(r, 'message') ?? 'Message not sent.');
      }
      if (mounted) {
        setState(() => mergeMessage(messages,
            {...J.map(r['message']), 'clientNonce': m['clientNonce']}));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => m['deliveryStatus'] = 'failed');
      if (e is ApiException) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _attach() async {
    final files = await openFiles(acceptedTypeGroups: const [
      XTypeGroup(label: 'Files', extensions: [
        'jpg', 'jpeg', 'png', 'webp', 'pdf', 'doc', 'docx', 'xls', 'xlsx', //
        'txt'
      ])
    ]);
    if (files.isEmpty || !mounted) return;
    if (files.length > 5) {
      return toast(context, 'Send up to five files at a time.', error: true);
    }
    setState(() => uploading = true);
    try {
      final list = <ApiFile>[];
      for (final f in files) {
        if (await f.length() > 20 * 1024 * 1024) {
          throw ApiException('${f.name} is larger than 20 MB.');
        }
        list.add(ApiFile('files', f.name, await f.readAsBytes()));
      }
      await Api.send('POST', '$_base/threads/$id/attachment-message',
          body: {'body': input.text.trim()}, files: list);
      input.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> _do(Future<dynamic> Function() f, [String? done]) async {
    try {
      final d = J.map(await f());
      if (!mounted) return;
      if (d['message'] is Map) {
        setState(() => mergeMessage(messages, J.map(d['message'])));
      }
      if (done != null) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _report([Json? m]) => openForm(context,
          title: m == null ? 'Report Conversation' : 'Report Message',
          submit: 'Report',
          message: 'School administrators review every report.',
          fields: [
            textField('reason', 'Reason',
                required: true,
                kind: RKind.select(
                    [for (final r in reasons) RChoice(r, J.humanize(r))])),
            textField('details', 'Details', long: true)
          ],
          onSubmit: (v, _) => Api.post('$_base/threads/$id/reports', {
                'messageId': m?['id'],
                'reason': v['reason'],
                'details': v['details'] ?? ''
              })).then((ok) {
        if (ok && mounted) toast(context, 'Report sent');
      });

  Future<void> _forward(Json m) async {
    late List<Json> threads;
    try {
      threads = await fetchRows('$_base/threads', const {}, ['threads']);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
      return;
    }
    if (!mounted) return;
    if (await openForm(context,
        title: 'Forward',
        submit: 'Forward',
        fields: [
          textField('to', 'Conversations',
              required: true,
              kind: RKind.multiSelect([
                for (final x in threads)
                  if ('${x['id']}' != '$id') RChoice('${x['id']}', chatTitle(x))
              ]))
        ],
        onSubmit: (v, _) => Api.post('$_base/messages/${m['id']}/forward',
            {'threadIds': v['to']!.split(',').map(idOf).toList()}))) {
      if (mounted) toast(context, 'Message forwarded');
    }
  }

  void _menu(Json m) {
    if (J.integer(m, 'id') == 0 || m['deleted'] == true) return;
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) {
          void Function() act(VoidCallback f) => () {
                Navigator.pop(ctx);
                f();
              };
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Wrap(children: [
                  for (final e in emojis)
                    IconButton(
                        tooltip: 'React $e',
                        onPressed: act(() => _do(() => Api.post(
                            '$_base/messages/${m['id']}/reactions',
                            {'emoji': e}))),
                        icon: Text(e, style: const TextStyle(fontSize: 24))),
                ]),
                for (final (icon, label, f)
                    in <(IconData, String, VoidCallback)>[
                  (
                    Icons.reply_rounded,
                    'Reply',
                    () => setState(() => reply = m)
                  ),
                  if (J.str(m, 'body') case final String b)
                    (
                      Icons.copy_rounded,
                      'Copy',
                      () => Clipboard.setData(ClipboardData(text: b))
                    ),
                  (Icons.forward_rounded, 'Forward', () => _forward(m)),
                  if (m['own'] == true) ...[
                    if (J.str(m, 'body') != null)
                      (
                        Icons.edit_rounded,
                        'Edit',
                        () => setState(() {
                              editing = m;
                              reply = null;
                              input.text = J.str(m, 'body')!;
                            })
                      ),
                    (
                      Icons.delete_outline_rounded,
                      'Delete',
                      () async {
                        if (await confirm(context,
                            title: 'Delete this message for everyone?',
                            action: 'Delete',
                            destructive: true)) {
                          await _do(
                              () => Api.delete('$_base/messages/${m['id']}'));
                        }
                      }
                    ),
                  ] else
                    (Icons.flag_outlined, 'Report', () => _report(m)),
                ])
                  ListTile(
                      leading: Icon(icon), title: Text(label), onTap: act(f)),
              ]),
            ),
          );
        });
  }

  Future<void> _conversation(String action) async {
    switch (action) {
      case 'report':
        await _report();
      case 'members':
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(chatTitle(t))),
                  body: AsyncView<List<Json>>(
                      errorText: friendlyError,
                      load: () => fetchRows(
                          '$_base/groups/$id/members', const {}, ['members']),
                      builder: (_, rows, __) => ListView(children: [
                            for (final r in rows)
                              ListTile(
                                  leading: Monogram(J.str(r, 'name') ?? '?'),
                                  title: Text(J.str(r, 'name') ?? 'Member'),
                                  subtitle:
                                      Text(J.humanize(J.str(r, 'role') ?? '')))
                          ])),
                )));
      case 'leave':
        if (await confirm(context,
            title: 'Leave this group?', action: 'Leave', destructive: true)) {
          try {
            await Api.post('$_base/groups/$id/leave');
            if (mounted) Navigator.pop(context);
          } catch (e) {
            if (mounted) toast(context, friendlyError(e), error: true);
          }
        }
      case 'block':
        final block = t['blockedByMe'] != true;
        if (!await confirm(context,
            title: block ? 'Block ${chatTitle(t)}?' : 'Unblock?',
            message: block ? 'They cannot message you.' : null,
            action: block ? 'Block' : 'Unblock',
            destructive: block)) {
          return;
        }
        await _do(() => Api.post('$_base/blocks', {
              'identity': identityKey(J.map(t['otherParticipant'])),
              'blocked': block
            }));
        if (mounted) setState(() => t['blockedByMe'] = block);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = t['isGroup'] == true;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(chatTitle(t), overflow: TextOverflow.ellipsis),
          Text(
              typing ??
                  (group
                      ? '${J.integer(t, 'group.memberCount')} members'
                      : t['online'] == true
                          ? 'Online'
                          : 'Offline'),
              style: context.text.bodySmall),
        ]),
        actions: [
          PopupMenuButton<String>(
              onSelected: _conversation,
              itemBuilder: (_) => [
                    if (group) ...[
                      const PopupMenuItem(
                          value: 'members', child: Text('Members')),
                      const PopupMenuItem(
                          value: 'leave', child: Text('Leave group')),
                    ] else
                      PopupMenuItem(
                          value: 'block',
                          child: Text(
                              t['blockedByMe'] == true ? 'Unblock' : 'Block')),
                    const PopupMenuItem(
                        value: 'report', child: Text('Report conversation')),
                  ])
        ],
      ),
      body: Column(children: [
        const _Offline(),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : messages.isEmpty
                  ? Center(
                      child: error != null
                          ? ErrorState(error!, onRetry: _load)
                          : const EmptyState(
                              icon: Icons.waving_hand_rounded,
                              title: 'Say hello'))
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(Space.m),
                      itemCount: messages.length + (more ? 1 : 0),
                      itemBuilder: (context, i) => i == messages.length
                          ? TextButton(
                              onPressed: () => _load(older: true),
                              child: const Text('Show earlier messages'))
                          : _bubble(messages.length - 1 - i, group)),
        ),
        if (uploading) const LinearProgressIndicator(),
        if (reply != null || editing != null)
          ListTile(
              dense: true,
              leading: Icon(
                  editing != null ? Icons.edit_rounded : Icons.reply_rounded),
              title: Text(
                  editing != null
                      ? 'Editing message'
                      : J.str(reply!, 'body') ?? 'Attachment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                  tooltip: 'Cancel',
                  onPressed: () => setState(() {
                        if (editing != null) input.clear();
                        reply = editing = null;
                      }),
                  icon: const Icon(Icons.close_rounded))),
        SafeArea(
          top: false,
          child: _readOnly || t['blockedByMe'] == true
              ? Padding(
                  padding: const EdgeInsets.all(Space.l),
                  child: Text(_readOnly
                      ? 'Only group administrators can post.'
                      : 'You blocked this person.'))
              : Padding(
                  padding: const EdgeInsets.all(Space.s),
                  child: Row(children: [
                    IconButton(
                        tooltip: 'Attach files',
                        onPressed:
                            uploading || editing != null ? null : _attach,
                        icon: const Icon(Icons.attach_file_rounded)),
                    Expanded(
                        child: TextField(
                            controller: input,
                            onChanged: _typing,
                            minLines: 1,
                            maxLines: 5,
                            maxLength: 4000,
                            buildCounter: (_,
                                    {required currentLength,
                                    required isFocused,
                                    maxLength}) =>
                                null,
                            textCapitalization: TextCapitalization.sentences,
                            decoration:
                                const InputDecoration(hintText: 'Message'))),
                    const SizedBox(width: Space.s),
                    IconButton.filled(
                        tooltip: 'Send',
                        onPressed: _send,
                        icon: const Icon(Icons.send_rounded)),
                  ]),
                ),
        ),
      ]),
    );
  }

  Widget _bubble(int i, bool group) {
    final m = messages[i];
    final own = m['own'] == true;
    final deleted = m['deleted'] == true;
    final when = J.date(m['createdAt'])?.toLocal();
    final before =
        i == 0 ? null : J.date(messages[i - 1]['createdAt'])?.toLocal();
    final newDay =
        when != null && (before == null || !DateUtils.isSameDay(when, before));
    final status = J.token(m, 'deliveryStatus');
    final quoted = m['replyToMessageId'] == null
        ? null
        : messages
            .where((x) => '${x['id']}' == '${m['replyToMessageId']}')
            .firstOrNull;
    final legacy = m['legacyAttachment'];
    if (m['isSystem'] == true) {
      return Padding(
          padding: const EdgeInsets.all(Space.s),
          child: Text(J.str(m, 'body') ?? '',
              textAlign: TextAlign.center, style: context.text.bodySmall));
    }
    return Column(
        crossAxisAlignment:
            own ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (newDay)
            Center(
                child: Padding(
                    padding: const EdgeInsets.all(Space.s),
                    child: Text(DateFormat('d MMM yyyy').format(when),
                        style: context.text.bodySmall))),
          ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth:
                    (MediaQuery.sizeOf(context).width * .8).clamp(200, 560)),
            child: Card(
              color: own
                  ? context.scheme.primaryContainer
                  : context.scheme.surfaceContainerHigh,
              margin: const EdgeInsets.symmetric(vertical: 3),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onLongPress: () => _menu(m),
                onTap: status == 'failed' ? () => _deliver(m) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: Space.m, vertical: Space.s),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (group && !own)
                          Text(J.str(m, 'sender.name') ?? '',
                              style: context.text.labelMedium
                                  ?.copyWith(color: context.scheme.primary)),
                        if (m['forwarded'] == true)
                          Text('Forwarded', style: context.text.bodySmall),
                        if (m['replyToMessageId'] != null)
                          Container(
                              decoration: BoxDecoration(
                                  border: Border(
                                      left: BorderSide(
                                          width: 3,
                                          color: context.scheme.primary))),
                              padding: const EdgeInsets.only(left: Space.s),
                              child: Text(
                                  quoted == null
                                      ? 'Earlier message'
                                      : J.str(quoted, 'body') ?? 'Attachment',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall)),
                        if (deleted)
                          const Text('Message deleted',
                              style: TextStyle(fontStyle: FontStyle.italic))
                        else if (J.str(m, 'body') case final String b)
                          Text(b),
                        for (final a in J.list(m['attachments']))
                          TextButton.icon(
                              onPressed: () => openRemoteDocument(
                                  context, J.str(a, 'downloadUrl') ?? '',
                                  title: J.str(a, 'name') ?? 'Attachment',
                                  fallbackExtension:
                                      '${a['name']}'.split('.').last),
                              icon: const Icon(Icons.description_rounded),
                              label: Text(J.str(a, 'name') ?? 'Attachment')),
                        if (legacy != null)
                          TextButton.icon(
                              onPressed: () => openLink(
                                  context,
                                  legacy is Map
                                      ? '${legacy['url'] ?? ''}'
                                      : '$legacy',
                                  'Attachment'),
                              icon: const Icon(Icons.description_rounded),
                              label: const Text('Attachment')),
                        if (J.list(m['reactions']).isNotEmpty)
                          Wrap(spacing: 4, children: [
                            for (final r in J.list(m['reactions']))
                              ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text('${r['emoji']} ${r['count']}'),
                                  side: r['mine'] == true
                                      ? BorderSide(
                                          color: context.scheme.primary)
                                      : null,
                                  onPressed: () => _do(() => Api.post(
                                      '$_base/messages/${m['id']}/reactions',
                                      {'emoji': r['emoji']})))
                          ]),
                        Text(
                            joinText([
                              if (when != null)
                                DateFormat('h:mm a').format(when),
                              if (m['editedAt'] != null) 'edited',
                              if (own)
                                switch (status) {
                                  'failed' => 'Not sent. Tap to try again',
                                  'sending' => 'Sending…',
                                  'seen' => 'Seen',
                                  'delivered' => 'Delivered',
                                  _ => 'Sent'
                                }
                            ]),
                            style: context.text.bodySmall?.copyWith(
                                color: status == 'failed'
                                    ? context.tpis.danger
                                    : null)),
                      ]),
                ),
              ),
            ),
          ),
        ]);
  }
}
