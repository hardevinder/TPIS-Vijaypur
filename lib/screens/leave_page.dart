import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';

class LeavePage extends StatefulWidget {
  const LeavePage({super.key});
  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  final _reason = TextEditingController();
  final _form = GlobalKey<FormState>();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  bool _busy = false;
  int _version = 0;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static Future<List<Json>> _load() async {
    final rows = J.rows(await Api.get('/leave/student/me'),
        const ['data', 'leaves', 'leaveRequests']);
    return rows
      ..sort(
          (a, b) => (J.str(b, 'date') ?? '').compareTo(J.str(a, 'date') ?? ''));
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(now.year - 1),
        lastDate: DateTime(now.year + 1, 12, 31));
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await Api.post(
          '/leave', {'date': J.iso(_date), 'reason': _reason.text.trim()});
      if (!mounted) return;
      _reason.clear();
      _form.currentState!.reset();
      toast(context, 'Leave request sent to the school.');
      setState(() => _version++);
    } catch (e) {
      if (!mounted) return;
      toast(context, friendlyError(e), error: true);
      // It may have been saved although no answer arrived; show the list.
      if (e is ApiException && e.uncertain) setState(() => _version++);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Leave')),
        body: FamilyPage(
          onRefresh: () async => setState(() => _version++),
          children: [
            TCard(
              child: Form(
                key: _form,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Apply for leave', style: context.text.titleMedium),
                      const SizedBox(height: Space.m),
                      InkWell(
                        onTap: _busy ? null : _pick,
                        borderRadius: BorderRadius.circular(Corner.s),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: 'Date of leave',
                              prefixIcon: Icon(Icons.event_rounded),
                              suffixIcon: Icon(Icons.expand_more_rounded)),
                          child:
                              Text(DateFormat('EEE, d MMM yyyy').format(_date)),
                        ),
                      ),
                      const SizedBox(height: Space.m),
                      TextFormField(
                        controller: _reason,
                        enabled: !_busy,
                        minLines: 2,
                        maxLines: 5,
                        maxLength: 500,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                            labelText: 'Reason',
                            hintText: 'For example: fever, advised rest'),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Please write the reason.'
                            : null,
                      ),
                      const SizedBox(height: Space.s),
                      FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.send_rounded),
                          label: Text(_busy ? 'Sending…' : 'Send request')),
                    ]),
              ),
            ),
            const SectionTitle('My requests'),
            _Requests(version: _version, load: _load),
          ],
        ),
      );
}

class _Requests extends StatefulWidget {
  final int version;
  final Future<List<Json>> Function() load;
  const _Requests({required this.version, required this.load});
  @override
  State<_Requests> createState() => _RequestsState();
}

class _RequestsState extends State<_Requests> {
  late Future<List<Json>> _rows = widget.load();

  @override
  void didUpdateWidget(_Requests old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _rows = widget.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _rows,
        builder: (context, s) {
          if (s.hasError) {
            return ErrorState(friendlyError(s.error!),
                onRetry: () => setState(() => _rows = widget.load()));
          }
          final rows = s.data;
          if (rows == null) return const Skeleton(count: 3, height: 72);
          if (rows.isEmpty) {
            return const EmptyState(
                icon: Icons.event_busy_rounded,
                title: 'No leave requests yet',
                message: 'Requests you send appear here with their status.');
          }
          return Column(children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.m),
                child: TCard(
                  child: Row(children: [
                    IconBadge(Icons.event_rounded,
                        color: toneFor(J.str(r, 'status') ?? 'pending')
                            .of(context)),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(J.day(r['date']),
                                style: context.text.titleSmall),
                            Text(J.str(r, 'reason') ?? 'No reason given',
                                style: context.text.bodyMedium
                                    ?.copyWith(color: context.tpis.textSoft)),
                          ]),
                    ),
                    const SizedBox(width: Space.s),
                    StatusPill(J.humanize(J.str(r, 'status') ?? 'Pending')),
                  ]),
                ),
              ),
          ]);
        },
      );
}
