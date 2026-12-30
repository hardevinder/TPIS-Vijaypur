import 'package:flutter/material.dart';
import 'package:studentapp_new/core/design/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studentapp_new/auth/role_manager.dart';
import 'package:studentapp_new/core/session/permission_store.dart';
import 'package:studentapp_new/features/shell/app_router.dart';
import 'package:studentapp_new/features/shell/module_groups.dart';
import 'package:studentapp_new/features/shell/native_routes.dart';
import 'package:studentapp_new/features/shell/role_menus.g.dart';

const _menuRole = {
  'inventory': AppRoles.inventoryAdmin,
  'healthStaff': AppRoles.healthStaff,
  'coordinator': AppRoles.coordinator,
};

void main() {
  tearDown(() => PermissionStore.instance.apply(const {}));

  test('every menu entry opens a screen for its role', () {
    final gaps = <String>[];
    roleMenus.forEach((key, items) {
      final role = _menuRole[key] ?? AppRoles.normalize(key);
      for (final m in items) {
        if (!AppRouter.canOpen(m.route, role)) gaps.add('$key ${m.route}');
      }
    });
    androidExtras.forEach((role, items) {
      for (final m in items) {
        if (!AppRouter.canOpen(m.route, role)) gaps.add('+$role ${m.route}');
      }
    });
    expect(gaps, isEmpty, reason: gaps.join('\n'));
  });

  test('every role has a workspace with modules', () {
    expect(AppRoles.mobileRolePriority, hasLength(19));
    for (final r in AppRoles.mobileRolePriority) {
      final modules = AppRouter.modulesFor(r);
      expect(modules.length, greaterThan(4), reason: r);
      expect(modules.map((m) => m.route).toSet(), hasLength(modules.length));
      final grouped = ModuleGroup.group(modules).values.expand((e) => e);
      expect(grouped, hasLength(modules.length), reason: r);
    }
  });

  test('students cannot open staff pages', () {
    for (final r in [
      '/transactions',
      '/users',
      '/payroll',
      '/marks-entry',
      '/teacher/attendance',
      '/command-center',
      '/students',
      '/access-control',
      '/library/books',
      '/enquiries',
    ]) {
      expect(AppRouter.canOpen(r, AppRoles.student), isFalse, reason: r);
    }
  });

  test('plain admin is refused super-admin pages', () {
    for (final r in AppRoles.superadminOnlyRoutes) {
      expect(AppRouter.canOpen(r, AppRoles.admin), isFalse, reason: r);
    }
    expect(AppRouter.canOpen('/superadmin/user-management', AppRoles.admin),
        isFalse,
        reason: 'the alias target decides');
    expect(AppRouter.canOpen('/classes', AppRoles.admin), isTrue);
  });

  test('lab in-charge sees stock but cannot move it', () {
    expect(AppRouter.canOpen('/inventory/items', AppRoles.labIncharge), isTrue);
    expect(AppRouter.canOpen('/inventory/issue-stock', AppRoles.labIncharge),
        isFalse);
  });

  test('withdrawn view permission hides the page', () {
    expect(
        AppRouter.canOpen('/student-fee-structure', AppRoles.accounts), isTrue);
    final module = PermissionStore.moduleFor('/student-fee-structure')!;
    PermissionStore.instance.apply({
      'ready': true,
      'enforcement': true,
      'managedModules': [module],
      'withdrawn': {
        module: ['view']
      },
    });
    expect(AppRouter.canOpen('/student-fee-structure', AppRoles.accounts),
        isFalse);
  });

  test('routes and deep links are normalised', () {
    expect(
        AppRouter.parse('pathseekers://online-classes').$1, '/online-classes');
    expect(AppRouter.parse('/School-Chat/?threadId=5').$1, '/school-chat');
    expect(AppRouter.parse('/school-chat?threadId=5').$2, {'threadId': '5'});
    expect(AppRouter.parse('').$1, '/');
    expect(AppRouter.parse('%%%').$1, startsWith('/'));
  });

  test('aliases point at pages that exist', () {
    for (final e in routeAliases.entries) {
      if (e.value == '/coordinator') continue;
      final ok =
          AppRoles.mobileRolePriority.any((r) => AppRouter.canOpen(e.key, r));
      expect(ok, isTrue, reason: '${e.key} → ${e.value}');
    }
  });

  testWidgets('pages with fixed light colours stay legible in dark mode',
      (t) async {
    Future<Brightness> shown(String route) async {
      late Brightness b;
      await t.pumpWidget(MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: Builder(builder: (c) {
            final page = AppRouter.resolve(route, 'student')!('student', {});
            b = page is Theme ? page.data.brightness : Theme.of(c).brightness;
            return const SizedBox();
          })));
      return b;
    }

    expect(await shown('/document-vault'), Brightness.light);
    expect(await shown('/student/activities-achievements'), Brightness.light);
    expect(await shown('/messages'), Brightness.dark);
    expect(await shown('/dashboard'), Brightness.dark);
    expect(await shown('/fee-details'), Brightness.dark);
  });
}
