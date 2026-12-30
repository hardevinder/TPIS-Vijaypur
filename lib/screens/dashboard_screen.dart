import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../auth/role_manager.dart';
import '../constants/constants.dart';
import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/attendance.dart';
import '../core/util/json.dart';
import '../features/shell/app_router.dart';
import 'student_fee_screen.dart' show normalizeAdmissionForPath;

/// What is known about one child. Null means the server has not answered, so
/// a failed request is never shown as "nothing".
class _Overview {
  final Family family;
  _Overview(this.family);

  Json? profile;
  AttendanceSummary? month;
  double? fees, transport;
  int? diary, unread;
  List<Json>? toDo, circulars, periods;
  List<(String, double)> siblingDues = [];

  /// Parts whose last request has finished, whether it worked or not.
  final done = <String>{};
}

/// Everything about one child on a single page.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _links = [
    ('Attendance', '/attendance', Icons.calendar_today_rounded),
    ('Assignments', '/assignments', Icons.task_alt_rounded),
    ('Lesson plans', '/student/lesson-plans', Icons.auto_stories_rounded),
    (
      'Achievements',
      '/student/activities-achievements',
      Icons.emoji_events_rounded
    ),
    ('My documents', '/document-vault', Icons.shield_rounded),
    ('Exam seat', '/student/exam-seat', Icons.event_seat_rounded),
    ('School chat', '/school-chat', Icons.chat_bubble_rounded),
    ('Calendar', '/student/academic-calendar', Icons.calendar_month_rounded),
  ];

  _Overview? _o;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final family = await Family.load();
    if (!mounted) return;
    var o = _o;
    if (o == null || !Family.same(o.family.active, family.active)) {
      setState(() => _o = o = _Overview(family));
    }
    final view = o!;
    final adm = family.active;
    final path = normalizeAdmissionForPath(adm);

    // A late answer for another child lands in that child's own object.
    Future<void> part(String name, Future<void> Function() load) async {
      try {
        await load();
      } catch (e) {
        debugPrint('Dashboard $name failed: ${e.runtimeType}');
      }
      view.done.add(name);
      if (mounted && identical(view, _o)) setState(() {});
    }

    await Future.wait([
      part('profile', () async {
        final p = await _profile(family);
        if (p != null) view.profile = p;
      }),
      part('fees', () async {
        final d = J.map(await Api.get('/StudentsApp/admission/$path/fees'));
        final van = J.map(d['vanFee']);
        double n(String key) => J.number(van, key) ?? 0;
        view.transport = (n('perHeadTotalDue|transportCost') -
                n('totalVanFeeReceived') -
                n('totalVanFeeConcession'))
            .clamp(0, double.infinity)
            .toDouble();
        view.fees = J.list(d['feeDetails']).fold<double>(
            0,
            (sum, f) =>
                sum + (J.number(f, 'finalAmountDue|final_amount_due') ?? 0));
      }),
      part('unread', () async {
        final d = J.map(await Api.get('/api/messages/me',
            {'limit': 1, 'unreadOnly': true, 'admissionNumber': adm}));
        view.unread =
            J.number(d, 'pagination.total')?.toInt() ?? J.rows(d).length;
      }),
      part('circulars', () async {
        view.circulars = (J.rows(
                await Api.get('/circulars', {'admissionNumber': adm}),
                const ['circulars', 'data', 'rows'])
              ..removeWhere((c) => J.token(c, 'audience') == 'teacher')
              ..sort((a, b) => (J.date(b['createdAt']) ?? DateTime(0))
                  .compareTo(J.date(a['createdAt']) ?? DateTime(0))))
            .take(3)
            .toList();
      }),
      part('periods', () async => view.periods = await _today(family, path)),
      // The server reads these for the signed-in student only.
      if (!family.isSibling) ...[
        part('month', () async {
          final now = DateTime.now();
          view.month = AttendanceSummary(
              J.rows(await Api.get('/attendance/student/me')).where((r) {
            final d = J.date(r['date']);
            return d != null && d.month == now.month && d.year == now.year;
          }));
        }),
        part('diary', () async {
          final d = J.map(await Api.get('/diaries/student/feed/list',
              {'page': 1, 'pageSize': 1, 'onlyUnacknowledged': true}));
          view.diary = J.number(d, 'pagination.total')?.toInt();
        }),
        part('toDo', () async => view.toDo = await _assignments()),
      ],
    ]);
    if (J.str(view.profile ?? const {}, 'id') case final String id) {
      await part('siblings', () async {
        final d = J.map(await Api.get('/students/$id/siblings-with-due'));
        view.siblingDues = [
          for (final s in J.list(d['siblings']))
            if ((J.number(s, 'totals.grandTotal') ?? 0) > 0)
              (
                J.str(s, 'name') ?? 'Brother or sister',
                J.number(s, 'totals.grandTotal')!
              )
        ];
      });
    }
  }

  /// The fullest answer first. `/students/me` needs a permission and the
  /// admission number lookup a family check, which some servers lack;
  /// `/StudentsApp/me` needs only the student's own sign-in.
  static Future<Json?> _profile(Family f) async {
    for (final path in [
      if (!f.isSibling) ...['students/me', 'StudentsApp/me'],
      'students/admission/${normalizeAdmissionForPath(f.active)}',
    ]) {
      try {
        final body = J.map(await Api.get('/$path'));
        final s = body['student'] is Map ? J.map(body['student']) : body;
        if (Family.same(s['admission_number'], f.active)) return s;
      } catch (e) {
        debugPrint('Student profile failed: ${e.runtimeType}');
      }
    }
    return null;
  }

  static Future<List<Json>> _today(Family f, String path) async {
    final results = await Future.wait([
      Api.get('/periods')
          .then((v) => J.rows(v, const ['periods', 'data', 'rows'])),
      Api.get(f.isSibling
              ? '/period-class-teacher-subject/timetable/by-admission/$path'
              : '/period-class-teacher-subject/student/timetable')
          .then((v) => J.rows(v, const ['timetable', 'data', 'rows'])),
    ]);
    final day = DateFormat('EEEE').format(DateTime.now());
    final lessons = {
      for (final r in results[1])
        if (J.str(r, 'day') == day) J.str(r, 'periodId'): r
    };
    return [
      for (final p in results[0])
        if (lessons[J.str(p, 'id')] case final Json lesson)
          {...lesson, 'period': p}
    ]..sort((a, b) => (J.str(a, 'period.start_time') ?? '')
        .compareTo(J.str(b, 'period.start_time') ?? ''));
  }

  /// Work not handed in, nearest date first.
  static Future<List<Json>> _assignments() async {
    final rows = J.rows(await Api.get('/student-assignments/student'),
        const ['assignments', 'data', 'rows']);
    final open = <Json>[];
    for (final a in rows) {
      final mine = J.list(a['StudentAssignments']).firstOrNull ?? const {};
      if (const {'submitted', 'graded'}.contains(J.token(mine, 'status'))) {
        continue;
      }
      open.add({...a, 'due': J.raw(mine, 'dueDate|due_date')});
    }
    return open
      ..sort((a, b) => (J.date(a['due']) ?? DateTime(9999))
          .compareTo(J.date(b['due']) ?? DateTime(9999)));
  }

  static bool _isLate(Json a) {
    final due = J.date(a['due']);
    return due != null &&
        DateTime.now().isAfter(DateTime(due.year, due.month, due.day + 1));
  }

  static DateTime? _time(Json lesson, String key) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})')
        .firstMatch(J.str(lesson, 'period.$key') ?? '');
    if (m == null) return null;
    final now = DateTime.now();
    return DateTime(
        now.year, now.month, now.day, int.parse(m[1]!), int.parse(m[2]!));
  }

  Future<void> _go(String route) async {
    await Navigator.pushNamed(context, route);
    if (mounted) _load(); // read messages, paid fees and so on
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard'), actions: [
        IconButton(
            tooltip: 'Notifications',
            onPressed: () => _go('/notifications'),
            icon: const Icon(Icons.notifications_rounded)),
      ]),
      body: o == null
          ? const SizedBox.shrink()
          : FamilyPage(onRefresh: _load, children: _sections(context, o)),
    );
  }

  List<Widget> _sections(BuildContext context, _Overview o) {
    final p = o.profile ?? o.family.activeStudent ?? const <String, dynamic>{};
    final group = Family.classOf(p).isNotEmpty
        ? Family.classOf(p)
        : Family.classOf(o.family.activeStudent);
    final self = !o.family.isSibling;
    final due = o.fees == null ? null : o.fees! + (o.transport ?? 0);
    final late = o.toDo?.where(_isLate).length ?? 0;
    // "…" while waiting, "—" when the request failed.
    String shown(String part, String? value) =>
        value ?? (o.done.contains(part) ? '—' : '…');

    return [
      ChildSwitcher(
          students: o.family.students,
          active: o.family.active,
          onChoose: (a) async {
            await Family.choose(a);
            if (mounted) _load();
          }),
      const SizedBox(height: Space.s),
      PageHero(
        icon: Icons.school_rounded,
        title: J.str(p, 'name') ?? o.family.active,
        subtitle: [
          if (group.isNotEmpty) 'Class $group',
          'Admission number ${J.str(p, 'admission_number') ?? o.family.active}',
        ].join('\n'),
      ),
      const SizedBox(height: Space.m),
      TileGrid(children: [
        if (self)
          StatTile(
              label: 'Attendance this month',
              value: shown(
                  'month',
                  o.month == null
                      ? null
                      : o.month!.percent == null
                          ? 'Not marked'
                          : '${o.month!.percent!.round()}%'),
              icon: Icons.event_available_rounded,
              onTap: () => _go('/attendance')),
        StatTile(
            label: 'Fees and transport due',
            value: shown('fees', due == null ? null : J.money(due)),
            helper: due == null
                ? (o.done.contains('fees') ? 'View fees' : null)
                : (o.transport ?? 0) > 0
                    ? 'Transport ${J.money(o.transport!)}'
                    : null,
            icon: Icons.payments_rounded,
            color: (due ?? 0) > 0 ? context.tpis.warning : null,
            onTap: () => _go('/fee-details')),
        if (self) ...[
          StatTile(
              label: 'Assignments to do',
              value: shown('toDo', o.toDo == null ? null : '${o.toDo!.length}'),
              helper: late > 0 ? '$late overdue' : null,
              icon: Icons.assignment_rounded,
              color: late > 0 ? context.tpis.danger : null,
              onTap: () => _go('/assignments')),
          StatTile(
              label: 'Diary notes to read',
              value: shown('diary', o.diary == null ? null : '${o.diary}'),
              icon: Icons.menu_book_rounded,
              onTap: () => _go('/diaries')),
        ],
        StatTile(
            label: 'Unread messages',
            value: shown('unread', o.unread == null ? null : '${o.unread}'),
            icon: Icons.mark_chat_unread_rounded,
            color: (o.unread ?? 0) > 0 ? context.tpis.danger : null,
            onTap: () => _go('/messages')),
      ]),
      if (!self) ...[
        const SizedBox(height: Space.m),
        const ToneNote(
            Icons.info_outline_rounded,
            'Attendance and assignments are shown only for the student who '
            'signed in.'),
      ],
      for (final (name, amount) in o.siblingDues) ...[
        const SizedBox(height: Space.m),
        ToneNote(
            Icons.family_restroom_rounded, '$name has ${J.money(amount)} due',
            tone: Tone.warning),
      ],
      ..._timetable(context, o),
      if (self && (o.toDo?.isNotEmpty ?? false)) ...[
        SectionTitle('Assignments',
            action: 'See all', onAction: () => _go('/assignments')),
        for (final a in o.toDo!.take(3))
          _row(context, Icons.assignment_rounded, J.str(a, 'title') ?? 'Work',
              'Due ${J.day(a['due'])}',
              onTap: () => _go('/assignments'),
              trailing: _isLate(a) ? const StatusPill('Overdue') : null),
      ],
      if (o.circulars?.isNotEmpty ?? false) ...[
        SectionTitle('Circulars',
            action: 'See all', onAction: () => _go('/circulars')),
        for (final c in o.circulars!)
          _row(context, Icons.campaign_rounded, J.str(c, 'title') ?? 'Circular',
              J.day(c['createdAt']),
              onTap: () => _go('/circulars')),
      ],
      ..._details(context, o, p),
      const SectionTitle('More'),
      Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
        for (final (label, route, icon) in _links)
          if (AppRouter.canOpen(route, AppRoles.student))
            ActionChip(
                avatar: Icon(icon),
                label: Text(label),
                onPressed: () => _go(route)),
      ]),
    ];
  }

  Widget _row(BuildContext context, IconData icon, String title, String text,
          {VoidCallback? onTap, Widget? trailing}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: Space.s),
        child: TCard(
          onTap: onTap,
          padding: const EdgeInsets.all(Space.m),
          child: Row(children: [
            IconBadge(icon, size: 40),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall),
                    Text(text,
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                  ]),
            ),
            if (trailing != null) ...[
              const SizedBox(width: Space.s),
              trailing,
            ],
          ]),
        ),
      );

  List<Widget> _timetable(BuildContext context, _Overview o) {
    final rows = o.periods;
    if (rows == null && !o.done.contains('periods')) return const [];
    final now = DateTime.now();
    // What is still to come; the Timetable page has the whole day.
    final left = [
      for (final r in rows ?? const <Json>[])
        if (_time(r, 'end_time')?.isAfter(now) ?? true) r
    ];
    return [
      SectionTitle('Today',
          action: 'Timetable', onAction: () => _go('/timetable')),
      if (left.isEmpty)
        Text(
            rows == null
                ? 'The timetable could not be loaded.'
                : rows.isEmpty
                    ? 'No periods today.'
                    : 'All periods are over for today.',
            style: TextStyle(color: context.tpis.textSoft)),
      for (final r in left)
        _row(
            context,
            Icons.schedule_rounded,
            J.str(r, 'Subject.name') ?? 'Lesson',
            [
              if (_time(r, 'start_time') case final DateTime t)
                DateFormat('h:mm a').format(t),
              J.str(r, 'Teacher.name'),
            ].whereType<String>().join(' · '),
            trailing: (_time(r, 'start_time')?.isBefore(now) ?? false)
                ? const StatusPill('Now', tone: Tone.success)
                : null),
    ];
  }

  List<Widget> _details(BuildContext context, _Overview o, Json p) {
    String? person(String who) {
      final text = [J.str(p, '${who}_name'), J.str(p, '${who}_phone')]
          .whereType<String>()
          .join(' · ');
      return text.isEmpty ? null : text;
    }

    final born = J.date(J.raw(p, 'Date_Of_Birth|date_of_birth|dob'));
    final now = DateTime.now();
    final age = born == null
        ? null
        : now.year -
            born.year -
            (now.month > born.month ||
                    now.month == born.month && now.day >= born.day
                ? 0
                : 1);
    final file = J.str(p, 'photo');
    final photo = J.str(p, 'photo_url|photoUrl') ??
        (file == null
            ? null
            : '${Constants.apiBase}/uploads/photoes/students/${Uri.encodeComponent(file)}');
    final cost = J.number(p, 'Transportation.Cost');
    final waiting = o.profile == null && !o.done.contains('profile');
    final facts = {
      'Father': o.profile == null ? null : person('father') ?? '—',
      'Mother': o.profile == null ? null : person('mother') ?? '—',
      'Date of birth': born == null
          ? null
          : '${J.day(born)}${age! < 0 ? '' : ' ($age years)'}',
      'Blood group': J.str(p, 'b_group|blood_group|bloodGroup'),
      'Session': J.str(p, 'Session.name'),
      'Address': J.str(p, 'address'),
      'Bus route': J.str(p, 'Transportation.RouteName'),
      'Route fee': cost == null ? null : J.money(cost),
    };
    return [
      const SectionTitle('Student details'),
      if (waiting)
        const Skeleton(count: 2)
      else
        TCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (photo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.m),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ClipOval(
                    child: CachedNetworkImage(
                        imageUrl: photo,
                        width: 72,
                        height: 72,
                        memCacheWidth: 216,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            Monogram(J.str(p, 'name') ?? '', size: 72),
                        errorWidget: (_, __, ___) =>
                            Monogram(J.str(p, 'name') ?? '', size: 72)),
                  ),
                ),
              ),
            if (o.profile == null)
              const Text('Could not load the parents\' details. '
                  'Pull down to try again.'),
            for (final e in facts.entries)
              if (e.value != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.key,
                            style: context.text.bodySmall
                                ?.copyWith(color: context.tpis.textSoft)),
                        Text(e.value!),
                      ]),
                ),
          ]),
        ),
    ];
  }
}
