import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../core/widgets/scan_page.dart';
import 'resource_api.dart';
import 'resource_spec.dart';

/// Lookup options shared by one page's filters and forms.
class ChoiceStore extends ChangeNotifier {
  final Map<RSource, List<RChoice>> _data = {};
  final Map<RSource, String> errors = {};
  final Set<RSource> _pending = {};

  List<RChoice>? of(RSource s) => _data[s];

  Future<void> loadFor(Iterable<RKind> kinds) => Future.wait([
        for (final k in kinds)
          if (k.source != null && k.name != 'search') load(k.source!)
      ]);

  Future<void> load(RSource s) async {
    if (_data.containsKey(s) || !_pending.add(s)) return;
    errors.remove(s);
    try {
      _data[s] = await ResourceApi.options(s);
    } catch (e) {
      errors[s] = friendlyError(e);
    } finally {
      _pending.remove(s);
      if (hasListeners) notifyListeners();
    }
  }
}

/// One input for a field or filter. Values are kept as text and converted by
/// [encodeValue] when sent.
class ResourceInput extends StatelessWidget {
  final String label;
  final RKind kind;
  final bool required;
  final String? hint;
  final String value;
  final ChoiceStore choices;
  final PickedFile? file;
  final ValueChanged<String> onChanged;
  final ValueChanged<PickedFile?>? onFile;

  const ResourceInput(
      {super.key,
      required this.label,
      required this.kind,
      required this.value,
      required this.choices,
      required this.onChanged,
      this.required = false,
      this.hint,
      this.file,
      this.onFile});

  String get _label => required ? '$label *' : label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Space.l),
        child: switch (kind.name) {
          'bool' => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_label),
              value: value == 'true' || value == '1',
              onChanged: (v) => onChanged('$v')),
          'date' || 'dateTime' => _DateInput(
              label: _label,
              value: value,
              required: required,
              onChanged: onChanged),
          'select' => _picker(context, kind.choices),
          'multiSelect' => _picker(context, kind.choices, multi: true),
          'lookup' || 'multiLookup' => ListenableBuilder(
              listenable: choices,
              builder: (context, _) {
                final s = kind.source!;
                final options = choices.of(s);
                if (options != null) {
                  return _picker(context, options, multi: kind.isMulti);
                }
                final error = choices.errors[s];
                return InputDecorator(
                  decoration: InputDecoration(
                      labelText: _label,
                      errorText: error,
                      suffixIcon: error == null
                          ? null
                          : IconButton(
                              tooltip: 'Try again',
                              icon: const Icon(Icons.refresh_rounded),
                              onPressed: () => choices.load(s))),
                  child: Text(error == null ? 'Loading…' : 'Not available'),
                );
              }),
          'search' => _SearchInput(
              label: _label, kind: kind, value: value, onChanged: onChanged),
          'file' || 'uploadedURL' => _FileInput(
              label: _label,
              kind: kind,
              value: value,
              file: file,
              onChanged: onChanged,
              onFile: onFile),
          _ => _TextInput(
              key: ValueKey('$label:${kind.name}'),
              label: _label,
              kind: kind,
              hint: hint,
              value: value,
              onChanged: onChanged),
        },
      );

  Widget _picker(BuildContext context, List<RChoice> options,
      {bool multi = false}) {
    final selected = value.split(',').where((e) => e.isNotEmpty).toSet();
    final text = [
      for (final o in options)
        if (selected.contains(o.value)) o.label
    ].join(', ');
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.s),
        onTap: () async {
          final r = await pickChoices(context,
              title: label,
              options: options,
              selected: selected,
              multi: multi,
              allowEmpty: !required);
          if (r != null) onChanged(r.join(','));
        },
        child: InputDecorator(
          isEmpty: text.isEmpty && value.isEmpty,
          decoration: InputDecoration(
              labelText: _label,
              suffixIcon: const Icon(Icons.expand_more_rounded)),
          child: Text(text.isEmpty ? value : text,
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// Searchable choice sheet, for single or several values.
Future<Set<String>?> pickChoices(BuildContext context,
        {required String title,
        required List<RChoice> options,
        Set<String> selected = const {},
        bool multi = false,
        bool allowEmpty = true}) =>
    showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ChoiceSheet(title, options, selected, multi, allowEmpty),
    );

class _ChoiceSheet extends StatefulWidget {
  final String title;
  final List<RChoice> options;
  final Set<String> selected;
  final bool multi, allowEmpty;
  const _ChoiceSheet(
      this.title, this.options, this.selected, this.multi, this.allowEmpty);
  @override
  State<_ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<_ChoiceSheet> {
  late final _selected = {...widget.selected};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final o in widget.options)
        if (o.label.toLowerCase().contains(_q.toLowerCase())) o
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            child: Row(children: [
              Expanded(
                  child: Text(widget.title, style: context.text.titleLarge)),
              if (widget.allowEmpty && widget.selected.isNotEmpty)
                TextButton(
                    onPressed: () => Navigator.pop(context, <String>{}),
                    child: const Text('Clear')),
              if (widget.multi)
                FilledButton(
                    onPressed: () => Navigator.pop(context, _selected),
                    child: const Text('Done')),
            ]),
          ),
          if (widget.options.length > 8)
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
              child: TextField(
                  decoration: const InputDecoration(
                      hintText: 'Search',
                      prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _q = v)),
            ),
          Flexible(
            child: shown.isEmpty
                ? const EmptyState(title: 'Nothing to choose from')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final o = shown[i];
                      final on = _selected.contains(o.value);
                      return ListTile(
                        selected: on,
                        title: Text(o.label),
                        trailing: widget.multi
                            ? Checkbox(
                                value: on, onChanged: (_) => _toggle(o.value))
                            : on
                                ? const Icon(Icons.check_rounded)
                                : null,
                        onTap: () => widget.multi
                            ? _toggle(o.value)
                            : Navigator.pop(context, {o.value}),
                      );
                    }),
          ),
        ]),
      ),
    );
  }

  void _toggle(String v) => setState(
      () => _selected.contains(v) ? _selected.remove(v) : _selected.add(v));
}

class _TextInput extends StatefulWidget {
  final String label, value;
  final String? hint;
  final RKind kind;
  final ValueChanged<String> onChanged;
  const _TextInput(
      {super.key,
      required this.label,
      required this.kind,
      required this.value,
      required this.onChanged,
      this.hint});
  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final _c = TextEditingController(text: widget.value);
  bool _hidden = true;
  static final _scannable =
      RegExp('barcode|isbn|accession', caseSensitive: false);

  @override
  void didUpdateWidget(_TextInput old) {
    super.didUpdateWidget(old);
    if (widget.value != _c.text) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final password = k.name == 'password';
    return TextField(
      controller: _c,
      obscureText: password && _hidden,
      autocorrect: !password && k.name != 'email',
      enableSuggestions: !password,
      minLines: k.name == 'multiline' ? 3 : 1,
      maxLines: k.name == 'multiline' ? 8 : 1,
      keyboardType: k.isNumeric
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : switch (k.name) {
              'phone' => TextInputType.phone,
              'email' => TextInputType.emailAddress,
              'multiline' => TextInputType.multiline,
              _ => TextInputType.text,
            },
      inputFormatters: k.isNumeric
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))]
          : null,
      decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          helperText: k.name == 'list' ? 'Separate items with commas' : null,
          prefixText: k.name == 'money' ? '₹ ' : null,
          suffixText: k.name == 'percent' ? '%' : null,
          suffixIcon: password
              ? IconButton(
                  tooltip: _hidden ? 'Show password' : 'Hide password',
                  icon: Icon(_hidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded),
                  onPressed: () => setState(() => _hidden = !_hidden))
              : _scannable.hasMatch(widget.label)
                  ? IconButton(
                      tooltip: 'Scan code',
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () async {
                        final code = await scanCode(context);
                        if (code == null || !mounted) return;
                        _c.text = code;
                        widget.onChanged(code);
                      })
                  : null),
      onChanged: widget.onChanged,
    );
  }
}

class _DateInput extends StatelessWidget {
  final String label, value;
  final bool required;
  final ValueChanged<String> onChanged;
  const _DateInput(
      {required this.label,
      required this.value,
      required this.required,
      required this.onChanged});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(Corner.s),
        onTap: () async {
          final d = await showDatePicker(
              context: context,
              initialDate: J.date(value) ?? DateTime.now(),
              firstDate: DateTime(1940),
              lastDate: DateTime(DateTime.now().year + 10));
          if (d != null) onChanged(J.iso(d));
        },
        child: InputDecorator(
          isEmpty: value.isEmpty,
          decoration: InputDecoration(
              labelText: label,
              suffixIcon: value.isNotEmpty && !required
                  ? IconButton(
                      tooltip: 'Clear date',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => onChanged(''))
                  : const Icon(Icons.calendar_today_rounded)),
          child: Text(value.isEmpty ? '' : J.day(value, fallback: value)),
        ),
      );
}

class _SearchInput extends StatefulWidget {
  final String label, value;
  final RKind kind;
  final ValueChanged<String> onChanged;
  const _SearchInput(
      {required this.label,
      required this.kind,
      required this.value,
      required this.onChanged});
  @override
  State<_SearchInput> createState() => _SearchInputState();
}

class _SearchInputState extends State<_SearchInput> {
  String _chosen = '';

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(Corner.s),
        onTap: () async {
          final r = await searchChoice(context,
              title: widget.label,
              source: widget.kind.source!,
              param: widget.kind.param!);
          if (r == null) return;
          setState(() => _chosen = r.label);
          widget.onChanged(r.value);
        },
        child: InputDecorator(
          isEmpty: widget.value.isEmpty,
          decoration: InputDecoration(
              labelText: widget.label,
              suffixIcon: const Icon(Icons.search_rounded)),
          child: Text(widget.value.isEmpty
              ? ''
              : (_chosen.isEmpty ? '#${widget.value}' : _chosen)),
        ),
      );
}

/// Type-ahead search sheet for students and other large lists.
Future<RChoice?> searchChoice(BuildContext context,
        {required String title,
        required RSource source,
        required String param}) =>
    showModalBottomSheet<RChoice>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _SearchSheet(title, source, param));

class _SearchSheet extends StatefulWidget {
  final String title, param;
  final RSource source;
  const _SearchSheet(this.title, this.source, this.param);
  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  Timer? _debounce;
  List<RChoice>? _results;
  String? _error;
  bool _busy = false;
  int _run = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    if (text.trim().length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final run = ++_run;
      setState(() => _busy = true);
      try {
        final r =
            await ResourceApi.search(widget.source, widget.param, text.trim());
        if (!mounted || run != _run) return;
        setState(() {
          _results = r;
          _error = null;
        });
      } catch (e) {
        if (mounted && run == _run) setState(() => _error = friendlyError(e));
      } finally {
        if (mounted && run == _run) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _results;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .6,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                    labelText: widget.title.replaceAll(' *', ''),
                    hintText: 'Type at least 2 letters',
                    prefixIcon: const Icon(Icons.search_rounded)),
                onChanged: _changed),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _error != null
                ? ErrorState(_error!)
                : r == null
                    ? const SizedBox.shrink()
                    : r.isEmpty
                        ? const EmptyState(title: 'No matches')
                        : ListView(children: [
                            for (final c in r)
                              ListTile(
                                  leading: Monogram(c.label, size: 36),
                                  title: Text(c.label),
                                  onTap: () => Navigator.pop(context, c))
                          ]),
          ),
        ]),
      ),
    );
  }
}

class _FileInput extends StatefulWidget {
  final String label, value;
  final RKind kind;
  final PickedFile? file;
  final ValueChanged<String> onChanged;
  final ValueChanged<PickedFile?>? onFile;
  const _FileInput(
      {required this.label,
      required this.kind,
      required this.value,
      required this.file,
      required this.onChanged,
      required this.onFile});
  @override
  State<_FileInput> createState() => _FileInputState();
}

class _FileInputState extends State<_FileInput> {
  bool _busy = false;

  Future<void> _pick(bool camera) async {
    setState(() => _busy = true);
    try {
      final f = await ResourceApi.pick(widget.kind.accept ?? RAccept.any,
          camera: camera);
      if (f == null) return;
      if (widget.kind.path != null) {
        widget.onChanged(await ResourceApi.uploadForUrl(widget.kind.path!, f));
      } else {
        widget.onFile?.call(f);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.kind.accept;
    final name = widget.file?.name ??
        (widget.kind.path != null && widget.value.isNotEmpty ? 'Uploaded' : '');
    return InputDecorator(
      decoration: InputDecoration(labelText: widget.label),
      child: Row(children: [
        Expanded(
            child: Text(_busy ? 'Please wait…' : (name.isEmpty ? 'None' : name),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (a == RAccept.image || a == RAccept.document)
          IconButton(
              tooltip: 'Take a photo',
              onPressed: _busy ? null : () => _pick(true),
              icon: const Icon(Icons.photo_camera_rounded)),
        IconButton(
            tooltip: 'Choose a file',
            onPressed: _busy ? null : () => _pick(false),
            icon: const Icon(Icons.attach_file_rounded)),
      ]),
    );
  }
}

/// What a form sends: a JSON body plus any files.
typedef FormSubmit = Future<void> Function(
    Map<String, String> values, Map<String, PickedFile> files);

/// Full-screen form with inline validation. It stays open, with everything
/// typed, when sending fails.
class ResourceFormPage extends StatefulWidget {
  final String title, submitLabel;
  final String? message;
  final List<RField> fields;
  final Map<String, String> initial;
  final bool editing, destructive;
  final ChoiceStore choices;
  final FormSubmit onSubmit;

  /// Unsaved entries are kept under this key until the app closes.
  final String? draftKey;

  const ResourceFormPage(
      {super.key,
      required this.title,
      required this.fields,
      required this.choices,
      required this.onSubmit,
      this.initial = const {},
      this.submitLabel = 'Save',
      this.message,
      this.editing = false,
      this.destructive = false,
      this.draftKey});

  static final Map<String, Map<String, String>> _drafts = {};
  static void clearDrafts() => _drafts.clear();

  @override
  State<ResourceFormPage> createState() => _ResourceFormPageState();
}

class _ResourceFormPageState extends State<ResourceFormPage> {
  late final Map<String, String> _values = {
    ...widget.initial,
    ...?ResourceFormPage._drafts[widget.draftKey],
  };
  final Map<String, PickedFile> _files = {};
  bool _busy = false, _dirty = false, _tried = false;
  String? _error;

  List<RField> get _fields => [
        for (final f in widget.fields)
          if (f.labelOf == null) f
      ];

  @override
  void initState() {
    super.initState();
    widget.choices.loadFor(_fields.map((f) => f.kind));
  }

  bool _missing(RField f) =>
      f.required &&
      !(widget.editing && f.kind.name == 'password') &&
      (f.kind.name == 'file'
          ? !widget.editing && _files[f.payloadKey] == null
          : (_values[f.payloadKey] ?? '').trim().isEmpty);

  void _set(RField f, String v) {
    setState(() {
      _values[f.payloadKey] = v;
      _dirty = true;
    });
    final key = widget.draftKey;
    if (key != null && f.kind.name != 'password') {
      (ResourceFormPage._drafts[key] ??= {})[f.payloadKey] = v;
    }
  }

  Future<void> _submit() async {
    final missing = _fields.where(_missing).toList();
    setState(() {
      _tried = true;
      _error = missing.isEmpty
          ? null
          : 'Please fill in: ${missing.map((f) => f.label).join(', ')}.';
    });
    if (missing.isNotEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.onSubmit(_values, _files);
      ResourceFormPage._drafts.remove(widget.draftKey);
      if (!mounted) return;
      _dirty = false;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException ? e.message : '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_dirty && !_busy,
        onPopInvokedWithResult: (popped, _) async {
          if (popped || _busy) return;
          final leave = await confirm(context,
              title: 'Leave without saving?',
              message: widget.draftKey == null
                  ? null
                  : 'What you typed is kept here until you close the app.',
              action: 'Leave');
          if (leave && context.mounted) {
            setState(() => _dirty = false);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) Navigator.pop(context);
            });
          }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(Space.gutter),
                  children: [
                    Readable(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.message != null)
                              Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: Space.l),
                                  child: Text(widget.message!)),
                            for (final f in _fields) ...[
                              ResourceInput(
                                  label: f.label,
                                  kind: f.kind,
                                  hint: f.placeholder,
                                  required: f.required &&
                                      !(widget.editing &&
                                          f.kind.name == 'password'),
                                  value: _values[f.payloadKey] ?? '',
                                  choices: widget.choices,
                                  file: _files[f.payloadKey],
                                  onFile: (x) => setState(() {
                                        _dirty = true;
                                        x == null
                                            ? _files.remove(f.payloadKey)
                                            : _files[f.payloadKey] = x;
                                      }),
                                  onChanged: (v) => _set(f, v)),
                              if (_tried && _missing(f))
                                Padding(
                                  padding: const EdgeInsets.only(
                                      left: Space.l, bottom: Space.l),
                                  child: Text('${f.label} is required',
                                      style: context.text.bodySmall?.copyWith(
                                          color: context.tpis.danger)),
                                ),
                            ],
                          ]),
                    )
                  ],
                ),
              ),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: Space.gutter),
                      child: Text(_error!,
                          style: TextStyle(color: context.tpis.danger))),
                ),
              Padding(
                padding: const EdgeInsets.all(Space.gutter),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: widget.destructive
                        ? FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFB3262B),
                            foregroundColor: Colors.white)
                        : null,
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(widget.submitLabel),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
