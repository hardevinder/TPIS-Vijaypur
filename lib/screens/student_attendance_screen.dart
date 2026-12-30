import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/attendance.dart';
import '../core/util/json.dart';

class StudentAttendanceScreen extends StatelessWidget {
  const StudentAttendanceScreen({super.key});

  static Future<(List<Json>, List<Json>)> _load() async {
    // Holidays only decorate the calendar; the page works without them.
    final holidays = Api.get('/holidays')
        .then((v) => J.rows(v, const ['holidays', 'data', 'rows']))
        .catchError((_) => <Json>[]);
    final rows = J.rows(await Api.get('/attendance/student/me'));
    return (rows, await holidays);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Attendance')),
        body: AsyncView<(List<Json>, List<Json>)>(
          load: _load,
          errorText: friendlyError,
          builder: (context, d, reload) =>
              _Calendar(records: d.$1, holidays: d.$2, onRefresh: reload),
        ),
      );
}

typedef _Mark = ({String label, Tone tone, IconData icon});

class _Calendar extends StatefulWidget {
  final List<Json> records, holidays;
  final Future<void> Function() onRefresh;
  const _Calendar(
      {required this.records, required this.holidays, required this.onRefresh});
  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  static final _today = DateUtils.dateOnly(DateTime.now());
  DateTime _month = DateTime(_today.year, _today.month);
  DateTime _day = _today;
  Map<DateTime, Json> _byDay = {};
  Map<DateTime, Json> _holidays = {};

  @override
  void initState() {
    super.initState();
    _index();
  }

  @override
  void didUpdateWidget(_Calendar old) {
    super.didUpdateWidget(old);
    _index();
  }

  void _index() {
    _byDay = {
      for (final r in widget.records)
        if (J.date(J.raw(r, 'date|attendanceDate|dateString'))
            case final DateTime d)
          DateUtils.dateOnly(d): r
    };
    final classId = widget.records
        .map((r) => J.str(r, 'student.class_id|student.classId|class_id'))
        .whereType<String>()
        .firstOrNull;
    // Holidays of other classes are not this student's.
    _holidays = {};
    for (final h in widget.holidays) {
      final d = J.date(J.raw(h, 'date|holiday_date'));
      final c = J.str(h, 'classId|class_id|class.id');
      if (d == null || (c != null && c != classId)) continue;
      final day = DateUtils.dateOnly(d);
      if (c != null || !_holidays.containsKey(day)) _holidays[day] = h;
    }
  }

  static String _holidayName(Json h) =>
      J.str(h, 'description|name|title|reason')?.trim() ?? 'Holiday';

  _Mark? _mark(DateTime d) {
    if (_holidays[d] != null) {
      return (label: 'Holiday', tone: Tone.info, icon: Icons.celebration);
    }
    final r = _byDay[d];
    if (r != null) {
      final s = J.token(r, 'status');
      if (s.contains('half')) {
        return (
          label: 'Half day',
          tone: Tone.warning,
          icon: Icons.contrast_rounded
        );
      }
      return switch (s) {
        'present' => (
            label: 'Present',
            tone: Tone.success,
            icon: Icons.check_rounded
          ),
        'late' => (
            label: 'Late',
            tone: Tone.warning,
            icon: Icons.schedule_rounded
          ),
        'absent' => (
            label: 'Absent',
            tone: Tone.danger,
            icon: Icons.close_rounded
          ),
        'leave' => (
            label: 'On leave',
            tone: Tone.warning,
            icon: Icons.event_busy_rounded
          ),
        _ => (
            label: J.humanize(s),
            tone: Tone.neutral,
            icon: Icons.remove_rounded
          ),
      };
    }
    return null;
  }

  void _move(int by) => setState(() {
        _month = DateTime(_month.year, _month.month + by);
        _day = DateUtils.isSameMonth(_month, _today) ? _today : _month;
      });

  Future<void> _pick() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _day,
        firstDate: DateTime(_today.year - 12),
        lastDate: DateTime(_today.year + 1, 12, 31));
    if (d == null || !mounted) return;
    setState(() {
      _month = DateTime(d.year, d.month);
      _day = d;
    });
  }

  @override
  Widget build(BuildContext context) {
    final month = AttendanceSummary([
      for (final e in _byDay.entries)
        if (DateUtils.isSameMonth(e.key, _month)) e.value
    ]);
    final overall = AttendanceSummary(_byDay.values);
    String pct(double? v) => v == null ? '–' : '${v.toStringAsFixed(1)}%';
    final next = (_holidays.keys.where((d) => !d.isBefore(_today)).toList()
          ..sort())
        .firstOrNull;
    final monthHolidays = _holidays.keys
        .where((d) => DateUtils.isSameMonth(d, _month))
        .toList()
      ..sort();
    final name = J.str(
        widget.records.firstOrNull ?? const {}, 'student.name|studentName');
    final details =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _selected(context),
      if (next != null) ...[
        const SizedBox(height: Space.m),
        ToneNote(
            Icons.celebration_rounded,
            'Next holiday: ${_holidayName(_holidays[next]!)}, '
            '${DateFormat('EEE d MMM').format(next)}'),
      ],
      if (monthHolidays.isNotEmpty) ...[
        const SectionTitle('Holidays this month'),
        TCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final d in monthHolidays)
              ListTile(
                  leading: IconBadge(Icons.celebration_rounded,
                      size: 38, color: context.tpis.info),
                  title: Text(_holidayName(_holidays[d]!)),
                  subtitle: Text(DateFormat('EEEE, d MMMM').format(d))),
          ]),
        ),
      ],
    ]);
    final calendar =
        TCard(padding: const EdgeInsets.all(Space.m), child: _grid(context));

    return FamilyPage(maxWidth: 1000, onRefresh: widget.onRefresh, children: [
      PageHero(
        title: pct(overall.percent),
        subtitle: [
          'Overall attendance',
          if (name != null) name,
        ].join(' · '),
        icon: Icons.event_available_rounded,
        child: HeroFigures({
          DateFormat('MMM').format(_month): pct(month.percent),
          'Present': '${month.present + month.late}',
          'Absent': '${month.absent}',
          'Leave': '${month.leave}',
          if (month.half > 0) 'Half days': '${month.half}',
        }),
      ),
      const SizedBox(height: Space.m),
      if (context.isWide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: calendar),
          const SizedBox(width: Space.l),
          Expanded(flex: 2, child: details),
        ])
      else ...[
        calendar,
        const SizedBox(height: Space.m),
        details,
      ],
    ]);
  }

  Widget _selected(BuildContext context) {
    final m = _mark(_day);
    final h = _holidays[_day];
    final remark = J.str(_byDay[_day] ?? const {}, 'remarks')?.trim() ?? '';
    final text = h != null
        ? _holidayName(h)
        : m?.label ??
            (_day.weekday == DateTime.sunday
                ? 'Sunday'
                : _day.isAfter(_today)
                    ? 'Not yet'
                    : 'Not marked');
    return TCard(
      child: Row(children: [
        IconBadge(m?.icon ?? Icons.calendar_today_rounded,
            color: (m?.tone ?? Tone.neutral).of(context)),
        const SizedBox(width: Space.m),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(DateFormat('EEEE, d MMMM yyyy').format(_day),
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft)),
            Text(text, style: context.text.titleMedium),
            if (remark.isNotEmpty) Text(remark),
          ]),
        ),
      ]),
    );
  }

  Widget _grid(BuildContext context) {
    final lead = DateTime(_month.year, _month.month).weekday % 7;
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    return Column(children: [
      Row(children: [
        IconButton(
            tooltip: 'Previous month',
            onPressed: () => _move(-1),
            icon: const Icon(Icons.chevron_left_rounded)),
        Expanded(
            child: TextButton(
                onPressed: _pick,
                child: Text(DateFormat('MMMM yyyy').format(_month),
                    style: context.text.titleMedium))),
        IconButton(
            tooltip: 'Next month',
            onPressed: () => _move(1),
            icon: const Icon(Icons.chevron_right_rounded)),
      ]),
      ExcludeSemantics(
        child: Row(children: [
          for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
            Expanded(
                child: Text(d,
                    textAlign: TextAlign.center,
                    style: context.text.labelMedium
                        ?.copyWith(color: context.tpis.textSoft))),
        ]),
      ),
      const SizedBox(height: Space.xs),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1 / (1.05 * scale),
        children: [
          for (var i = 0; i < lead; i++) const SizedBox.shrink(),
          for (var i = 1; i <= days; i++)
            _cell(context, DateTime(_month.year, _month.month, i)),
        ],
      ),
      const SizedBox(height: Space.m),
      Wrap(spacing: Space.l, runSpacing: Space.xs, children: [
        for (final (label, tone) in const [
          ('Present', Tone.success),
          ('Absent', Tone.danger),
          ('Leave, late or half day', Tone.warning),
          ('Holiday', Tone.info)
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 10, color: tone.of(context)),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: context.text.labelMedium)),
          ]),
      ]),
    ]);
  }

  Widget _cell(BuildContext context, DateTime d) {
    final m = _mark(d);
    final selected = d == _day;
    final color = m?.tone.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat('d MMMM').format(d)}, ${m?.label ?? 'not marked'}'
          '${d == _today ? ', today' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: color?.withValues(alpha: .15) ?? Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Corner.s),
              side: selected
                  ? BorderSide(color: context.scheme.primary, width: 2)
                  : BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _day = d),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${d.day}',
                    style: context.text.bodyMedium?.copyWith(
                        fontWeight:
                            d == _today ? FontWeight.w800 : FontWeight.w500,
                        color: m == null &&
                                (d.weekday == DateTime.sunday ||
                                    d.isAfter(_today))
                            ? context.tpis.textSoft
                            : null)),
                // The icon repeats the colour's meaning for colour-blind users.
                Icon(m?.icon ?? Icons.remove_rounded,
                    size: 13, color: color ?? Colors.transparent),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
