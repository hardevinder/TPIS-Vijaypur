// Opens every page of the app, for every role that may see it, against a fake
// server that answers in four ways. No page may throw.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studentapp_new/auth/role_manager.dart';
import 'package:studentapp_new/core/design/theme.dart';
import 'package:studentapp_new/core/session/realtime_hub.dart';
import 'package:studentapp_new/core/session/session_vault.dart';
import 'package:studentapp_new/features/custom/custom_routes.dart';
import 'package:studentapp_new/features/resources/resource_spec.dart';
import 'package:studentapp_new/features/shell/app_router.dart';
import 'package:studentapp_new/features/shell/native_routes.dart';

const _row = {
  'id': 1,
  'name': null,
  'title': 'Sample',
  'status': 'active',
  'date': '2026-04-01',
  'amount': '12.50',
  'class_id': 1,
  'section_id': 1,
  'class_name': 'V',
};

final _bodies = <String, http.Response Function(http.Request)>{
  'empty': (_) => http.Response('{}', 200),
  'rows': (_) => http.Response(
      jsonEncode({
        'success': true,
        for (final k in const [
          'data', 'rows', 'items', 'records', 'students', 'employees', //
          'classes', 'sections', 'subjects', 'sessions', 'results',
          'assignments', 'notifications', 'threads', 'plans', 'reports',
          'requests', 'roles', 'users', 'modules', 'resources', 'books'
        ])
          k: [
            _row,
            {..._row, 'id': 2}
          ]
      }),
      200,
      headers: const {'content-type': 'application/json'}),
  'server error': (_) => http.Response('{"message":"Broken"}', 500),
  'not json': (_) => http.Response('<html>Bad gateway</html>', 200),
};

/// Real text widths; the default test font draws every letter as a square.
Future<void> _loadRoboto() async {
  final root = File(Platform.resolvedExecutable).parent.path;
  final cache = root.substring(0, root.indexOf('/cache/') + 7);
  for (final (family, file) in const [
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf')
  ]) {
    final bytes =
        File('$cache/artifacts/material_fonts/$file').readAsBytesSync();
    await (FontLoader(family)
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  }
}

void main() {
  setUpAll(_loadRoboto);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionVault.debugSetToken('test-token');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => '/tmp');
  });

  final routes = <String, String>{};
  void add(String route, Set<String> roles) =>
      routes[route] = roles.firstWhere(AppRoles.mobileRolePriority.contains);
  nativePages.forEach((r, p) => add(r, p.roles));
  customPages.forEach((r, p) => add(r, p.roles));
  for (final e in ResourceCatalog.byRoute.values) {
    routes.putIfAbsent(
        e.spec.route,
        () => e.roles.firstWhere(AppRoles.mobileRolePriority.contains,
            orElse: () => AppRoles.superadmin));
  }

  for (final body in _bodies.entries) {
    group(body.key, () {
      for (final r in routes.entries) {
        testWidgets(r.key, (tester) async {
          tester.view.physicalSize = const Size(1080, 2280);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await http.runWithClient(() async {
            final page = AppRouter.resolve(r.key, r.value);
            expect(page, isNotNull, reason: '${r.value} ${r.key}');
            await tester.pumpWidget(MaterialApp(
                theme: buildTheme(Brightness.light),
                darkTheme: buildTheme(Brightness.dark),
                themeMode:
                    r.key.length.isEven ? ThemeMode.light : ThemeMode.dark,
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: const TextScaler.linear(1.3)),
                    child: child!),
                home: page!(r.value, const {})));
            for (var i = 0; i < 6; i++) {
              await tester.pump(const Duration(milliseconds: 300));
            }
            // Chat keeps the shared connection open after leaving the page.
            RealtimeHub.instance.disconnect();
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 60));
          }, () => MockClient((q) async => body.value(q)));
        });
      }
    });
  }
}
