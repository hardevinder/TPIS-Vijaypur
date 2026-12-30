import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/family_kit.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';

class _Year {
  final List<Json> calendars;
  final Json? shown;
  final List<Json> events, notes;
  const _Year(this.calendars, this.shown, this.events, this.notes);
}

class StudentTeacherAcademicCalendarScreen extends StatefulWidget {
  const StudentTeacherAcademicCalendarScreen({super.key});

  @override
  State<StudentTeacherAcademicCalendarScreen> createState() =>
      _StudentTeacherAcademicCalendarScreenState();
}

class _StudentTeacherAcademicCalendarScreenState
    extends State<StudentTeacherAcademicCalendarScreen> {
  static const _base = '/academic-calendars';
  static const _keys = [
    'data', 'rows', 'records', 'items', 'calendars', //
    'academicCalendars', 'events', 'notes'
  ];

  String? _chosen;
  String? _type;
  bool _past = false;

  Future<_Year> _load() async {
    final all = J.rows(await Api.get(_base, {'status': 'PUBLISHED'}), _keys);
    final published = [
      for (final c in all)
        if (const {'published', 'publish', 'active'}
            .contains(J.token(c, 'status')))
          c
    ];
    final calendars = published.isEmpty ? all : published;
    final shown =
        calendars.where((c) => J.str(c, 'id') == _chosen).firstOrNull ??
            calendars.where(_isCurrent).firstOrNull ??
            calendars.firstOrNull;
    final id = J.str(shown ?? const {}, 'id|calendar_id');
    if (id == null) return _Year(calendars, null, const [], const []);
    // Older servers have no notes; the events are enough.
    final notes = Api.get('$_base/$id/notes')
        .then((v) => J.rows(v, _keys))
        .catchError((_) => <Json>[]);
    final events = J.rows(await Api.get('$_base/$id/events'), _keys)
      ..sort((a, b) =>
          (_from(a) ?? DateTime(9999)).compareTo(_from(b) ?? DateTime(9999)));
    return _Year(calendars, shown, events, await notes);
  }

  static bool _isCurrent(Json c) {
    final now = DateTime.now();
    final a = J.date(J.raw(c, 'start_date|startDate'));
    final b = J.date(J.raw(c, 'end_date|endDate'));
    return a != null &&
        b != null &&
        !now.isBefore(a) &&
        now.isBefore(b.add(const Duration(days: 1)));
  }

  static DateTime? _from(Json e) => J.date(J.raw(
      e, 'date|event_date|eventDate|start_date|startDate|end_date|endDate'));
  static DateTime? _to(Json e) =>
      J.date(J.raw(e, 'end_date|endDate')) ?? _from(e);

  static String _title(Json e) =>
      J.str(e, 'title|name|event_title|eventTitle') ?? 'School event';
  static String _typeOf(Json e) =>
      J.token(e, 'type|event_type|eventType').toUpperCase();

  static String _range(Json e) {
    final a = _from(e), b = _to(e);
    if (a == null) return 'Date to be announced';
    final f = DateFormat('EEE, d MMM');
    return b == null || !b.isAfter(a)
        ? f.format(a)
        : '${f.format(a)} – ${f.format(b)}';
  }

  static ({IconData icon, Tone tone}) _look(String type) => switch (type) {
        'HOLIDAY' || 'VACATION' => (
            icon: Icons.celebration_rounded,
            tone: Tone.success
          ),
        'EXAM' || 'RESULT' => (
            icon: Icons.fact_check_rounded,
            tone: Tone.danger
          ),
        'PTM' || 'TRAINING' => (icon: Icons.groups_rounded, tone: Tone.warning),
        _ => (icon: Icons.event_rounded, tone: Tone.info),
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('School calendar')),
        body: AsyncView<_Year>(
          reloadKey: _chosen,
          load: _load,
          errorText: friendlyError,
          builder: (context, d, reload) =>
              FamilyPage(onRefresh: reload, children: _content(context, d)),
        ),
      );

  List<Widget> _content(BuildContext context, _Year d) {
    final cal = d.shown;
    if (cal == null) {
      return const [
        EmptyState(
            icon: Icons.calendar_month_rounded,
            title: 'No calendar yet',
            message: 'The school calendar appears here once it is published.')
      ];
    }
    final today = DateUtils.dateOnly(DateTime.now());
    bool over(Json e) => _to(e)?.isBefore(today) ?? false;
    final next =
        d.events.where((e) => _from(e) != null && !over(e)).firstOrNull;
    final types = {
      for (final e in d.events)
        if (_typeOf(e).isNotEmpty) _typeOf(e)
    };
    final hasPast = d.events.any(over);
    final rows = [
      for (final e in d.events)
        if ((_type == null || _typeOf(e) == _type) && (_past || !over(e))) e
    ];
    final session = J.str(cal, 'academic_session|academicSession|session_name');
    final days = J.str(cal, 'total_working_days|working_days|workingDays');
    String month(Json e) {
      final at = _from(e);
      return at == null
          ? 'Date to be announced'
          : DateFormat('MMMM yyyy').format(at);
    }

    return [
      PageHero(
          title: next == null ? 'School calendar' : _title(next),
          subtitle: next == null ? session : 'Next: ${_range(next)}',
          icon: next == null
              ? Icons.calendar_month_rounded
              : _look(_typeOf(next)).icon),
      const SizedBox(height: Space.m),
      TCard(
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(J.str(cal, 'title|name') ?? 'Academic calendar',
                  style: context.text.titleSmall),
              Text(
                  [
                    if (session != null) session,
                    if (days != null) '$days working days',
                  ].join(' · '),
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
            ]),
          ),
          TextButton.icon(
              onPressed: () => openRemoteDocument(
                  context, '$_base/${J.str(cal, 'id|calendar_id')}/pdf',
                  title: 'School calendar ${session ?? ''}'.trim()),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('PDF')),
        ]),
      ),
      if (d.calendars.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: Space.m),
          child: DropdownButtonFormField<String>(
              initialValue: J.str(cal, 'id'),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Year'),
              items: [
                for (final c in d.calendars)
                  DropdownMenuItem(
                      value: J.str(c, 'id'),
                      child: Text(
                          J.str(c, 'academic_session|academicSession|title') ??
                              'Calendar',
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _chosen = v)),
        ),
      if (types.length > 1 || hasPast)
        Padding(
          padding: const EdgeInsets.only(top: Space.s),
          child: Wrap(spacing: Space.s, children: [
            ChoiceChip(
                label: const Text('All'),
                showCheckmark: false,
                selected: _type == null,
                onSelected: (_) => setState(() => _type = null)),
            for (final t in types)
              ChoiceChip(
                  label: Text(t == 'PTM' ? t : J.humanize(t)),
                  showCheckmark: false,
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t)),
            if (hasPast)
              FilterChip(
                  label: const Text('Show past'),
                  selected: _past,
                  onSelected: (v) => setState(() => _past = v)),
          ]),
        ),
      if (rows.isEmpty)
        EmptyState(
            icon: Icons.event_available_rounded,
            title: hasPast && !_past ? 'Nothing coming up' : 'No events'),
      for (var i = 0; i < rows.length; i++) ...[
        if (i == 0 || month(rows[i]) != month(rows[i - 1]))
          SectionTitle(month(rows[i])),
        _event(context, rows[i]),
      ],
      if (d.notes.isNotEmpty) ...[
        const SectionTitle('Notes'),
        for (final n in d.notes) _note(context, n),
      ],
    ];
  }

  Widget _event(BuildContext context, Json e) {
    final look = _look(_typeOf(e));
    final soft = context.text.bodySmall?.copyWith(color: context.tpis.textSoft);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: TCard(
        padding: const EdgeInsets.all(Space.m),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(look.icon, color: look.tone.of(context), size: 40),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_title(e), style: context.text.titleSmall),
              Text(
                  [
                    _range(e),
                    if (J.str(e, 'venue|location') case final String v) v
                  ].join(' · '),
                  style: soft),
              if (J.str(e, 'description|remarks|note') case final String t)
                Padding(
                    padding: const EdgeInsets.only(top: Space.xs),
                    child: Text(t)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _note(BuildContext context, Json n) {
    final month = J.date(J.raw(n, 'note_month|month|month_date|start_date'));
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: TCard(
        padding: const EdgeInsets.all(Space.m),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(J.str(n, 'title|heading') ?? 'Note',
              style: context.text.titleSmall),
          if (month != null)
            Text(DateFormat('MMMM yyyy').format(month),
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft)),
          if (J.str(n, 'note_text|text|description') case final String t)
            Text(t),
        ]),
      ),
    );
  }
}
