import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/role_manager.dart';
import '../../services/api_service.dart';
import '../network/api.dart';
import '../network/app_http_client.dart';
import 'branch_store.dart';
import 'permission_store.dart';
import 'realtime_hub.dart';
import 'session_vault.dart';

/// Signed-in state shared by the whole app: profile, active role, branch and
/// permissions. Listeners rebuild on role or profile changes.
class SessionController extends ChangeNotifier {
  SessionController._();
  static final instance = SessionController._();

  String userId = '';
  String username = '';
  String name = '';
  String email = '';
  String role = '';
  List<String> roles = const [];
  bool _ending = false;

  bool get isSignedIn => SessionVault.isSignedIn;
  List<String> get supportedRoles => AppRoles.supportedFrom(roles);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    userId = p.getString('userId') ?? '';
    username = p.getString('username') ?? '';
    name = p.getString('name') ?? username;
    email = p.getString('email') ?? '';
    role = AppRoles.normalize(p.getString('activeRole'));
    roles = AppRoles.decodeStoredRoles(p.getString('roles'));
    notifyListeners();
  }

  /// After sign-in, and on start-up when a session exists.
  Future<void> begin() async {
    await load();
    if (!isSignedIn) return;
    await BranchStore.instance.restore();
    await PermissionStore.instance.restore(userId);
    unawaited(refreshAccess());
    RealtimeHub.instance.connect();
  }

  Future<void> refreshAccess() async {
    if (!isSignedIn) return;
    await BranchStore.instance.load();
    await PermissionStore.instance.refresh(userId);
  }

  Future<void> switchRole(String next) async {
    final normalized = AppRoles.normalize(next);
    if (!supportedRoles.contains(normalized)) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('activeRole', normalized);
    await p.setString('selectedRole', normalized);
    role = normalized;
    notifyListeners();
  }

  /// Asks the server whether the token is really refused. The server also
  /// answers 401 for a wrong current password and for faults of its own, and
  /// neither may sign the user out. No clear answer counts as "not refused".
  Future<bool> isRejected() async {
    if (!isSignedIn) return false;
    try {
      await Api.send('GET', '/rbac/me',
          extraHeaders: const {AppHttpClient.scopedTokenHeader: '1'});
      return false;
    } on ApiException catch (e) {
      return e.status == 401;
    } catch (_) {
      return false;
    }
  }

  /// Ends the session on the server and on this device. [remote] is false when
  /// the server already rejected the token.
  Future<void> signOut({bool remote = true}) async {
    if (_ending) return;
    _ending = true;
    try {
      if (remote && isSignedIn) {
        try {
          await Api.post('/users/logout').timeout(const Duration(seconds: 6));
        } catch (_) {
          // Offline sign-out still clears this device.
        }
      }
      RealtimeHub.instance.disconnect();
      // Invalidates the push token so this device stops receiving the previous
      // user's notifications even if the server keeps the old value.
      try {
        await FirebaseMessaging.instance
            .deleteToken()
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
      await ApiService.clearLocalSession();
      await load();
    } finally {
      _ending = false;
    }
  }
}
