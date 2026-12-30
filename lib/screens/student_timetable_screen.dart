import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';

/// What does not change from week to week.
class _Base {
  final Family family;
  final List<Json> periods, lessons, holidays;
  const _Base(this.family, this.periods, this.lessons, this.holidays);
}

typedef _Slot = ({
  String title,
  String time,
  List<Json> lessons,
  bool substitution
});

class StudentTimetableScreen extends StatefulWidget {
  const StudentTimetableScreen({super.key});
  @override
  State<StudentTimetableScreen> createState() => _StudentTimetableScreenState();
}

class _StudentTimetableScreenState extends State<StudentTimetableScreen> {
  static const _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday' //
  ];
  static final _today = DateUtils.dateOnly(DateTime.now());

  late DateTime _monday = _mondayOf(_today);
  late int _day = _today.weekday == DateTime.sunday ? 0 : _today.weekday - 1;
  int _child = 0;

  /// Substitutions by date, kept while the page is open.
  final _subs = <String, List<Json>>{};
  bool _subsFailed = false;

  static DateTime _mondayOf(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - 1));
  DateTime _date(int i) =>
      DateTime(_monday.year, _monday.month, _monday.day + i);

  Future<_Base> _load() async {
    final family = await Family.load();
    final path = family.isSibling
        ? '/period-class-teacher-subject/timetable/by-admission/'
            '${Uri.encodeComponent(family.active.replaceAll('/', '-').trim())}'
        : '/period-class-teacher-subject/student/timetable';
    final holidays = Api.get('/holidays')
        .then((v) => J.rows(v, const ['holidays', 'data', 'rows']))
        .catchError((_) => <Json>[]);
    final results = await Future.wait([
      Api.get('/periods')
          .then((v) => J.rows(v, const ['periods', 'data', 'rows'])),
      Api.get(path).then((v) => J.rows(v, const ['timetable', 'data', 'rows'])),
    ]);
    _subs.clear();
    if (!family.isSibling) await _loadSubs();
    return _Base(family, results[0], results[1], await holidays);
  }

  /// The server returns substitutions for the signed-in student only, so they
  /// are not shown on a brother's or sister's timetable.
  Future<void> _loadSubs() async {
    var failed = false;
    await Future.wait([
      for (var i = 0; i < _days.length; i++)
        if (J.iso(_date(i)) case final String day when !_subs.containsKey(day))
          Api.get('/substitutions/by-date/student', {'date': day})
              .then<void>((v) => _subs[day] = J.rows(v))
              .catchError((_) {
            failed = true;
          })
    ]);
    if (mounted) setState(() => _subsFailed = failed);
  }

  void _week(int by, bool sibling) {
    setState(() =>
        _monday = DateTime(_monday.year, _monday.month, _monday.day + 7 * by));
    if (!sibling) _loadSubs();
  }

  static String _time(Json p) {
    String one(String key) {
      final raw = J.str(p, key) ?? '';
      final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw);
      return m == null
          ? raw
          : DateFormat('h:mm a')
              .format(DateTime(2000, 1, 1, int.parse(m[1]!), int.parse(m[2]!)));
    }

    final a = one('start_time'), b = one('end_time');
    return a.isEmpty || b.isEmpty ? a + b : '$a – $b';
  }

  Json? _holiday(_Base d, DateTime day) {
    final classId =
        J.str(d.family.activeStudent ?? const {}, 'classId|class_id|class.id');
    Json? general;
    for (final h in d.holidays) {
      final on = J.date(J.raw(h, 'date|holiday_date'));
      if (on == null || !DateUtils.isSameDay(on, day)) continue;
      final c = J.str(h, 'classId|class_id|class.id');
      if (c == null) general = h;
      if (c != null && c == classId) return h;
    }
    return general;
  }

  List<_Slot> _slots(_Base d, int i) {
    final day = _days[i].toLowerCase();
    bool at(Json row, Json p) =>
        J.str(row, 'periodId|period_id') == J.str(p, 'id|periodId|period_id') &&
        J.token(row, 'day|Day') == day;
    final subs = d.family.isSibling
        ? const <Json>[]
        : _subs[J.iso(_date(i))] ?? const <Json>[];
    return [
      for (final p in d.periods)
        () {
          final sub = subs.where((s) => at(s, p)).take(1).toList();
          return (
            title: J.str(p, 'period_name|name') ?? 'Period',
            time: _time(p),
            lessons: sub.isNotEmpty
                ? sub
                : d.lessons.where((l) => at(l, p)).toList(),
            substitution: sub.isNotEmpty
          );
        }()
    ];
  }

  Future<void> _choose(String admission) async {
    await Family.choose(admission);
    if (mounted) setState(() => _child++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Timetable')),
        body: AsyncView<_Base>(
          reloadKey: _child,
          load: _load,
          errorText: friendlyError,
          builder: (context, d, reload) {
            final wide = context.isWide && d.periods.isNotEmpty;
            return FamilyPage(maxWidth: 1200, onRefresh: reload, children: [
              ChildSwitcher(
                  students: d.family.students,
                  active: d.family.active,
                  onChoose: _choose),
              _weekBar(context, d.family.isSibling),
              if (_subsFailed && !d.family.isSibling)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.m),
                  child: ToneNote(Icons.info_outline_rounded,
                      'Teacher changes for this week could not be checked.',
                      tone: Tone.warning,
                      trailing: TextButton(
                          onPressed: _loadSubs, child: const Text('Retry'))),
                ),
              if (d.periods.isEmpty || d.lessons.isEmpty)
                const EmptyState(
                    icon: Icons.view_timeline_rounded,
                    title: 'No timetable yet',
                    message:
                        'The timetable appears here when the school publishes it.')
              else if (wide)
                _table(context, d)
              else ...[
                _dayBar(context, d),
                const SizedBox(height: Space.m),
                AnimatedSwitcher(
                  duration: context.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: Column(
                      key: ValueKey('$_monday/$_day'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _dayList(context, d, _day)),
                ),
              ],
            ]);
          },
        ),
      );

  Widget _weekBar(BuildContext context, bool sibling) {
    final end = _date(5);
    final current = _monday == _mondayOf(_today);
    return Row(children: [
      IconButton(
          tooltip: 'Previous week',
          onPressed: () => _week(-1, sibling),
          icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
        child: Column(children: [
          Text(
              '${DateFormat(_monday.month == end.month ? 'd' : 'd MMM').format(_monday)}'
              ' – ${DateFormat('d MMM yyyy').format(end)}',
              textAlign: TextAlign.center,
              style: context.text.titleMedium),
          if (current)
            Text('This week',
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft))
          else
            TextButton(
                onPressed: () {
                  setState(() => _monday = _mondayOf(_today));
                  if (!sibling) _loadSubs();
                },
                child: const Text('Go to this week')),
        ]),
      ),
      IconButton(
          tooltip: 'Next week',
          onPressed: () => _week(1, sibling),
          icon: const Icon(Icons.chevron_right_rounded)),
    ]);
  }

  Widget _dayBar(BuildContext context, _Base d) => Row(children: [
        for (var i = 0; i < _days.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Semantics(
                button: true,
                selected: i == _day,
                label: DateFormat('EEEE d MMMM').format(_date(i)),
                excludeSemantics: true,
                child: Material(
                  color: i == _day ? context.scheme.primary : context.tpis.card,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Corner.s),
                      side: BorderSide(
                          color: _date(i) == _today
                              ? context.scheme.primary
                              : context.tpis.stroke)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Corner.s),
                    onTap: () => setState(() => _day = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: Space.s, horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                              color: i == _day
                                  ? context.scheme.onPrimary
                                  : _holiday(d, _date(i)) != null
                                      ? context.tpis.info
                                      : null),
                          child: Column(children: [
                            Text(_days[i].substring(0, 3),
                                style: const TextStyle(fontSize: 12)),
                            Text('${_date(i).day}',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);

  List<Widget> _dayList(BuildContext context, _Base d, int i) {
    final h = _holiday(d, _date(i));
    if (h != null) {
      return [
        EmptyState(
            icon: Icons.celebration_rounded,
            title: J.str(h, 'description|name|title') ?? 'Holiday',
            message:
                'No classes on ${DateFormat('EEEE, d MMMM').format(_date(i))}.')
      ];
    }
    return [
      for (final s in _slots(d, i))
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: TCard(
            padding: const EdgeInsets.all(Space.m),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 84 *
                    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title, style: context.text.labelLarge),
                      if (s.time.isNotEmpty)
                        Text(s.time.replaceFirst(' – ', '\n'),
                            style: context.text.bodySmall
                                ?.copyWith(color: context.tpis.textSoft)),
                    ]),
              ),
              const SizedBox(width: Space.m),
              Expanded(child: _lessons(context, s)),
            ]),
          ),
        )
    ];
  }

  Widget _lessons(BuildContext context, _Slot s) => s.lessons.isEmpty
      ? Text('Free', style: TextStyle(color: context.tpis.textSoft))
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final l in s.lessons) ...[
            Text(J.str(l, 'Subject.name|subject.name') ?? 'Class',
                style: context.text.titleSmall),
            if (J.str(l, 'Teacher.name|teacher.name') case final String t)
              Text(t,
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
          ],
          if (s.substitution) ...[
            const SizedBox(height: Space.xs),
            const StatusPill('Substitute teacher', tone: Tone.success),
          ],
        ]);

  /// Whole week at once on tablets.
  Widget _table(BuildContext context, _Base d) {
    Widget cell(Widget child) =>
        Padding(padding: const EdgeInsets.all(Space.m), child: child);
    return TCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const FixedColumnWidth(150),
          border: TableBorder.all(color: context.tpis.stroke),
          children: [
            TableRow(
                decoration: BoxDecoration(color: context.tpis.muted),
                children: [
                  cell(Text('Day', style: context.text.labelLarge)),
                  for (final p in d.periods)
                    cell(Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(J.str(p, 'period_name|name') ?? 'Period',
                              style: context.text.labelLarge),
                          Text(_time(p), style: context.text.bodySmall),
                        ])),
                ]),
            for (var i = 0; i < _days.length; i++)
              TableRow(
                  decoration: _date(i) == _today
                      ? BoxDecoration(
                          color: context.scheme.primary.withValues(alpha: .08))
                      : null,
                  children: [
                    cell(Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_days[i], style: context.text.labelLarge),
                          Text(DateFormat('d MMM').format(_date(i)),
                              style: context.text.bodySmall),
                        ])),
                    if (_holiday(d, _date(i)) case final Json h)
                      for (var k = 0; k < d.periods.length; k++)
                        cell(Text(
                            k == 0
                                ? J.str(h, 'description|name|title') ??
                                    'Holiday'
                                : '',
                            style: TextStyle(color: context.tpis.info)))
                    else
                      for (final s in _slots(d, i)) cell(_lessons(context, s)),
                  ]),
          ],
        ),
      ),
    );
  }
}
