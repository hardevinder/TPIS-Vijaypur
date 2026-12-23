import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/session/permission_store.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import 'body_builders.dart';
import 'resource_api.dart';
import 'resource_form.dart';
import 'resource_spec.dart';

/// Lists, filters, creates, edits and acts on the records of one ERP page.
class ResourceScreen extends StatefulWidget {
  final ResourceSpec spec;
  final String role;
  const ResourceScreen({super.key, required this.spec, required this.role});

  @override
  State<ResourceScreen> createState() => _ResourceScreenState();
}

class _ResourceScreenState extends State<ResourceScreen> {
  static const _page = 60;

  late final Map<String, String> _filters = {
    for (final f in spec.filters) f.param: defaultFilterValue(f.defaultValue)
  };
  final _choices = ChoiceStore();
  final _search = TextEditingController();
  List<Json>? _rows;
  String? _error;
  bool _loading = false;
  int _run = 0;
  int _shown = _page;

  ResourceSpec get spec => widget.spec;

  /// Backend-granted actions narrow what the page's own rules allow.
  bool _can(String action) =>
      PermissionStore.instance.canDo(spec.route, action);
  bool get _canWrite => spec.canWrite(widget.role);

  RFilter? get _missing {
    for (final f in spec.filters) {
      if (f.required && (_filters[f.param] ?? '').isEmpty) return f;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _choices.loadFor(spec.filters.map((f) => f.kind));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _missing == null ? _load() : _openFilters();
    });
  }

  @override
  void dispose() {
    _choices.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_missing != null) {
      setState(() => _rows = null);
      return;
    }
    final run = ++_run;
    setState(() {
      _loading = true;
      _error = null;
    });
    final path = spec.listPathFor(widget.role);
    try {
      final rows = await ResourceApi.list(J.fill(path, _filters),
          query: {
            ...spec.listQuery,
            for (final e in _filters.entries)
              if (e.value.isNotEmpty && !path.contains('{${e.key}}'))
                e.key: e.value
          },
          keys: spec.listKeys,
          objectAsRecord: spec.objectAsRecord);
      if (!mounted || run != _run) return;
      setState(() {
        _rows = rows;
        _shown = _page;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
      if (_rows != null) toast(context, _error!, error: true);
    }
  }

  List<Json> get _visible {
    final q = _search.text.trim().toLowerCase();
    final rows = _rows ?? const [];
    if (q.isEmpty) return rows;
    final keys = spec.searchKeys.isEmpty
        ? [spec.titleKey, ...spec.subtitleKeys]
        : spec.searchKeys;
    return [
      for (final r in rows)
        if (keys.any((k) => (J.str(r, k) ?? '').toLowerCase().contains(q))) r
    ];
  }

  // ---------------------------------------------------------------- writing

  Future<bool> _edit([Json? row]) async {
    final editing = row != null;
    final fields = [
      for (final f in spec.fields)
        if (f.inForm && (editing ? f.editable : f.inCreate)) f
    ];
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      settings: const RouteSettings(name: '/resource-form'),
      builder: (_) => ResourceFormPage(
        title: editing ? 'Edit ${spec.title}' : 'New: ${spec.title}',
        fields: fields,
        editing: editing,
        choices: _choices,
        initial: editing ? initialValues(fields, row) : const {},
        draftKey: editing ? null : spec.route,
        onSubmit: (values, files) async {
          final body = formBody(fields, values, _choices);
          if (!editing) body.addAll(spec.createFixed);
          final source = {...values, ...?row};
          final path =
              J.fill(editing ? spec.updatePath! : spec.createPath!, source);
          await sendForm(editing ? spec.updateMethod : 'POST', path, body,
              files, spec.multipart);
        },
      ),
    ));
    if (ok != true || !mounted) return false;
    toast(context, editing ? 'Updated' : 'Saved');
    await _load();
    return true;
  }

  Future<bool> _delete(Json row) async {
    final yes = await confirm(context,
        title: 'Delete this record?',
        message: 'This cannot be undone.',
        action: 'Delete',
        destructive: true);
    if (!yes || !mounted) return false;
    try {
      await Api.delete(J.fill(spec.deletePath!, row));
      if (mounted) toast(context, 'Deleted');
      await _load();
      return true;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
      return false;
    }
  }

  /// Runs a record or toolbar action. True when the server accepted it.
  Future<bool> _act(RAction a, Json row) async {
    if (a.opensFile) {
      final extra = <String, String>{};
      if (a.inputs.isNotEmpty) {
        final ok = await _form(a, row, (v, _) async => extra.addAll(v));
        if (ok != true || !mounted) return false;
      }
      await openRemoteDocument(context, J.fill(a.path, {...extra, ...row}),
          title: '${a.title} ${J.str(row, spec.titleKey) ?? ''}'.trim());
      return false;
    }
    Future<void> send(
        Map<String, String> values, Map<String, PickedFile> files) async {
      final body = <String, dynamic>{
        for (final e in a.fixedBody.entries)
          e.key: switch (e.value) {
            'true' => true,
            'false' => false,
            final v => v
          }
      };
      if (a.bodyBuilder != null) {
        body.addAll(buildBody(a.bodyBuilder!,
            row: row, filters: _filters, inputs: values, rows: _visible));
      }
      body.addAll(formBody(a.inputs, values, _choices));
      if (a.idAs != null) {
        body[a.idAs!] = encodeValue(J.str(row, spec.idKey) ?? '', RKind.number);
      }
      await sendForm(
          a.method,
          J.fill(a.path, {...values, ..._filterRow, ...row}),
          a.wrapKey == null
              ? body
              : {
                  a.wrapKey!: [body]
                },
          files,
          a.multipart);
    }

    var ok = false;
    if (a.inputs.isEmpty) {
      final yes = await confirm(context,
          title: a.title,
          message: a.confirm,
          action: a.title,
          destructive: a.destructive);
      if (!yes || !mounted) return false;
      try {
        await send(const {}, const {});
        ok = true;
      } catch (e) {
        if (mounted) {
          toast(context, e is BuilderError ? e.message : friendlyError(e),
              error: true);
        }
      }
    } else {
      ok = await _form(a, row, send) == true;
    }
    if (ok && mounted) {
      toast(context, '${a.title}: done');
      await _load();
    }
    return ok;
  }

  Json get _filterRow => {
        for (final e in _filters.entries)
          if (e.value.isNotEmpty) e.key: e.value
      };

  Future<bool?> _form(RAction a, Json row, FormSubmit submit) =>
      Navigator.of(context).push<bool>(MaterialPageRoute(
          settings: const RouteSettings(name: '/resource-action'),
          builder: (_) => ResourceFormPage(
              title: a.title,
              message: a.confirm,
              fields: a.inputs,
              choices: _choices,
              editing: a.prefill,
              destructive: a.destructive,
              submitLabel: a.opensFile ? 'Open' : 'Confirm',
              initial: a.prefill ? initialValues(a.inputs, row) : const {},
              onSubmit: submit)));

  // ---------------------------------------------------------------- filters

  Future<void> _openFilters() async {
    final draft = {..._filters};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, set) => Padding(
          padding: EdgeInsets.fromLTRB(Space.l, 0, Space.l,
              Space.l + MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: Text('Filters', style: context.text.titleLarge)),
                TextButton(
                    onPressed: () => set(() {
                          for (final f in spec.filters) {
                            draft[f.param] = defaultFilterValue(f.defaultValue);
                          }
                        }),
                    child: const Text('Reset')),
              ]),
              const SizedBox(height: Space.m),
              for (final f in spec.filters)
                ResourceInput(
                    label: f.label,
                    kind: f.kind,
                    required: f.required,
                    value: draft[f.param] ?? '',
                    choices: _choices,
                    onChanged: (v) => set(() => draft[f.param] = v)),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: () => Navigator.pop(sheet, true),
                    child: const Text('Show results')),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _filters.addAll(draft));
    await _load();
  }

  // --------------------------------------------------------- import / export

  Map<String, dynamic> get _query => {...spec.listQuery, ..._filterRow};

  Future<void> _import() async {
    try {
      final f = await ResourceApi.pick(RAccept.spreadsheet);
      if (f == null || !mounted) return;
      final yes = await confirm(context,
          title: 'Import ${f.name}?',
          message: 'Records in the file will be added to ${spec.title}.',
          action: 'Import');
      if (!yes) return;
      final extra = {
        for (final p in spec.importFormFields)
          if ((_filters[p] ?? '').isNotEmpty) p: _filters[p]
      };
      final r = await Api.send('POST', spec.importPath!,
          query: extra, body: extra, files: [ApiFile('file', f.name, f.bytes)]);
      if (!mounted) return;
      toast(context, J.str(J.map(r), 'message') ?? 'Import finished');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  List<PopupMenuEntry<VoidCallback>> _menu() => [
        if (spec.exportPath != null && _can('export'))
          PopupMenuItem(
              value: () => openRemoteDocument(
                  context, J.fill(spec.exportPath!, _filterRow),
                  title: spec.title,
                  query: _query,
                  fallbackExtension: spec.exportFormat),
              child: Text(spec.exportLabel ??
                  (spec.exportFormat == 'xlsx'
                      ? 'Export to Excel'
                      : 'Export PDF'))),
        if (spec.pdfExportPath != null && _can('export'))
          PopupMenuItem(
              value: () => openRemoteDocument(
                  context, J.fill(spec.pdfExportPath!, _filterRow),
                  title: spec.title, query: _query),
              child: const Text('Export PDF')),
        if (spec.importPath != null && _canWrite && _can('create'))
          PopupMenuItem(value: _import, child: const Text('Import from Excel')),
        if (_canWrite)
          for (final a in spec.toolActions)
            PopupMenuItem(value: () => _act(a, {}), child: Text(a.title)),
      ];

  // ---------------------------------------------------------------- view

  Future<void> _open(Json row) async {
    await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: '/resource-detail'),
        builder: (_) => ResourceDetailPage(
            spec: spec,
            row: row,
            actions: spec.actionsFor(row, widget.role),
            onEdit: spec.updatePath != null && _canWrite && _can('edit')
                ? () => _edit(row)
                : null,
            onDelete: spec.canDelete(widget.role) && _can('delete')
                ? () => _delete(row)
                : null,
            onAction: (a) => _act(a, row))));
  }

  @override
  Widget build(BuildContext context) {
    final menu = _menu();
    final active = _filters.values.where((v) => v.isNotEmpty).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(spec.title),
        actions: [
          if (spec.filters.isNotEmpty)
            IconButton(
                tooltip: active == 0 ? 'Filters' : 'Filters, $active active',
                onPressed: _openFilters,
                icon: Badge(
                    isLabelVisible: active > 0,
                    label: Text('$active'),
                    child: const Icon(Icons.tune_rounded))),
          if (menu.isNotEmpty)
            PopupMenuButton<VoidCallback>(
                tooltip: 'More operations',
                enabled: _missing == null,
                onSelected: (f) => f(),
                itemBuilder: (_) => menu),
        ],
      ),
      floatingActionButton:
          spec.createPath != null && _canWrite && _can('create')
              ? FloatingActionButton.extended(
                  onPressed: _edit,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add'))
              : null,
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    final missing = _missing;
    if (missing != null) {
      return EmptyState(
          icon: Icons.tune_rounded,
          title: 'Choose ${missing.label.toLowerCase()}',
          message: 'Select the filters to load this page.',
          action: 'Open filters',
          onAction: _openFilters);
    }
    final rows = _rows;
    if (rows == null) {
      return _error != null
          ? ErrorState(_error!, onRetry: _load)
          : const SingleChildScrollView(
              padding: EdgeInsets.all(Space.gutter),
              child: Readable(child: Skeleton()));
    }
    final visible = _visible;
    final shown = visible.length < _shown ? visible.length : _shown;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter,
          96 + MediaQuery.paddingOf(context).bottom),
      itemCount: shown + 2,
      itemBuilder: (context, i) {
        if (i == 0) return Readable(child: _header(rows, visible.length));
        if (i == shown + 1) return Readable(child: _footer(visible, shown));
        final row = visible[i - 1];
        return Readable(
          child: Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: ResourceTile(spec: spec, row: row, onTap: () => _open(row)),
          ),
        );
      },
    );
  }

  Widget _header(List<Json> rows, int count) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (rows.length > 6 || _search.text.isNotEmpty)
            TextField(
                controller: _search,
                onChanged: (_) => setState(() => _shown = _page),
                decoration: InputDecoration(
                    hintText: 'Search in ${spec.title.toLowerCase()}',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(_search.clear)))),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.m),
            child: Wrap(spacing: Space.xl, runSpacing: Space.s, children: [
              _Total(
                  count == rows.length ? '$count' : '$count of ${rows.length}',
                  'Records'),
              for (final s in spec.summaries)
                if (s.key != null && rows.isNotEmpty)
                  _Total(
                      displayValue({
                        'v': rows.fold<double>(
                            0, (a, r) => a + (J.number(r, s.key!) ?? 0))
                      }, 'v', s.kind),
                      s.label),
            ]),
          ),
        ],
      );

  Widget _footer(List<Json> visible, int shown) {
    if (visible.isEmpty) {
      return EmptyState(
          title: _search.text.isEmpty ? 'No records' : 'No matches',
          message: _search.text.isEmpty ? spec.note : 'Try another search.');
    }
    return Column(children: [
      if (shown < visible.length)
        TextButton(
            onPressed: () => setState(() => _shown += _page),
            child: Text('Show more (${visible.length - shown} left)')),
      if (spec.note != null)
        Padding(
            padding: const EdgeInsets.all(Space.m),
            child: Text(spec.note!,
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft))),
    ]);
  }
}

class _Total extends StatelessWidget {
  final String value, label;
  const _Total(this.value, this.label);
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: context.text.titleMedium),
          Text(label,
              style: context.text.bodySmall
                  ?.copyWith(color: context.tpis.textSoft)),
        ]),
      );
}

class ResourceTile extends StatelessWidget {
  final ResourceSpec spec;
  final Json row;
  final VoidCallback? onTap;
  const ResourceTile(
      {super.key, required this.spec, required this.row, this.onTap});

  @override
  Widget build(BuildContext context) {
    final title =
        J.str(row, spec.titleKey) ?? '#${J.str(row, spec.idKey) ?? ''}';
    final sub = [
      for (final k in spec.subtitleKeys)
        displayValue(
            row,
            k,
            spec.fields
                .firstWhere((f) => f.key == k,
                    orElse: () => RField(key: k, label: ''))
                .kind)
    ].where((v) => v != '—').join(' · ');
    final status = spec.statusKey == null ? null : _status(spec.statusKey!);
    return TCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.m),
      child: Row(children: [
        Monogram(title),
        const SizedBox(width: Space.m),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall),
            if (sub.isNotEmpty)
              Text(sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
          ]),
        ),
        const SizedBox(width: Space.s),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (spec.trailingKey != null)
              Text(displayValue(row, spec.trailingKey!, spec.trailingKind),
                  textAlign: TextAlign.end, style: context.text.titleSmall),
            if (status != null) StatusPill(status),
          ]),
        ),
      ]),
    );
  }

  /// Boolean status flags read as Active / Inactive.
  String? _status(String key) {
    final v = J.raw(row, key);
    if (v == null) return null;
    if (v is bool || (v is num && (v == 0 || v == 1))) {
      return J.truthy(v) ? 'Active' : 'Inactive';
    }
    return J.humanize(J.str(row, key)!);
  }
}

const _secretWords = [
  'password',
  'token',
  'secret',
  'api_key',
  'apikey',
  'otp'
];

class ResourceDetailPage extends StatelessWidget {
  final ResourceSpec spec;
  final Json row;
  final List<RAction> actions;
  final Future<bool> Function()? onEdit;
  final Future<bool> Function()? onDelete;
  final Future<bool> Function(RAction) onAction;
  const ResourceDetailPage(
      {super.key,
      required this.spec,
      required this.row,
      required this.actions,
      required this.onEdit,
      required this.onDelete,
      required this.onAction});

  @override
  Widget build(BuildContext context) {
    final known = {for (final f in spec.fields) ...f.key.split('|')};
    final extra = row.keys
        .where((k) =>
            !known.contains(k) &&
            row[k] != null &&
            row[k] is! List &&
            row[k] is! Map &&
            !_secretWords.any(k.toLowerCase().contains))
        .toList()
      ..sort();
    final nested = [
      for (final e in row.entries)
        if (J.list(e.value).isNotEmpty) (e.key, J.list(e.value))
    ];
    Future<void> then(Future<bool> f) async {
      if (await f && context.mounted) Navigator.pop(context);
    }

    return Scaffold(
      appBar: AppBar(
          title: Text(J.str(row, spec.titleKey) ?? spec.title),
          actions: [
            if (onEdit != null)
              IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: () => then(onEdit!())),
            if (onDelete != null)
              IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => then(onDelete!())),
          ]),
      body: ListView(
        padding: const EdgeInsets.all(Space.gutter)
            .copyWith(bottom: 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          Readable(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.l),
                  child: Wrap(spacing: Space.s, runSpacing: Space.s, children: [
                    for (final a in actions)
                      OutlinedButton.icon(
                          style: a.destructive
                              ? OutlinedButton.styleFrom(
                                  foregroundColor: context.tpis.danger)
                              : null,
                          onPressed: () => then(onAction(a)),
                          icon: Icon(a.symbol, size: 18),
                          label: Text(a.title)),
                  ]),
                ),
              DetailCard([
                for (final f in spec.fields)
                  if (f.inDetail) (f.label, displayValue(row, f.key, f.kind))
              ]),
              if (extra.isNotEmpty) ...[
                const SizedBox(height: Space.m),
                TCard(
                  padding: EdgeInsets.zero,
                  child: ExpansionTile(
                      shape: const Border(),
                      title: const Text('More details'),
                      children: [
                        for (final k in extra)
                          DetailRow(J.humanize(k), J.str(row, k) ?? '—')
                      ]),
                ),
              ],
              for (final (key, items) in nested) ...[
                SectionTitle('${J.humanize(key)} (${items.length})'),
                for (final item in items.take(100))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: DetailCard([
                      for (final e in item.entries)
                        if (e.value != null &&
                            e.value is! List &&
                            e.value is! Map &&
                            !_secretWords.any(e.key.toLowerCase().contains))
                          (J.humanize(e.key), J.str(item, e.key) ?? '—')
                    ].take(8).toList()),
                  ),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}

class DetailCard extends StatelessWidget {
  final List<(String, String)> rows;
  const DetailCard(this.rows, {super.key});
  @override
  Widget build(BuildContext context) => TCard(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Column(children: [for (final (a, b) in rows) DetailRow(a, b)]));
}

class DetailRow extends StatelessWidget {
  final String label, value;
  const DetailRow(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: Space.l, vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                flex: 4,
                child: Text(label,
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.tpis.textSoft))),
            const SizedBox(width: Space.m),
            Expanded(
                flex: 6,
                child: SelectableText(value,
                    textAlign: TextAlign.end, style: context.text.bodyMedium)),
          ]),
        ),
      );
}

// ------------------------------------------------------------ pure helpers

/// Form values for an existing record.
Map<String, String> initialValues(List<RField> fields, Json row) => {
      for (final f in fields) f.payloadKey: _initial(f, row),
    };

String _initial(RField f, Json row) {
  switch (f.kind.name) {
    case 'password' || 'file':
      return '';
    case 'lookup' || 'search':
      return J.str(row, f.payloadKey) ?? J.str(row, f.key) ?? '';
    case 'multiLookup' || 'multiSelect':
      final v = row[f.payloadKey];
      if (v is! List) return J.str(row, f.key) ?? '';
      return [
        for (final e in v)
          if (e != null) e is Map ? '${e['id'] ?? e['slug'] ?? ''}' : '$e'
      ].join(',');
    case 'bool':
      return '${J.truthy(J.raw(row, f.key))}';
    case 'date' || 'dateTime':
      final d = J.date(J.raw(row, f.key));
      return d == null ? '' : J.iso(d);
    default:
      return J.str(row, f.key) ?? '';
  }
}

/// JSON body for a form. Files are sent separately; a blank password means
/// "keep the current one" and is left out.
Map<String, dynamic> formBody(
    List<RField> fields, Map<String, String> values, ChoiceStore choices) {
  final body = <String, dynamic>{};
  for (final f in fields) {
    if (!f.inBody || f.kind.name == 'file') continue;
    final value = values[f.payloadKey] ?? '';
    if (f.kind.name == 'password' && value.isEmpty) continue;
    if (f.labelOf != null) {
      final other = fields.where((x) => x.payloadKey == f.labelOf).firstOrNull;
      final source = other?.kind.source;
      final options = source == null
          ? other?.kind.choices ?? const <RChoice>[]
          : choices.of(source) ?? const <RChoice>[];
      body[f.payloadKey] = options
              .where((c) => c.value == values[f.labelOf])
              .firstOrNull
              ?.label ??
          f.placeholder ??
          '';
      continue;
    }
    body[f.payloadKey] = encodeValue(value, f.kind);
  }
  return body;
}

Future<void> sendForm(String method, String path, Map<String, dynamic> body,
    Map<String, PickedFile> files, bool multipart) async {
  await Api.send(method, path,
      body: method == 'DELETE' && body.isEmpty ? null : body,
      files: multipart || files.isNotEmpty
          ? [
              for (final e in files.entries)
                ApiFile(e.key, e.value.name, e.value.bytes)
            ]
          : null);
}
