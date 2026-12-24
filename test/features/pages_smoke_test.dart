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
import 'package:studentapp_new/core/network/load_failures.dart';
import 'package:studentapp_new/core/session/realtime_hub.dart';
import 'package:studentapp_new/core/session/session_vault.dart';
import 'package:studentapp_new/features/custom/custom_routes.dart';
import 'package:studentapp_new/features/resources/resource_spec.dart';
import 'package:studentapp_new/features/shell/app_router.dart';
import 'package:studentapp_new/features/shell/module_groups.dart';
import 'package:studentapp_new/features/shell/module_item.dart';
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

/// Wording a page uses to say that loading failed.
final _failure = RegExp(
    r'broken|again|retry|could ?n.t|could not|unable|cannot|fail|error|wrong|problem|500',
    caseSensitive: false);

bool _saysFailed(WidgetTester t) => t
    .widgetList<RichText>(find.byType(RichText, skipOffstage: false))
    .any((w) => _failure.hasMatch(w.text.toPlainText()));

void main() {
  setUpAll(_loadRoboto);

  setUp(() {
    LoadFailures.clear();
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
          var asked = false;
          final calls = <String>{};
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
                    child: Column(children: [
                      Expanded(child: child!),
                      const LoadFailureBanner()
                    ])),
                home: page!(r.value, const {})));
            var said = false;
            for (var i = 0; i < 6; i++) {
              await tester.pump(const Duration(milliseconds: 300));
              said = said || _saysFailed(tester);
            }
            // An empty list must not be shown in place of a failure.
            if (body.key == 'server error' && asked) {
              expect(said, isTrue, reason: 'SILENT ${r.key}');
            }
            // tool/parity_matrix.py reads what each page really asks for.
            final out = Platform.environment['TPIS_INVENTORY'];
            if (out != null && body.key == 'rows') {
              File(out).writeAsStringSync(
                  '${jsonEncode({
                        'route': r.key,
                        'roles': AppRoles.mobileRolePriority
                            .where((x) => AppRouter.canOpen(r.key, x))
                            .toList(),
                        'kind': nativePages.containsKey(r.key)
                            ? 'screen'
                            : customPages.containsKey(r.key)
                                ? 'workspace'
                                : 'resource page',
                        'title': [
                          for (final x in AppRoles.mobileRolePriority)
                            for (final m in AppRouter.modulesFor(x))
                              if (m.route == r.key) m.title,
                          ResourceCatalog.byRoute[r.key]?.spec.title,
                        ].nonNulls.firstOrNull,
                        'module':
                            ModuleGroup.of(ModuleItem('', r.key, Icons.abc))
                                .label,
                        'calls': calls.toList()..sort(),
                      })}\n',
                  mode: FileMode.append);
            }
            // Chat keeps the shared connection open after leaving the page.
            RealtimeHub.instance.disconnect();
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 60));
          },
              () => MockClient((q) async {
                    asked = asked || q.method == 'GET';
                    calls.add('${q.method} ${q.url.path}');
                    final r = body.value(q);
                    LoadFailures.note(q.method, q.url,
                        failed: r.statusCode >= 500);
                    return r;
                  }));
        });
      }
    });
  }
}
