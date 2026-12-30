import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth/role_manager.dart';
import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/util/json.dart';
import '../models/online_class_models.dart';
import '../services/online_class_api.dart';
import 'online_class_attendance_screen.dart';
import 'assessments_screen.dart';
import 'teacher_assessment_builder_screen.dart';

class OnlineClassesScreen extends StatefulWidget {
  const OnlineClassesScreen({super.key});

  @override
  State<OnlineClassesScreen> createState() => _OnlineClassesScreenState();
}

class _OnlineClassesScreenState extends State<OnlineClassesScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _teacherView = false;
  ZoomConnection _zoom = const ZoomConnection(connected: false);
  List<OnlineClass> _classes = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(showLoader: false);
  }

  Future<void> _load({bool showLoader = true}) async {
    if (showLoader && mounted) setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final role = AppRoles.normalize(prefs.getString('activeRole'));
      final teacher = role == AppRoles.teacher ||
          role == AppRoles.coordinator ||
          role == AppRoles.superadmin;
      final results = await Future.wait<dynamic>([
        OnlineClassApi.classes(),
        if (teacher) OnlineClassApi.zoomStatus(),
      ]);
      if (!mounted) return;
      setState(() {
        _teacherView = teacher;
        _classes = results[0] as List<OnlineClass>;
        _zoom = teacher
            ? results[1] as ZoomConnection
            : const ZoomConnection(connected: false);
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text, {bool error = false}) {
    if (mounted) toast(context, text, error: error);
  }

  Future<void> _connect() async {
    try {
      final url = await OnlineClassApi.zoomAuthorizationUrl();
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw const OnlineClassApiException(
            'Could not open Zoom authorization.');
      }
    } catch (error) {
      _message(error.toString(), error: true);
    }
  }

  Future<void> _disconnect() async {
    final confirmed = await confirm(context,
        title: 'Disconnect Zoom?',
        message:
            'Scheduled classes stay, but you cannot create or change meetings until Zoom is connected again.',
        action: 'Disconnect');
    if (!confirmed) return;
    try {
      await OnlineClassApi.disconnectZoom();
      _message('Zoom account disconnected.');
      await _load(showLoader: false);
    } catch (error) {
      _message(error.toString(), error: true);
    }
  }

  Future<void> _openZoom(OnlineClass item, {required bool start}) async {
    try {
      final url = await OnlineClassApi.actionUrl(item.id, start: start);
      if (!start && !_teacherView) {
        _message('Attendance check-in recorded. Opening Zoom…');
      }
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw const OnlineClassApiException('Could not open Zoom.');
      }
    } catch (error) {
      _message(error.toString(), error: true);
    }
  }

  Future<void> _openAttendance(OnlineClass item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnlineClassAttendanceScreen(
          onlineClass: item,
          canManage: item.canManage,
        ),
      ),
    );
  }

  Future<void> _cancel(OnlineClass item) async {
    final confirmed = await confirm(context,
        title: 'Cancel this online class?',
        message: '“${item.title}” will also be deleted from Zoom.',
        action: 'Cancel class',
        destructive: true);
    if (!confirmed) return;
    try {
      await OnlineClassApi.cancel(item.id);
      _message('Online class cancelled.');
      await _load(showLoader: false);
    } catch (error) {
      _message(error.toString(), error: true);
    }
  }

  Future<void> _showForm([OnlineClass? item]) async {
    if (!_zoom.connected) {
      _message('Connect your Zoom account before scheduling a class.',
          error: true);
      return;
    }
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OnlineClassForm(item: item),
    );
    if (result?['saved'] == true) {
      _message(item == null ? 'Online class scheduled.' : 'Class updated.');
      await _load(showLoader: false);
      final id = int.tryParse(result?['id']?.toString() ?? '');
      if (item == null &&
          result?['createAssessment'] == true &&
          id != null &&
          mounted) {
        final changed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => TeacherAssessmentBuilderScreen(onlineClassId: id),
          ),
        );
        if (changed == true) _message('Linked assessment created.');
      }
    }
  }

  static bool _over(OnlineClass c) =>
      c.status == 'cancelled' ||
      c.status == 'completed' ||
      DateTime.now()
          .isAfter(c.startTime.add(Duration(minutes: c.durationMinutes)));

  @override
  Widget build(BuildContext context) {
    final next = _classes.where((c) => !_over(c)).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final past = _classes.where(_over).toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    final failed = _error != null && _classes.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Online classes')),
      floatingActionButton: _teacherView && _zoom.connected
          ? FloatingActionButton.extended(
              onPressed: () => _showForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Schedule'))
          : null,
      body: FamilyPage(onRefresh: () => _load(showLoader: false), children: [
        if (_loading)
          const Skeleton(count: 4, height: 140)
        else ...[
          if (failed)
            ErrorState(_error!, onRetry: _load)
          else if (_error != null)
            ToneNote(Icons.error_outline_rounded, _error!, tone: Tone.danger),
          if (_teacherView && !failed) _zoomCard(),
          if (_classes.isEmpty && !failed)
            EmptyState(
                icon: Icons.videocam_rounded,
                title: 'No online classes yet',
                message: _teacherView
                    ? 'Classes you schedule appear here.'
                    : 'Classes your teachers schedule appear here.'),
          if (next.isNotEmpty) const SectionTitle('Coming up'),
          for (final c in next) _classCard(c),
          if (past.isNotEmpty) const SectionTitle('Earlier'),
          for (final c in past) _classCard(c),
          if (_teacherView) const SizedBox(height: 72), // clear of the button
        ],
      ]),
    );
  }

  Widget _zoomCard() => TCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBadge(Icons.videocam_rounded,
                color: _zoom.connected
                    ? context.tpis.success
                    : context.tpis.warning),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        _zoom.connected
                            ? 'Zoom is connected'
                            : 'Zoom is not connected',
                        style: context.text.titleSmall),
                    Text(
                        _zoom.connected
                            ? (_zoom.email ?? 'Connected account')
                            : 'Connect your account to schedule classes.',
                        style: TextStyle(color: context.tpis.textSoft)),
                  ]),
            ),
          ]),
          Align(
            alignment: Alignment.centerRight,
            child: _zoom.connected
                ? TextButton(
                    onPressed: _disconnect, child: const Text('Disconnect'))
                : FilledButton(
                    onPressed: _connect, child: const Text('Connect Zoom')),
          ),
        ]),
      );

  Widget _classCard(OnlineClass item) {
    final soft = TextStyle(color: context.tpis.textSoft);
    final group = [item.className, item.sectionName]
        .where((e) => e.isNotEmpty)
        .join(' - ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(item.title, style: context.text.titleSmall)),
            const SizedBox(width: Space.s),
            StatusPill(J.humanize(item.status),
                tone: switch (item.status) {
                  'started' => Tone.success,
                  'cancelled' => Tone.danger,
                  'completed' => Tone.neutral,
                  _ => Tone.info,
                }),
          ]),
          Text('${item.subjectName} · $group', style: soft),
          const SizedBox(height: Space.s),
          Text('${DateFormat('EEE, d MMM, h:mm a').format(item.startTime)}'
              ' · ${item.durationMinutes} minutes'),
          Text(item.teacherName, style: soft),
          if (item.agenda case final String a when a.trim().isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            Text(a.trim(), maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
          if (item.status != 'cancelled') ...[
            const SizedBox(height: Space.m),
            Wrap(spacing: Space.s, runSpacing: Space.xs, children: [
              if (item.canStart && item.status != 'completed')
                FilledButton.icon(
                    onPressed: () => _openZoom(item, start: true),
                    icon: const Icon(Icons.videocam_rounded),
                    label: const Text('Start')),
              if (item.status == 'completed')
                ...const <Widget>[]
              else if (item.canStart)
                OutlinedButton(
                    onPressed: () => _openZoom(item, start: false),
                    child: const Text('Join'))
              else
                FilledButton.icon(
                    onPressed: () => _openZoom(item, start: false),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Join')),
              OutlinedButton(
                  onPressed: () => _openAttendance(item),
                  child: Text(_teacherView ? 'Attendance' : 'My attendance')),
              OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              AssessmentsScreen(onlineClassId: item.id))),
                  child: const Text('Tests')),
              if (item.canManage) ...[
                TextButton(
                    onPressed: () => _showForm(item),
                    child: const Text('Edit')),
                TextButton(
                    onPressed: () => _cancel(item),
                    style: TextButton.styleFrom(
                        foregroundColor: context.tpis.danger),
                    child: const Text('Cancel class')),
              ],
            ]),
          ],
        ]),
      ),
    );
  }
}

class _OnlineClassForm extends StatefulWidget {
  final OnlineClass? item;
  const _OnlineClassForm({this.item});
  @override
  State<_OnlineClassForm> createState() => _OnlineClassFormState();
}

class _OnlineClassFormState extends State<_OnlineClassForm> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _agenda;
  late final TextEditingController _duration;
  List<OnlineClassAssignment> _assignments = const [];
  int? _classId;
  int? _sectionId;
  int? _subjectId;
  late DateTime _dateTime;
  bool _waitingRoom = true;
  bool _muteUponEntry = true;
  String _recording = 'none';
  bool _loading = true;
  bool _saving = false;
  bool _createAssessment = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(text: item?.title ?? '');
    _agenda = TextEditingController(text: item?.agenda ?? '');
    _duration =
        TextEditingController(text: (item?.durationMinutes ?? 40).toString());
    _classId = item?.classId;
    _sectionId = item?.sectionId;
    _subjectId = item?.subjectId;
    _dateTime = item?.startTime ?? DateTime.now().add(const Duration(hours: 1));
    _waitingRoom = item?.settings['waiting_room'] != false;
    _muteUponEntry = item?.settings['mute_upon_entry'] != false;
    _recording = item?.settings['auto_recording']?.toString() ?? 'none';
    _loadOptions();
  }

  @override
  void dispose() {
    _title.dispose();
    _agenda.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final assignments = await OnlineClassApi.assignments();
      if (mounted) {
        setState(() {
          _assignments = assignments;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted)
        setState(() {
          _error = error.toString();
          _loading = false;
        });
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate:
          _dateTime.isBefore(DateTime.now()) ? DateTime.now() : _dateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_dateTime));
    if (time == null) return;
    setState(() => _dateTime =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    if (_classId == null || _subjectId == null) {
      setState(() => _error = 'Select a class and subject.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final savedId = await OnlineClassApi.save({
        'class_id': _classId,
        'section_id': _sectionId,
        'subject_id': _subjectId,
        'title': _title.text.trim(),
        'agenda': _agenda.text.trim(),
        'start_time': _dateTime.toUtc().toIso8601String(),
        'timezone': 'Asia/Kolkata',
        'duration_minutes': int.parse(_duration.text),
        'waiting_room': _waitingRoom,
        'mute_upon_entry': _muteUponEntry,
        'join_before_host': false,
        'recording_setting': _recording,
      }, id: widget.item?.id);
      if (mounted)
        Navigator.pop(context, {
          'saved': true,
          'id': savedId ?? widget.item?.id,
          'createAssessment': _createAssessment,
        });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final classes = <int, String>{
      for (final row in _assignments) row.classId: row.className
    };
    final classRows =
        _assignments.where((row) => row.classId == _classId).toList();
    final sections = <int, String>{
      for (final row in classRows) row.sectionId: row.sectionName
    };
    final sectionRows =
        classRows.where((row) => row.sectionId == _sectionId).toList();
    final subjects = <int, String>{
      for (final row in sectionRows) row.subjectId: row.subjectName
    };
    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: _loading
          ? const SizedBox(
              height: 240, child: Center(child: CircularProgressIndicator()))
          : Form(
              key: _key,
              child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(
                                widget.item == null
                                    ? 'Schedule class'
                                    : 'Edit class',
                                style: Theme.of(context).textTheme.titleLarge)),
                        IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close)),
                      ]),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(_error!,
                              style: TextStyle(color: context.tpis.danger)),
                        ),
                      const SizedBox(height: Space.m),
                      DropdownButtonFormField<int>(
                        value: classes.containsKey(_classId) ? _classId : null,
                        decoration: const InputDecoration(labelText: 'Class'),
                        items: classes.entries
                            .map((o) => DropdownMenuItem(
                                value: o.key, child: Text(o.value)))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _classId = v;
                          _sectionId = null;
                          _subjectId = null;
                        }),
                        validator: (v) =>
                            v == null ? 'Class is required' : null,
                      ),
                      const SizedBox(height: Space.m),
                      DropdownButtonFormField<int>(
                        value: sections.containsKey(_sectionId)
                            ? _sectionId
                            : null,
                        decoration: const InputDecoration(labelText: 'Section'),
                        items: sections.entries
                            .map((o) => DropdownMenuItem(
                                value: o.key, child: Text(o.value)))
                            .toList(),
                        onChanged: (v) => setState(() {
                          _sectionId = v;
                          _subjectId = null;
                        }),
                        validator: (v) =>
                            v == null ? 'Section is required' : null,
                      ),
                      const SizedBox(height: Space.m),
                      DropdownButtonFormField<int>(
                        value: subjects.containsKey(_subjectId)
                            ? _subjectId
                            : null,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        items: subjects.entries
                            .map((o) => DropdownMenuItem(
                                value: o.key, child: Text(o.value)))
                            .toList(),
                        onChanged: (v) => setState(() => _subjectId = v),
                        validator: (v) =>
                            v == null ? 'Subject is required' : null,
                      ),
                      const SizedBox(height: Space.m),
                      TextFormField(
                          controller: _title,
                          decoration: const InputDecoration(labelText: 'Title'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Title is required'
                              : null),
                      const SizedBox(height: Space.m),
                      TextFormField(
                          controller: _agenda,
                          maxLines: 2,
                          decoration: const InputDecoration(
                              labelText: 'Agenda (optional)')),
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Date and time'),
                          subtitle: Text(DateFormat('EEE, d MMM yyyy · h:mm a')
                              .format(_dateTime)),
                          trailing: const Icon(Icons.edit_calendar_rounded),
                          onTap: _pickDate),
                      const SizedBox(height: Space.m),
                      TextFormField(
                          controller: _duration,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Duration (minutes)'),
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            return n == null || n < 10 || n > 1440
                                ? 'Enter 10–1440 minutes'
                                : null;
                          }),
                      const SizedBox(height: Space.m),
                      DropdownButtonFormField<String>(
                          value: _recording,
                          decoration:
                              const InputDecoration(labelText: 'Recording'),
                          items: const [
                            DropdownMenuItem(
                                value: 'none', child: Text('Disabled')),
                            DropdownMenuItem(
                                value: 'local', child: Text('Local')),
                            DropdownMenuItem(
                                value: 'cloud', child: Text('Cloud'))
                          ],
                          onChanged: (v) =>
                              setState(() => _recording = v ?? 'none')),
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Waiting room'),
                          value: _waitingRoom,
                          onChanged: (v) => setState(() => _waitingRoom = v)),
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Mute participants on entry'),
                          value: _muteUponEntry,
                          onChanged: (v) => setState(() => _muteUponEntry = v)),
                      if (widget.item == null)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Create a test for this class'),
                          subtitle: const Text(
                              'Open AI/online/offline test builder after scheduling.'),
                          value: _createAssessment,
                          onChanged: (v) =>
                              setState(() => _createAssessment = v ?? false),
                        ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save_rounded),
                          label: Text(_saving ? 'Saving…' : 'Save class')),
                    ]),
              ),
            ),
    );
  }
}
