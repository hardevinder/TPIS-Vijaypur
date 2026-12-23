import 'package:flutter/material.dart';
import 'package:quick_actions/quick_actions.dart';

import '../../auth/role_manager.dart';
import '../../core/session/permission_store.dart';
import '../../core/session/session_controller.dart';
import '../../core/design/tokens.dart';
import '../../services/notification_service.dart';
import '../chat/chat_unread.dart';
import '../home/home_tab.dart';
import '../notifications/notification_store.dart';
import '../profile/profile_tab.dart';
import '../search/search_page.dart';
import '../tasks/tasks_page.dart';
import 'app_router.dart';
import 'module_prefs.dart';
import 'modules_tab.dart';

/// The signed-in app: five tabs, the same for every role. The active role
/// decides what each tab contains.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _tabs = [
    ('Home', Icons.home_outlined, Icons.home_rounded),
    ('Modules', Icons.grid_view_outlined, Icons.grid_view_rounded),
    ('Search', Icons.search_rounded, Icons.search_rounded),
    ('Tasks', Icons.task_alt_outlined, Icons.task_alt_rounded),
    ('Profile', Icons.person_outline_rounded, Icons.person_rounded),
  ];

  final _session = SessionController.instance;
  int _index = 0;
  final _visited = {0};
  String _role = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_sessionChanged);
    PermissionStore.instance.addListener(_shortcuts);
    _sessionChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ChatUnread.instance.start();
      NotificationStore.instance.load();
      NotificationService.enableForUser();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_sessionChanged);
    PermissionStore.instance.removeListener(_shortcuts);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    NotificationStore.instance.load();
    ChatUnread.instance.refresh();
    if (PermissionStore.instance.isStale) _session.refreshAccess();
  }

  void _sessionChanged() {
    if (_role == _session.role) return;
    setState(() {
      _role = _session.role;
      _index = 0;
      _visited
        ..clear()
        ..add(0);
    });
    ModulePrefs.instance.load(_session.userId, _role);
    _shortcuts();
  }

  /// Launcher long-press shortcuts, limited to pages this role can open.
  void _shortcuts() {
    const wanted = {
      AppRoles.student: ['/timetable', '/diaries', '/fee-details'],
      AppRoles.teacher: ['/teacher/attendance', '/teacher/diary'],
      AppRoles.departmentHod: ['/teacher/attendance', '/teacher/diary'],
      AppRoles.driver: ['/driver'],
      AppRoles.accounts: ['/transactions', '/student-due'],
    };
    final routes = [...?wanted[_role], '/school-chat'];
    final modules = AppRouter.modulesFor(_role);
    try {
      const QuickActions().setShortcutItems([
        for (final r in routes)
          if (AppRouter.canOpen(r, _role))
            ShortcutItem(
                type: r,
                localizedTitle:
                    modules.where((m) => m.route == r).firstOrNull?.title ??
                        (r == '/driver' ? 'My Trips' : 'Open'),
                icon: 'ic_notification_large_tpis'),
      ]);
    } catch (_) {}
  }

  void _go(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  Widget _page(int i) => switch (i) {
        0 => HomeTab(role: _role, onModules: () => _go(1)),
        1 => ModulesTab(role: _role),
        2 => const SearchPage(),
        3 => const TasksPage(embedded: true),
        _ => const ProfileTab(),
      };

  @override
  Widget build(BuildContext context) {
    // Tabs are built when first opened and then kept.
    final body = IndexedStack(index: _index, children: [
      for (var i = 0; i < _tabs.length; i++)
        _visited.contains(i)
            ? KeyedSubtree(key: ValueKey('$_role-$i'), child: _page(i))
            : const SizedBox.shrink()
    ]);
    final wide = context.isWide;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(0);
      },
      child: Scaffold(
        body: wide
            ? Row(children: [
                NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: _go,
                    destinations: [
                      for (final (label, icon, selected) in _tabs)
                        NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(selected),
                            label: Text(label)),
                    ]),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ])
            : body,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _go,
                destinations: [
                    for (final (label, icon, selected) in _tabs)
                      NavigationDestination(
                          icon: Icon(icon),
                          selectedIcon: Icon(selected),
                          label: label),
                  ]),
      ),
    );
  }
}
