import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/tokens.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_vault.dart';

/// Optional lock with fingerprint, face or the device PIN. It protects a
/// signed-in session on this device; it does not replace the password.
class AppLock {
  AppLock._();
  static const _key = 'tpis.app.lock';
  static const grace = Duration(minutes: 1);
  static final _auth = LocalAuthentication();
  static bool enabled = false;

  /// Set while the app itself opened another activity (camera, file picker).
  static DateTime? _leftAt;

  static Future<void> load() async =>
      enabled = (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<bool> isSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
          localizedReason: reason,
          options: const AuthenticationOptions(stickyAuth: true));
    } catch (_) {
      return false;
    }
  }

  /// Turning the lock on or off needs the same proof as unlocking.
  static Future<bool> setEnabled(bool on) async {
    if (!await authenticate(
        on ? 'Confirm to turn on app lock' : 'Confirm to turn off app lock')) {
      return false;
    }
    enabled = on;
    await (await SharedPreferences.getInstance()).setBool(_key, on);
    return true;
  }

  static void left() => _leftAt ??= DateTime.now();

  static bool shouldLockOnReturn([DateTime? now]) {
    final at = _leftAt;
    _leftAt = null;
    return enabled &&
        SessionVault.isSignedIn &&
        at != null &&
        (now ?? DateTime.now()).difference(at) > grace;
  }
}

/// Covers the whole app, including dialogs, while locked.
class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});
  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  late bool _locked = AppLock.enabled && SessionVault.isSignedIn;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_asking) return;
    if (state == AppLifecycleState.paused) AppLock.left();
    if (state == AppLifecycleState.resumed && AppLock.shouldLockOnReturn()) {
      setState(() => _locked = true);
      _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await AppLock.authenticate('Unlock TPIS');
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        // Kept alive but hidden from sight, touch and screen readers.
        Offstage(offstage: _locked, child: widget.child),
        if (_locked)
          Material(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: roleGradient('')),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset(Brand.logo, width: 96, semanticLabel: 'TPIS'),
                  const SizedBox(height: Space.xl),
                  const Text('TPIS is locked',
                      style: TextStyle(color: Colors.white, fontSize: 20)),
                  const SizedBox(height: Space.xl),
                  FilledButton.icon(
                      onPressed: _unlock,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text('Unlock')),
                  TextButton(
                      onPressed: () async {
                        await SessionController.instance.signOut();
                        if (mounted) setState(() => _locked = false);
                      },
                      child: const Text('Sign out instead',
                          style: TextStyle(color: Colors.white))),
                ]),
              ),
            ),
          ),
      ]);
}
