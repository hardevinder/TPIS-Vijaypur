import 'dart:async';

import 'package:flutter/material.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';
import '../models/student_message.dart';

({String label, IconData icon, Tone tone}) _kind(String type) => switch (type) {
      'FEE_REMINDER' => (
          label: 'Fee reminder',
          icon: Icons.receipt_long_rounded,
          tone: Tone.danger
        ),
      'TEACHER_MESSAGE' => (
          label: 'Teacher',
          icon: Icons.school_rounded,
          tone: Tone.info
        ),
      'STUDENT_QUERY' => (
          label: 'Query',
          icon: Icons.question_answer_rounded,
          tone: Tone.success
        ),
      'ACCOUNT_MESSAGE' => (
          label: 'Accounts',
          icon: Icons.account_balance_wallet_rounded,
          tone: Tone.warning
        ),
      'ADMIN_MESSAGE' => (
          label: 'School office',
          icon: Icons.admin_panel_settings_rounded,
          tone: Tone.neutral
        ),
      _ => (
          label: 'General',
          icon: Icons.chat_bubble_rounded,
          tone: Tone.neutral
        ),
    };

/// Messages from the school to the chosen child. The server checks that the
/// child belongs to the signed-in family.
class StudentMessagesScreen extends StatefulWidget {
  /// Opened from a notification.
  final int? openThreadId;
  const StudentMessagesScreen({super.key, this.openThreadId});

  @override
  State<StudentMessagesScreen> createState() => _StudentMessagesScreenState();
}

class _StudentMessagesScreenState extends State<StudentMessagesScreen> {
  static const _pageSize = 50;
  static const _filters = {
    '': 'All',
    'FEE_REMINDER': 'Fees',
    'TEACHER_MESSAGE': 'Teachers',
    'ACCOUNT_MESSAGE': 'Accounts',
    'ADMIN_MESSAGE': 'Office',
  };

  Family? _family;
  List<StudentMessageInboxItem> _rows = [];
  bool _loading = true, _more = false, _unreadOnly = false;
  Object? _error;
  String _type = '', _q = '';
  int _page = 1, _run = 0;
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _load();
    final id = widget.openThreadId ?? 0;
    if (id > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(id);
      });
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  Future<void> _load({int page = 1}) async {
    final run = ++_run;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final family = await Family.load();
      final got = J.rows(await Api.get('/api/messages/me', {
        'page': page,
        'limit': _pageSize,
        'type': _type,
        'q': _q.trim(),
        'unreadOnly': _unreadOnly,
        'admissionNumber': family.active,
      }));
      if (!mounted || run != _run) return;
      setState(() {
        _family = family;
        final fresh = [
          for (final r in got) StudentMessageInboxItem.fromJson(r)
        ];
        _rows = page == 1 ? fresh : [..._rows, ...fresh];
        _page = page;
        _more = got.length >= _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_rows.isNotEmpty) toast(context, friendlyError(e), error: true);
    }
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _rows = [];
    });
    _load();
  }

  Future<void> _open(int id) async {
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => StudentMessageThreadScreen(threadId: id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _type.isNotEmpty || _unreadOnly || _q.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: FamilyPage(onRefresh: _load, children: [
        if (_family case final Family f)
          ChildSwitcher(
              students: f.students,
              active: f.active,
              onChoose: (a) async {
                await Family.choose(a);
                if (mounted) _filter(() {});
              }),
        const SizedBox(height: Space.s),
        TextField(
            onChanged: (v) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 350),
                  () => mounted ? _filter(() => _q = v) : null);
            },
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
                hintText: 'Search by subject',
                prefixIcon: Icon(Icons.search_rounded))),
        const SizedBox(height: Space.s),
        Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
          for (final e in _filters.entries)
            ChoiceChip(
                label: Text(e.value),
                showCheckmark: false,
                selected: _type == e.key,
                onSelected: (_) => _filter(() => _type = e.key)),
          FilterChip(
              label: const Text('Unread'),
              selected: _unreadOnly,
              onSelected: (v) => _filter(() => _unreadOnly = v)),
        ]),
        const SizedBox(height: Space.m),
        if (_rows.isEmpty && _loading)
          const Skeleton(count: 5, height: 96)
        else if (_rows.isEmpty && _error != null)
          ErrorState(friendlyError(_error!), onRetry: _load)
        else if (_rows.isEmpty)
          EmptyState(
              icon: Icons.forum_rounded,
              title: filtered ? 'Nothing matches' : 'No messages yet',
              message: filtered
                  ? 'Try another word or filter.'
                  : 'Messages from teachers and the school office appear here.'),
        for (final r in _rows) _card(context, r),
        if (_more)
          Center(
            child: TextButton(
                onPressed: _loading ? null : () => _load(page: _page + 1),
                child: Text(_loading ? 'Loading…' : 'Show older messages')),
          ),
      ]),
    );
  }

  Widget _card(BuildContext context, StudentMessageInboxItem r) {
    final t = r.thread, last = t.latestMessage, kind = _kind(t.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        onTap: () => _open(t.id),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(kind.icon, color: kind.tone.of(context)),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                      fontWeight:
                          r.isUnread ? FontWeight.w800 : FontWeight.w500)),
              Text(
                  '${kind.label} · ${J.dayTime((t.lastMessageAt ?? t.createdAt)?.toLocal())}',
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
              if (last != null && last.body.isNotEmpty) ...[
                const SizedBox(height: Space.xs),
                Text(last.body, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ]),
          ),
          const SizedBox(width: Space.s),
          Column(children: [
            if (r.isUnread) const StatusPill('New', tone: Tone.danger),
            if (last?.attachments.isNotEmpty ?? false)
              Padding(
                padding: const EdgeInsets.only(top: Space.xs),
                child: Icon(Icons.attach_file_rounded,
                    semanticLabel: 'Has an attachment',
                    size: 20,
                    color: context.tpis.textSoft),
              ),
          ]),
        ]),
      ),
    );
  }
}

class StudentMessageThreadScreen extends StatefulWidget {
  final int threadId;
  const StudentMessageThreadScreen({super.key, required this.threadId});

  @override
  State<StudentMessageThreadScreen> createState() =>
      _StudentMessageThreadScreenState();
}

class _StudentMessageThreadScreenState
    extends State<StudentMessageThreadScreen> {
  final _reply = TextEditingController();
  StudentMessageThread? _thread;
  Family? _family;
  Object? _error;
  bool _loading = true, _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final family = await Family.load();
      final root = J.map(await Api.get('/api/messages/${widget.threadId}',
          {'admissionNumber': family.active}));
      if (root['thread'] is! Map) {
        throw const ApiException('This message could not be read.');
      }
      final thread = StudentMessageThread.fromJson(J.map(root['thread']));
      if (!mounted) return;
      setState(() {
        _family = family;
        _thread = thread;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      if (_thread != null) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final body = _reply.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await Api.post('/api/messages/${widget.threadId}/reply', {
        'body': body,
        if (_family?.active case final String a when a.isNotEmpty)
          'admissionNumber': a,
      });
      _reply.clear();
      if (mounted) await _load();
    } catch (e) {
      // The text stays in the box, so nothing has to be typed again.
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _thread;
    return Scaffold(
      appBar: AppBar(title: Text(t?.subject ?? 'Message'), actions: [
        IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: SafeArea(
        child: t == null
            ? _error == null
                ? const Padding(
                    padding: EdgeInsets.all(Space.gutter),
                    child: SingleChildScrollView(child: Skeleton(count: 4)))
                : ErrorState(friendlyError(_error!), onRetry: _load)
            : Readable(child: _conversation(context, t)),
      ),
    );
  }

  Widget _conversation(BuildContext context, StudentMessageThread t) =>
      Column(children: [
        Expanded(
          // Reversed, so it opens at the newest message.
          child: ListView(
              reverse: true,
              padding: const EdgeInsets.all(Space.gutter),
              children: [
                for (final m in t.messages.reversed) _bubble(context, m),
                Wrap(
                    alignment: WrapAlignment.center,
                    spacing: Space.s,
                    runSpacing: Space.xs,
                    children: [
                      StatusPill(_kind(t.type).label, tone: _kind(t.type).tone),
                      StatusPill(J.humanize(t.status), tone: Tone.neutral),
                      if (_family?.activeName case final String n
                          when n.isNotEmpty)
                        StatusPill(n, tone: Tone.neutral),
                    ]),
                const SizedBox(height: Space.m),
              ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
              Space.gutter, Space.s, Space.gutter, Space.m),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                  controller: _reply,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Write a reply')),
            ),
            const SizedBox(width: Space.s),
            ListenableBuilder(
              listenable: _reply,
              builder: (_, __) => IconButton.filled(
                  tooltip: 'Send',
                  onPressed:
                      _sending || _reply.text.trim().isEmpty ? null : _send,
                  icon: _sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, semanticsLabel: 'Sending'))
                      : const Icon(Icons.send_rounded)),
            ),
          ]),
        ),
      ]);

  Widget _bubble(BuildContext context, StudentThreadMessage m) {
    final mine = m.senderRole.toLowerCase() == 'student';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        margin: EdgeInsets.only(
            left: mine ? 40 : 0, right: mine ? 0 : 40, bottom: Space.m),
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
            color: mine
                ? context.scheme.primary.withValues(alpha: .14)
                : context.tpis.card,
            border: Border.all(color: context.tpis.stroke),
            borderRadius: BorderRadius.circular(Corner.m)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!mine)
                Text(m.displaySender,
                    style: context.text.labelLarge
                        ?.copyWith(color: context.scheme.primary)),
              if (m.body.isNotEmpty) SelectableText(m.body),
              for (final a in m.attachments)
                Material(
                    type: MaterialType.transparency,
                    child: AttachmentButton(url: a.url, name: a.name)),
              const SizedBox(height: Space.xs),
              Text(J.dayTime(m.createdAt?.toLocal(), fallback: ''),
                  style: context.text.labelSmall
                      ?.copyWith(color: context.tpis.textSoft)),
            ]),
      ),
    );
  }
}
