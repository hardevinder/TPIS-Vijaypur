import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:studentapp_new/constants/constants.dart';
import 'package:studentapp_new/core/network/app_http_client.dart';
import 'package:studentapp_new/core/network/load_failures.dart';
import 'package:studentapp_new/core/network/offline_cache.dart';
import 'package:studentapp_new/core/session/branch_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Uri api(String p) => Uri.parse('${Constants.apiBase}$p');
  const auth = {'Authorization': 'Bearer abc'};
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tpis_cache_test');
    OfflineCache.debugDirectory = dir;
    BranchStore.debugSetHeader('4');
  });
  tearDown(() {
    BranchStore.debugSetHeader(null);
    OfflineCache.showingSaved.value = null;
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('adds the branch to API calls and to nothing else', () async {
    final seen = <http.Request>[];
    final c = AppHttpClient(MockClient((r) async {
      seen.add(r);
      return http.Response('{}', 200);
    }));
    await c.get(api('/students'), headers: auth);
    await c.get(api('/branches/my'), headers: auth);
    await c.get(Uri.parse('https://example.com/x'));
    expect(seen[0].headers['X-Branch-Id'], '4');
    expect(seen[1].headers.containsKey('X-Branch-Id'), isFalse);
    expect(seen[2].headers.containsKey('X-Branch-Id'), isFalse);
    expect(seen[2].headers.containsKey('X-Client-Platform'), isFalse);
  });

  test('a failed POST is sent exactly once', () async {
    var calls = 0;
    final c = AppHttpClient(MockClient((_) async {
      calls++;
      throw const SocketException('lost');
    }));
    await expectLater(
        c.post(api('/transactions/bulk'), headers: auth, body: '{}'),
        throwsA(isA<SocketException>()));
    expect(calls, 1);
  });

  test('401 ends the session only for signed-in and unscoped calls', () async {
    var ended = 0;
    final sub = SessionEvents.expired.listen((_) => ended++);
    final c = AppHttpClient(MockClient((_) async => http.Response('', 401)));
    await c.post(api('/users/login'));
    await c.get(api('/x'),
        headers: {...auth, AppHttpClient.scopedTokenHeader: '1'});
    await Future<void>.delayed(Duration.zero);
    expect(ended, 0);
    await c.get(api('/x'), headers: auth);
    await Future<void>.delayed(Duration.zero);
    expect(ended, 1);
    await sub.cancel();
  });

  test('failed reads are reported until they succeed', () async {
    LoadFailures.clear();
    Future<void> get(String path, int status) =>
        AppHttpClient(MockClient((_) async => http.Response('{}', status)))
            .get(api(path), headers: auth);
    await get('/a', 403);
    expect(LoadFailures.any.value, isFalse);
    await get('/a', 502);
    await get('/b', 200);
    expect(LoadFailures.any.value, isTrue);
    await get('/a', 200);
    expect(LoadFailures.any.value, isFalse);
  });

  group('offline', () {
    Future<http.Response> online(String path, Map<String, String> headers) =>
        AppHttpClient(MockClient(
                (_) async => http.Response(jsonEncode({'v': path}), 200)))
            .get(api(path), headers: headers);
    AppHttpClient offline() => AppHttpClient(
        MockClient((_) async => throw const SocketException('offline')));

    test('shows a saved timetable to the same user and branch', () async {
      await online('/periods', auth);
      final r = await offline().get(api('/periods'), headers: auth);
      expect(jsonDecode(r.body)['v'], '/periods');
      expect(OfflineCache.showingSaved.value, isNotNull);

      await expectLater(
          offline().get(api('/periods'),
              headers: const {'Authorization': 'Bearer other'}),
          throwsA(isA<SocketException>()));
      BranchStore.debugSetHeader('5');
      await expectLater(offline().get(api('/periods'), headers: auth),
          throwsA(isA<SocketException>()));
    });

    test('never saves fees, results, health, chat or profile data', () async {
      for (final p in const [
        '/transactions', '/StudentsApp/feeDetails', '/api/school-chat/threads',
        '/student-health/me', '/report-card/1', '/students/1', '/employees' //
      ]) {
        await online(p, auth);
        expect(OfflineCache.covers('GET', api(p)), isFalse, reason: p);
      }
      expect(OfflineCache.covers('POST', api('/periods')), isFalse);
      expect(dir.listSync(), isEmpty);
    });

    test('saved data stands in while the school server is down', () async {
      await online('/periods', auth);
      final r =
          await AppHttpClient(MockClient((_) async => http.Response('no', 503)))
              .get(api('/periods'), headers: auth);
      expect(jsonDecode(r.body)['v'], '/periods');
      expect(OfflineCache.showingSaved.value, isNotNull);
    });

    test('a server error is not hidden behind saved data', () async {
      await online('/periods', auth);
      final r =
          await AppHttpClient(MockClient((_) async => http.Response('no', 500)))
              .get(api('/periods'), headers: auth);
      expect(r.statusCode, 500);
    });
  });
}
