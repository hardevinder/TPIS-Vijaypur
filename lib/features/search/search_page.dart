import 'dart:async';

import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/session/session_controller.dart';
import '../../core/util/json.dart';
import '../../core/widgets/document_viewer.dart';
import '../../core/widgets/scan_page.dart';
import '../shell/app_router.dart';
import '../shell/module_groups.dart';

/// Searches modules on the device and, for staff, records through the
/// permission-aware `/api/global-search`.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _c = TextEditingController();
  Timer? _debounce;
  int _run = 0;
  bool _busy = false;
  String? _error;
  List<Json> _groups = [];
  final List<String> _recent = [];

  String get _role => SessionController.instance.role;
  String get _q => _c.text.trim();

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _changed() {
    _debounce?.cancel();
    setState(() {
      _error = null;
      if (_q.length < 2) _groups = [];
    });
    if (_q.length < 2 || _role == AppRoles.student) return;
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final run = ++_run;
    setState(() => _busy = true);
    try {
      final j =
          J.map(await Api.get('/api/global-search', {'q': _q, 'limit': 8}));
      if (!mounted || run != _run) return;
      setState(() => _groups = J.list(j['groups']));
      if (!_recent.contains(_q)) _recent.insert(0, _q);
      if (_recent.length > 6) _recent.removeLast();
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted && run == _run) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final modules = q.isEmpty
        ? const []
        : [
            for (final m in AppRouter.modulesFor(_role))
              if (m.title.toLowerCase().contains(q) ||
                  ModuleGroup.of(m).label.toLowerCase().contains(q))
                m
          ];
    final groups = [
      for (final g in _groups)
        if (J.list(g['items']).isNotEmpty) g
    ];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
            controller: _c,
            onChanged: (_) => _changed(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
                hintText: _role == AppRoles.student
                    ? 'Search modules'
                    : 'Search people, records and modules',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.isEmpty
                    ? _role == AppRoles.student
                        ? null
                        : IconButton(
                            tooltip: 'Scan a barcode or QR code',
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            onPressed: () async {
                              final code = await scanCode(context);
                              if (code == null || !mounted) return;
                              _c.text = code;
                              _changed();
                            })
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _c.clear();
                          _changed();
                        }))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Space.gutter),
        children: [
          Readable(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_busy) const LinearProgressIndicator(minHeight: 2),
                  if (_q.isEmpty && _recent.isNotEmpty) ...[
                    const SectionTitle('Recent searches'),
                    Wrap(spacing: Space.s, children: [
                      for (final r in _recent)
                        ActionChip(
                            label: Text(r),
                            onPressed: () {
                              _c.text = r;
                              _changed();
                            }),
                    ]),
                  ],
                  if (_q.isEmpty && _recent.isEmpty)
                    EmptyState(
                        icon: Icons.search_rounded,
                        title: 'Find anything',
                        message: _role == AppRoles.student
                            ? 'Type a module name such as fees or timetable.'
                            : 'Try a name, admission number, phone number, receipt or module.'),
                  if (modules.isNotEmpty) ...[
                    const SectionTitle('Modules'),
                    for (final m in modules.take(8))
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: IconBadge(m.icon, size: 38),
                          title: Text(m.title),
                          subtitle: Text(ModuleGroup.of(m).label),
                          onTap: () => Navigator.pushNamed(context, m.route)),
                  ],
                  for (final g in groups) ...[
                    SectionTitle(J.str(g, 'label') ?? 'Results'),
                    for (final i in J.list(g['items'])) _item(i),
                  ],
                  if (_error != null) ErrorState(_error!, onRetry: _search),
                  if (_q.length >= 2 &&
                      !_busy &&
                      _error == null &&
                      modules.isEmpty &&
                      groups.isEmpty)
                    const EmptyState(
                        title: 'No results',
                        message: 'Check the spelling or try fewer words.'),
                ]),
          ),
        ],
      ),
    );
  }

  Widget _item(Json i) {
    final path = J.str(i, 'path') ?? '';
    final open = path.isNotEmpty && AppRouter.canOpen(path, _role);
    final title = J.str(i, 'title') ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Monogram(title, size: 38),
      title: Text(title),
      subtitle: Text(J.str(i, 'subtitle') ?? ''),
      trailing: J.str(i, 'status') == null
          ? null
          : StatusPill(J.humanize(J.str(i, 'status')!)),
      onTap: open
          ? () => Navigator.pushNamed(context, path)
          : () => showModalBottomSheet<void>(
              context: context, builder: (_) => _ResultSheet(i)),
    );
  }
}

class _ResultSheet extends StatelessWidget {
  final Json item;
  const _ResultSheet(this.item);

  @override
  Widget build(BuildContext context) {
    final actions = [
      for (final a in J.list(item['actions']))
        if ((J.str(a, 'path') ?? '').isNotEmpty) a
    ];
    final role = SessionController.instance.role;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Monogram(J.str(item, 'title') ?? '', size: 56),
          const SizedBox(height: Space.m),
          Text(J.str(item, 'title') ?? '', style: context.text.titleLarge),
          Text(J.str(item, 'subtitle') ?? '', textAlign: TextAlign.center),
          const SizedBox(height: Space.m),
          for (final a in actions)
            if (AppRouter.canOpen(J.str(a, 'path')!, role))
              ListTile(
                  leading: const Icon(Icons.arrow_forward_rounded),
                  title: Text(J.str(a, 'label') ?? 'Open'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, J.str(a, 'path')!);
                  })
            else if (J.str(a, 'path')!.toLowerCase().contains('pdf'))
              ListTile(
                  leading: const Icon(Icons.picture_as_pdf_rounded),
                  title: Text(J.str(a, 'label') ?? 'Open document'),
                  onTap: () => openRemoteDocument(context, J.str(a, 'path')!,
                      title: J.str(item, 'title') ?? 'Document')),
        ]),
      ),
    );
  }
}
