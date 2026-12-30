import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';

class StudentDiaryScreen extends StatefulWidget {
  /// Opened from a notification.
  final String? initialDiaryId;
  const StudentDiaryScreen({super.key, this.initialDiaryId});

  @override
  State<StudentDiaryScreen> createState() => _StudentDiaryScreenState();
}

class _StudentDiaryScreenState extends State<StudentDiaryScreen> {
  static const _pageSize = 20;

  Family _family = const Family([], '', '');
  List<Json> _rows = [];
  int _page = 0, _run = 0;
  bool _more = true, _loading = true, _openedInitial = false;
  Object? _error;
  DateTime? _date;
  String? _type;

  /// Acknowledged here since the list was loaded.
  final _acked = <String>{};
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _reload);
    _reload();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _reload() => _fetch(1);

  Future<void> _fetch(int page) async {
    final run = ++_run;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final family = await Family.load();
      final day = _date == null ? null : J.iso(_date!);
      final root = await Api.get(
          family.isSibling
              ? '/diaries/by-admission/${Uri.encodeComponent(family.active)}'
              : '/diaries/student/feed/list',
          {
            'page': page,
            'pageSize': _pageSize,
            'type': _type,
            'dateFrom': day,
            'dateTo': day,
          });
      if (!mounted || run != _run) return;
      final got = J.rows(root, const ['data', 'items', 'diaries', 'rows']);
      setState(() {
        _family = family;
        final known = page == 1 ? <String>{} : {for (final r in _rows) _id(r)};
        final fresh = [
          for (final r in got)
            if (known.add(_id(r))) r
        ];
        _rows = page == 1 ? fresh : [..._rows, ...fresh];
        _page = page;
        _more = got.length >= _pageSize && fresh.isNotEmpty;
        _loading = false;
      });
      _openInitial();
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_rows.isNotEmpty) toast(context, friendlyError(e), error: true);
    }
  }

  void _clearAndReload(VoidCallback change) {
    setState(() {
      change();
      _rows = [];
    });
    _reload();
  }

  void _openInitial() {
    if (_openedInitial || widget.initialDiaryId == null) return;
    final d = _rows.where((r) => _id(r) == widget.initialDiaryId).firstOrNull;
    if (d == null) return;
    _openedInitial = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open(d);
    });
  }

  static String _id(Json d) => J.str(d, 'id') ?? '';

  static ({String label, IconData icon, Tone tone}) _kind(Json d) =>
      switch (J.token(d, 'type')) {
        'homework' => (
            label: 'Homework',
            icon: Icons.menu_book_rounded,
            tone: Tone.info
          ),
        'remark' => (
            label: 'Remark',
            icon: Icons.rate_review_rounded,
            tone: Tone.warning
          ),
        'announcement' => (
            label: 'Announcement',
            icon: Icons.campaign_rounded,
            tone: Tone.success
          ),
        _ => (
            label: 'Note',
            icon: Icons.sticky_note_2_rounded,
            tone: Tone.neutral
          ),
      };

  bool _isAcked(Json d) =>
      _acked.contains(_id(d)) ||
      J.truthy(J.raw(d,
          'acknowledged|isAcknowledged|is_acknowledged|studentAcknowledged')) ||
      // The server sends only this student's acknowledgement.
      J.list(d['acknowledgements']).isNotEmpty;

  Future<void> _acknowledge(Json d) async {
    final id = _id(d);
    // The server files every acknowledgement under the signed-in student, so
    // none is sent while a brother's or sister's diary is shown.
    if (id.isEmpty || _family.isSibling || _isAcked(d)) return;
    try {
      await Api.post('/diaries/$id/ack');
      if (mounted) setState(() => _acked.add(id));
    } catch (e) {
      debugPrint('Diary acknowledgement failed: ${e.runtimeType}');
      if (mounted) {
        toast(
            context,
            'The school was not told that you read this. '
            'Open it again when you are online.',
            error: true);
      }
    }
  }

  void _open(Json d) {
    _acknowledge(d); // reading a note acknowledges it
    final k = _kind(d);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xxl),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                StatusPill(k.label, tone: k.tone),
                const SizedBox(width: Space.s),
                Expanded(
                    child: Text(J.day(d['date']),
                        style: c.text.bodySmall
                            ?.copyWith(color: c.tpis.textSoft))),
              ]),
              const SizedBox(height: Space.m),
              Text(J.str(d, 'title') ?? k.label, style: c.text.titleLarge),
              if (_by(d).isNotEmpty)
                Text(_by(d),
                    style: c.text.bodySmall?.copyWith(color: c.tpis.textSoft)),
              const SizedBox(height: Space.m),
              SelectableText(J.str(d, 'content') ?? 'No details were added.',
                  style: c.text.bodyLarge),
              if (J.list(d['attachments']).isNotEmpty) ...[
                const SectionTitle('Attachments'),
                for (final a in J.list(d['attachments']))
                  AttachmentButton(
                      url: J.str(a, 'url|fileUrl|file_url') ?? '',
                      name: J.str(a, 'name|originalName|fileName') ??
                          'Attachment'),
              ],
            ]),
      ),
    );
  }

  static String _by(Json d) => [
        J.str(d, 'subject.name|Subject.name'),
        J.str(d, 'createdBy.name|teacher.name|Teacher.name|creator.name'),
      ].whereType<String>().join(' · ');

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _date ?? DateTime.now(),
        firstDate: DateTime(2015),
        lastDate: DateTime.now().add(const Duration(days: 60)));
    if (d != null && mounted) _clearAndReload(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _date != null || _type != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Diary')),
      body: FamilyPage(onRefresh: _reload, children: [
        ChildSwitcher(
            students: _family.students,
            active: _family.active,
            onChoose: (a) async {
              await Family.choose(a);
              if (mounted) _clearAndReload(() {});
            }),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s),
          child: Wrap(spacing: Space.s, children: [
            for (final (label, type) in const [
              ('All', null),
              ('Homework', 'HOMEWORK'),
              ('Remarks', 'REMARK'),
              ('Announcements', 'ANNOUNCEMENT')
            ])
              ChoiceChip(
                  label: Text(label),
                  showCheckmark: false,
                  selected: _type == type,
                  onSelected: (_) => _clearAndReload(() => _type = type)),
            InputChip(
                avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(_date == null ? 'Any date' : J.day(_date)),
                deleteButtonTooltipMessage: 'Clear date',
                onPressed: _pickDate,
                onDeleted: _date == null
                    ? null
                    : () => _clearAndReload(() => _date = null)),
          ]),
        ),
        if (_rows.isEmpty && _loading)
          const Skeleton(count: 5, height: 96)
        else if (_rows.isEmpty && _error != null)
          ErrorState(friendlyError(_error!), onRetry: _reload)
        else if (_rows.isEmpty)
          EmptyState(
              icon: Icons.menu_book_rounded,
              title: filtered ? 'Nothing matches' : 'No diary notes yet',
              message: filtered
                  ? 'Try another date or type.'
                  : 'Homework and notes from teachers appear here.',
              action: filtered ? 'Clear filters' : null,
              onAction: () => _clearAndReload(() => _date = _type = null))
        else ...[
          for (var i = 0; i < _rows.length; i++) ...[
            if (i == 0 ||
                J.day(_rows[i]['date']) != J.day(_rows[i - 1]['date']))
              SectionTitle(_dayTitle(_rows[i]['date'])),
            _card(context, _rows[i]),
          ],
          if (_more)
            Padding(
              padding: const EdgeInsets.only(top: Space.s),
              child: OutlinedButton(
                  onPressed: _loading ? null : () => _fetch(_page + 1),
                  child: Text(_loading ? 'Loading…' : 'Show older notes')),
            ),
        ],
      ]),
    );
  }

  static String _dayTitle(dynamic v) {
    final d = J.date(v);
    if (d == null) return 'Undated';
    final today = DateUtils.dateOnly(DateTime.now());
    return switch (DateUtils.dateOnly(d).difference(today).inHours) {
      0 => 'Today',
      <= -23 && >= -25 => 'Yesterday',
      _ => DateFormat('EEEE, d MMMM yyyy').format(d),
    };
  }

  Widget _card(BuildContext context, Json d) {
    final k = _kind(d);
    final files = J.list(d['attachments']).length;
    final soft = context.text.bodySmall?.copyWith(color: context.tpis.textSoft);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        onTap: () => _open(d),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(k.icon, color: k.tone.of(context)),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(J.str(d, 'title') ?? k.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall),
              Text([k.label, if (_by(d).isNotEmpty) _by(d)].join(' · '),
                  style: soft),
              if (J.str(d, 'content') case final String text) ...[
                const SizedBox(height: Space.xs),
                Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
              if (files > 0 || (!_family.isSibling && _isAcked(d))) ...[
                const SizedBox(height: Space.s),
                Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
                  if (!_family.isSibling && _isAcked(d))
                    const StatusPill('Read', tone: Tone.success),
                  if (files > 0)
                    StatusPill(files == 1 ? '1 file' : '$files files',
                        tone: Tone.info),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
