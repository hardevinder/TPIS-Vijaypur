import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../resources/resource_api.dart';
import '../resources/resource_form.dart';
import '../resources/resource_spec.dart';

/// Rows of a GET, whatever envelope is used.
Future<List<Json>> fetchRows(String path,
        [Map<String, String> query = const {},
        List<String> keys = J.defaultKeys]) =>
    ResourceApi.list(path, query: query, keys: keys);

Future<Json> fetchMap(String path, [Map<String, dynamic>? query]) async =>
    J.map(await Api.get(path, query));

/// Choices from rows already loaded.
List<RChoice> choicesFrom(List<Json> rows, String label,
        [String value = 'id']) =>
    [
      for (final r in rows)
        if (J.str(r, value) case final String v)
          RChoice(v, J.str(r, label) ?? v)
    ];

/// Ids are sent as numbers when they are numeric, as the web portal does.
dynamic idOf(String? v) => v == null || v.isEmpty ? null : int.tryParse(v) ?? v;

String todayIso() => J.iso(DateTime.now());

/// The active session's id, or the first one.
String activeSession(List<Json> sessions) =>
    J.str(
        sessions.firstWhere((s) => J.truthy(s['is_active']),
            orElse: () => sessions.firstOrNull ?? {}),
        'id') ??
    '';

/// Shared behaviour of multi-step screens: one action at a time, errors shown
/// on the page, and a warning before unsaved entries are lost.
abstract class FlowState<W extends StatefulWidget> extends State<W> {
  bool busy = false;
  String? error;
  bool dirty = false;
  final store = ChoiceStore();

  /// Loads whatever the filters need. Called once.
  Future<void> init();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => run(init));
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Future<bool> run(Future<void> Function() f, {String? done}) async {
    if (busy || !mounted) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await f();
      if (done != null && mounted) {
        HapticFeedback.lightImpact();
        toast(context, done);
      }
      return true;
    } catch (e) {
      error = friendlyError(e);
      if (done != null && mounted) toast(context, error!, error: true);
      return false;
    } finally {
      busy = false;
      if (mounted) setState(() {});
    }
  }

  Widget pick(String label, String value, List<RChoice> options,
          ValueChanged<String> onChanged,
          {bool required = false, bool multi = false}) =>
      ResourceInput(
          label: label,
          kind: multi ? RKind.multiSelect(options) : RKind.select(options),
          value: value,
          required: required,
          choices: store,
          onChanged: (v) => setState(() => onChanged(v)));

  Widget dateField(
          String label, String value, ValueChanged<String> onChanged) =>
      ResourceInput(
          label: label,
          kind: RKind.date,
          value: value,
          required: true,
          choices: store,
          onChanged: (v) => setState(() => onChanged(v)));

  /// Text entry in long lists. [id] keeps the right text with the right row.
  Widget entry(
          String id, String label, String value, ValueChanged<String> onChanged,
          {bool number = false, bool enabled = true, int lines = 1}) =>
      TextFormField(
          key: ValueKey(id),
          initialValue: value,
          enabled: enabled,
          minLines: 1,
          maxLines: lines,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : lines > 1
                  ? TextInputType.multiline
                  : null,
          inputFormatters: number
              ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
              : null,
          decoration: InputDecoration(labelText: label, isDense: true),
          onChanged: (v) {
            dirty = true;
            onChanged(v);
          });

  Widget go(String label, VoidCallback? onPressed,
          {IconData icon = Icons.search_rounded}) =>
      FilledButton.icon(
          onPressed: busy ? null : onPressed,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(icon),
          label: Text(label));

  /// Page frame. Children are laid out lazily, so long class lists are fine.
  Widget flow(String title, List<Widget> children,
          {List<Widget>? actions,
          Widget? bottom,
          Future<void> Function()? onRefresh,
          Widget? floating}) =>
      PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (popped, _) async {
          if (popped) return;
          final nav = Navigator.of(context);
          if (await confirm(context,
              title: 'Leave without saving?',
              message: 'The changes on this page will be lost.',
              action: 'Leave',
              destructive: true)) {
            dirty = false;
            nav.pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(title), actions: actions),
          floatingActionButton: floating,
          bottomNavigationBar: bottom == null
              ? null
              : SafeArea(
                  child: Padding(
                      padding: const EdgeInsets.all(Space.m), child: bottom)),
          body: Column(children: [
            if (busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              // One action at a time: input made while loading would be lost.
              child: AbsorbPointer(
                absorbing: busy,
                child: _refreshable(
                    onRefresh,
                    ListView.builder(
                        padding: const EdgeInsets.all(Space.gutter)
                            .copyWith(bottom: floating == null ? 24 : 96),
                        itemCount: children.length + 1,
                        itemBuilder: (context, i) => Readable(
                            child: i < children.length
                                ? children[i]
                                : error == null
                                    ? const SizedBox.shrink()
                                    : Semantics(
                                        liveRegion: true,
                                        child: ErrorState(error!,
                                            onRetry: onRefresh == null
                                                ? null
                                                : () => run(onRefresh)))))),
              ),
            ),
          ]),
        ),
      );

  Widget _refreshable(Future<void> Function()? f, Widget child) => f == null
      ? child
      : RefreshIndicator(onRefresh: () => run(f), child: child);
}

/// Label on the left, value on the right; wraps on narrow screens.
class Line extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;
  const Line(this.label, this.value, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(label,
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.tpis.textSoft))),
          const SizedBox(width: Space.m),
          Flexible(
              child: trailing ??
                  Text(value.isEmpty ? '—' : value,
                      textAlign: TextAlign.end,
                      style: context.text.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600))),
        ]),
      );
}

/// A labelled horizontal bar; the figure is always written out.
class Bar extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final String text;
  final Color? color;
  const Bar(this.label, this.value,
      {super.key, this.max = 100, required this.text, this.color});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label, $text',
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(label)),
                Text(text, style: context.text.labelLarge),
              ]),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                  value: max <= 0 ? 0 : (value / max).clamp(0, 1),
                  minHeight: 8,
                  color: color,
                  borderRadius: BorderRadius.circular(4)),
            ]),
          ),
        ),
      );
}

String pct(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  return n == null ? '—' : '${n.toStringAsFixed(1)}%';
}

/// Opens a form page and returns true when it was saved.
Future<bool> openForm(BuildContext context,
    {required String title,
    required List<RField> fields,
    required FormSubmit onSubmit,
    Map<String, String> initial = const {},
    String submit = 'Save',
    String? message,
    bool destructive = false}) async {
  final choices = ChoiceStore();
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      settings: const RouteSettings(name: '/form'),
      builder: (_) => ResourceFormPage(
          title: title,
          fields: fields,
          choices: choices,
          initial: initial,
          submitLabel: submit,
          message: message,
          destructive: destructive,
          onSubmit: onSubmit)));
  return ok ?? false;
}

RField textField(String key, String label,
        {bool required = false, bool long = false, RKind? kind}) =>
    RField(
        key: key,
        label: label,
        required: required,
        kind: kind ?? (long ? RKind.multiline : RKind.text));

/// Two columns of label and value used on record cards.
Widget cardTitle(BuildContext context, String title, String? subtitle,
        {String? status, Tone? tone}) =>
    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: context.text.titleMedium),
        if (subtitle != null && subtitle.isNotEmpty)
          Text(subtitle,
              style: context.text.bodySmall
                  ?.copyWith(color: context.tpis.textSoft)),
      ])),
      if (status != null && status.isNotEmpty)
        StatusPill(J.humanize(status.toLowerCase()), tone: tone),
    ]);

String joinText(Iterable<String?> parts, [String by = ' · ']) =>
    parts.whereType<String>().where((e) => e.isNotEmpty).join(by);

const studentSource = RSource(
    path: '/students/search',
    query: {'limit': '20'},
    label: 'name',
    detail: 'admission_number');
