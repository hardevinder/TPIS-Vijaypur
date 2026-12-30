import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/session/permission_store.dart';
import '../../core/session/session_controller.dart';
import '../../core/util/json.dart';
import '../../screens/login_screen.dart';
import '../../screens/role_selection_screen.dart';
import '../custom/custom_routes.dart';
import '../resources/resource_screen.dart';
import '../resources/resource_spec.dart';
import 'home_shell.dart';
import 'module_item.dart';
import 'native_routes.dart';
import 'role_menus.g.dart';

/// Builds a screen. [args] carries query parameters and navigator arguments.
typedef PageBuilder = Widget Function(String role, Map<String, dynamic> args);

class AppPage {
  final Set<String> roles;
  final PageBuilder build;
  const AppPage(this.roles, this.build);
}

/// The one place that decides whether a role may open a route, and with which
/// screen. The backend still enforces every request.
class AppRouter {
  AppRouter._();

  /// "/a/b?x=1", "a/b", "pathseekers://a/b" → ("/a/b", {x: 1}).
  static (String, Map<String, dynamic>) parse(String raw) {
    var text = raw.trim();
    if (text.startsWith('pathseekers://')) {
      text = '/${text.substring('pathseekers://'.length)}';
    }
    final uri = Uri.tryParse(text);
    var path = (uri?.path ?? '').toLowerCase();
    if (!path.startsWith('/')) path = '/$path';
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return (path, {...?uri?.queryParameters});
  }

  static PageBuilder? resolve(String raw, String role) {
    final (first, query) = parse(raw);
    final normalized = AppRoles.normalize(role);
    if (!AppRoles.isMobileSupported(normalized)) return null;
    final path = routeAliases[first] ?? first;
    if (!PermissionStore.instance.canOpen(path)) return null;
    final access = AppRoles.accessRole(normalized, path);

    // Pages whose web address differs only by query ("worksheets").
    final keyed = raw.trim().toLowerCase();
    for (final key in {keyed, path}) {
      for (final table in [nativePages, customPages]) {
        final page = table[key];
        if (page != null && page.roles.contains(access)) {
          return (r, a) => legible(page.build(r, {...query, ...a}));
        }
      }
    }
    final spec = ResourceCatalog.specFor(path, normalized);
    if (spec != null) return (r, _) => ResourceScreen(spec: spec, role: r);
    return null;
  }

  static bool canOpen(String route, String role) =>
      resolve(route, role) != null;

  /// Modules for a role, limited to what it can actually open.
  static List<ModuleItem> modulesFor(String role) {
    final r = AppRoles.normalize(role);
    final base = switch (r) {
      AppRoles.admin => roleMenus['superadmin']!,
      AppRoles.departmentHod => roleMenus['teacher']!,
      AppRoles.inventoryAdmin ||
      AppRoles.storeIncharge ||
      AppRoles.labIncharge =>
        roleMenus['inventory']!,
      AppRoles.healthStaff => roleMenus['healthStaff']!,
      AppRoles.coordinator => roleMenus['coordinator']!,
      _ => roleMenus[r] ?? const <ModuleItem>[],
    };
    final seen = <String>{};
    return [
      for (final m in [...base, ...?androidExtras[r], ...commonExtras])
        if (seen.add(m.route.toLowerCase()) && canOpen(m.route, r)) m
    ];
  }

  static Route<dynamic> onGenerate(RouteSettings settings) {
    final name = settings.name ?? '/';
    final (path, _) = parse(name);
    final session = SessionController.instance;
    Widget page;
    if (path == '/login' || !session.isSignedIn) {
      page = const LoginScreen();
    } else if (path == '/choose-role') {
      page = const RoleSelectionScreen();
    } else if (path == '/' || path == '/home') {
      page = const HomeShell();
    } else {
      final builder = resolve(name, session.role);
      final args = settings.arguments;
      page = builder == null
          ? UnavailablePage(route: path)
          : builder(session.role,
              args is Map ? J.map(args) : {if (args != null) 'value': args});
    }
    return MaterialPageRoute(settings: settings, builder: (_) => page);
  }
}

class UnavailablePage extends StatelessWidget {
  final String route;
  const UnavailablePage({super.key, required this.route});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Not available')),
        body: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'You cannot open this page',
            message:
                'It is not part of your current role, or your administrator has withdrawn access. Switching role may help.',
            action: 'Go home',
            onAction: () => Navigator.of(context)
                .pushNamedAndRemoveUntil('/home', (_) => false)),
      );
}
