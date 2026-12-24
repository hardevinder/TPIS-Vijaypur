import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studentapp_new/core/session/branch_store.dart';
import 'package:studentapp_new/core/session/permission_store.dart';
import 'package:studentapp_new/core/session/session_vault.dart';
import 'package:studentapp_new/features/notifications/notification_routing.dart';
import 'package:studentapp_new/features/security/app_lock.dart';
import 'package:studentapp_new/features/shell/app_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('branch', () {
    String? pick(String? stored, {int? def, bool all = false}) =>
        BranchStore.choose(
            stored: stored, ids: const [1, 2], defaultId: def, allowAll: all);
    test('keeps a valid choice and drops one that was withdrawn', () {
      expect(pick('2'), '2');
      expect(pick('9', def: 1), '1');
      expect(pick('9'), '1');
    });
    test('"all" only where the server allows it', () {
      expect(pick('all'), '1');
      expect(pick('all', all: true), 'all');
    });
  });

  group('permissions', () {
    final store = PermissionStore.instance;
    tearDown(() => store.apply(const {}));
    test('enforced modules follow the server', () {
      store.apply({
        'ready': true,
        'enforcement': true,
        'managedModules': ['diaries'],
        'modules': {
          'diaries': ['view']
        }
      });
      expect(store.can('diaries'), isTrue);
      expect(store.can('diaries', 'delete'), isFalse);
      expect(store.can('unmanaged', 'delete'), isTrue);
    });
    test('a malformed answer does not crash', () {
      store.apply('oops');
      store.apply({'ready': true, 'enforcement': true, 'modules': 5});
      expect(store.isEnforced, isTrue);
    });
  });

  test('app lock waits for the grace period', () {
    SessionVault.debugSetToken('t');
    AppLock.enabled = true;
    addTearDown(() => AppLock.enabled = false);
    AppLock.left();
    expect(AppLock.shouldLockOnReturn(), isFalse);
    AppLock.left();
    expect(
        AppLock.shouldLockOnReturn(
            DateTime.now().add(const Duration(minutes: 2))),
        isTrue);
    // Not signed in: the login screen is not locked.
    SessionVault.debugSetToken(null);
    AppLock.left();
    expect(
        AppLock.shouldLockOnReturn(
            DateTime.now().add(const Duration(minutes: 2))),
        isFalse);
  });

  group('notifications open the right page', () {
    void check(Map data, String student, String staff) {
      final s = routeForNotification(data, isStudent: true);
      final t = routeForNotification(data, isStudent: false);
      expect(s?.route, student, reason: '$data');
      expect(t?.route, staff, reason: '$data');
      expect(AppRouter.canOpen(student, 'student'), isTrue, reason: student);
      expect(AppRouter.canOpen(staff, 'teacher'), isTrue, reason: staff);
    }

    test('chat, diary and circular', () {
      check({'type': 'school_chat_message', 'threadId': '4'}, '/school-chat',
          '/school-chat');
      check({'type': 'diary', 'diaryId': 3}, '/diaries', '/teacher/diary');
      check({'type': 'circular'}, '/circulars', '/combined-circulars');
    });
    test('unknown and empty payloads are harmless', () {
      expect(() => routeForNotification({}, isStudent: true), returnsNormally);
      expect(
          () => routeForNotification({'type': null, 'x': 1}, isStudent: false),
          returnsNormally);
    });
  });
}
