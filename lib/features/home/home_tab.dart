import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../auth/role_manager.dart';
import '../../core/design/theme.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/session/branch_store.dart';
import '../../core/session/permission_store.dart';
import '../../core/session/session_controller.dart';
import '../chat/chat_unread.dart';
import '../notifications/notification_store.dart';
import '../shell/app_router.dart';
import '../shell/module_item.dart';
import '../shell/module_prefs.dart';
import '../shell/modules_tab.dart';
import '../shell/native_routes.dart';
import '../shell/switchers.dart';
import 'home_data.dart';

class HomeTab extends StatefulWidget {
  final String role;
  final VoidCallback onModules;
  const HomeTab({super.key, required this.role, required this.onModules});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  /// What families open most, shown until they choose favourites.
  static const _familyFirst = [
    '/attendance', '/diaries', '/fee-details', '/timetable', '/circulars', //
    '/assignments', '/student/bus-live', '/student/date-sheet', '/leave'
  ];

  HomeData? _data;
  String? _error;
  bool _loading = true;
  String? _branch;

  @override
  void initState() {
    super.initState();
    _branch = BranchStore.headerValue;
    BranchStore.instance.addListener(_branchChanged);
    _load();
  }

  @override
  void dispose() {
    BranchStore.instance.removeListener(_branchChanged);
    super.dispose();
  }

  void _branchChanged() {
    if (_branch == BranchStore.headerValue) {
      if (mounted) setState(() {});
      return;
    }
    _branch = BranchStore.headerValue;
    _data = null;
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final d = await loadHome(widget.role);
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable:
            Listenable.merge([ModulePrefs.instance, PermissionStore.instance]),
        builder: (context, _) {
          final modules = {
            for (final m in AppRouter.modulesFor(widget.role)) m.route: m
          };
          List<ModuleItem> pick(List<String> routes) => [
                for (final r in routes)
                  if (modules[r] != null) modules[r]!
              ];
          final prefs = ModulePrefs.instance;
          final favourites = pick(prefs.favourites);
          final recents = pick(prefs.recents);
          final quick = favourites.isNotEmpty
              ? favourites
              : {
                  if (AppRoles.normalize(widget.role) == AppRoles.student)
                    ...pick(_familyFirst),
                  ...modules.values
                }.take(9).toList();
          final detailed = detailedDashboards[AppRoles.normalize(widget.role)];
          return Scaffold(
            floatingActionButton: AppRouter.canOpen('/school-chat', widget.role)
                ? ValueListenableBuilder(
                    valueListenable: ChatUnread.instance,
                    builder: (context, n, _) => Badge(
                          isLabelVisible: n > 0,
                          label: Text(n > 99 ? '99+' : '$n'),
                          child: FloatingActionButton(
                              heroTag: 'chat',
                              tooltip: n > 0
                                  ? 'School Chat, $n unread'
                                  : 'School Chat',
                              onPressed: () =>
                                  Navigator.pushNamed(context, '/school-chat'),
                              child: const Icon(Icons.forum_rounded)),
                        ))
                : null,
            body: RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: EdgeInsets.zero, children: [
                _Hero(role: widget.role),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Space.gutter, 0, Space.gutter, 96),
                  child: Readable(
                    maxWidth: 1100,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._overview(context),
                          if (detailed != null &&
                              AppRouter.canOpen(detailed, widget.role))
                            Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                    onPressed: () =>
                                        Navigator.pushNamed(context, detailed),
                                    icon: const Icon(
                                        Icons.space_dashboard_rounded),
                                    label:
                                        const Text('Open detailed dashboard'))),
                          SectionTitle(
                              favourites.isEmpty
                                  ? 'Quick access'
                                  : 'Favourites',
                              action: 'All modules',
                              onAction: widget.onModules),
                          ModuleGrid(quick),
                          if (recents.isNotEmpty) ...[
                            const SectionTitle('Recent'),
                            ModuleGrid(recents.take(4).toList()),
                          ],
                        ]),
                  ),
                ),
              ]),
            ),
          );
        },
      );

  List<Widget> _overview(BuildContext context) {
    final d = _data;
    if (d == null && _loading) {
      return const [
        SectionTitle('Today'),
        Skeleton(count: 2, height: 96),
      ];
    }
    if (d == null) {
      return [
        const SectionTitle('Today'),
        TCard(
            child: Row(children: [
          Expanded(child: Text(_error ?? 'Could not load today’s figures.')),
          TextButton(onPressed: _load, child: const Text('Try again')),
        ])),
      ];
    }
    if (d.stats.isEmpty && !d.partial) return const [];
    return [
      const SectionTitle('Today'),
      TileGrid(children: [
        for (final s in d.stats)
          StatTile(
              label: s.label,
              value: s.value,
              icon: s.icon,
              helper: s.helper,
              onTap: s.route != null && AppRouter.canOpen(s.route!, widget.role)
                  ? () => openModule(context, s.route!)
                  : null)
      ]),
      if (d.partial)
        Padding(
          padding: const EdgeInsets.only(top: Space.s),
          child: Text('Some figures could not be loaded. Pull down to retry.',
              style: context.text.bodySmall
                  ?.copyWith(color: context.tpis.textSoft)),
        ),
    ];
  }
}

class _Hero extends StatelessWidget {
  final String role;
  const _Hero({required this.role});

  static String _greeting(int hour) => hour < 12
      ? 'Good morning'
      : hour < 17
          ? 'Good afternoon'
          : 'Good evening';

  @override
  Widget build(BuildContext context) {
    final s = SessionController.instance;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(Theme.of(context).brightness, header: Brightness.dark),
      child: Container(
        decoration: BoxDecoration(
            gradient: roleGradient(role),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(Corner.l))),
        padding: EdgeInsets.fromLTRB(Space.gutter,
            MediaQuery.paddingOf(context).top + Space.m, Space.s, Space.l),
        child: Readable(
          maxWidth: 1100,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Image.asset(Brand.logo,
                  width: 44, height: 44, semanticLabel: Brand.school),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(DateTime.now().hour),
                          style: const TextStyle(color: Colors.white70)),
                      Text(s.name.isEmpty ? 'Welcome' : s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleLarge
                              ?.copyWith(color: Colors.white)),
                    ]),
              ),
              ListenableBuilder(
                listenable: NotificationStore.instance,
                builder: (context, _) {
                  final n = NotificationStore.instance.unread;
                  return IconButton(
                      tooltip:
                          n > 0 ? 'Notifications, $n unread' : 'Notifications',
                      color: Colors.white,
                      onPressed: () =>
                          Navigator.pushNamed(context, '/notifications'),
                      icon: Badge(
                          isLabelVisible: n > 0,
                          label: Text(n > 99 ? '99+' : '$n'),
                          child: const Icon(Icons.notifications_rounded)));
                },
              ),
            ]),
            const SizedBox(height: Space.m),
            Wrap(spacing: Space.s, runSpacing: Space.s, children: [
              _Chip(
                  icon: AppRoles.icon(role),
                  label: AppRoles.label(role),
                  onTap: s.supportedRoles.length > 1
                      ? () => showRoleSwitcher(context)
                      : null),
              ListenableBuilder(
                  listenable: BranchStore.instance,
                  builder: (context, _) {
                    final b = BranchStore.instance;
                    return b.activeName.isEmpty
                        ? const SizedBox.shrink()
                        : _Chip(
                            icon: Icons.apartment_rounded,
                            label: b.activeName,
                            onTap: b.canSwitch
                                ? () => showBranchSwitcher(context)
                                : null);
                  }),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _Chip({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: Space.m, vertical: onTap == null ? 8 : 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white))),
              if (onTap != null)
                const Icon(Icons.expand_more_rounded,
                    size: 18, color: Colors.white),
            ]),
          ),
        ),
      );
}
