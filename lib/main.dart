import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:oktoast/oktoast.dart';
import 'package:quick_actions/quick_actions.dart';

import 'app_keys.dart';
import 'constants/constants.dart';
import 'core/design/components.dart';
import 'core/design/theme.dart';
import 'core/network/app_http_client.dart';
import 'core/network/offline_cache.dart';
import 'core/session/realtime_hub.dart';
import 'core/session/session_controller.dart';
import 'core/session/session_vault.dart';
import 'core/util/json.dart';
import 'features/security/app_lock.dart';
import 'features/shell/app_router.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';

export 'app_keys.dart';

/// Everything runs in one zone so that each `http.get`, `http.post` and
/// multipart upload in the app uses [AppHttpClient].
///
/// Release builds write nothing to the device log.
void main() {
  if (kReleaseMode) debugPrint = (_, {wrapWidth}) {};
  runZoned(() => http.runWithClient(_start, AppHttpClient.new),
      zoneSpecification: ZoneSpecification(
          print: (_, parent, zone, line) =>
              kReleaseMode ? null : parent.print(zone, line)));
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Local start-up work only; nothing here waits for the network.
  await Future.wait([
    _initFirebase(),
    SessionVault.init(),
    ThemeController.instance.load(),
    AppLock.load(),
    OfflineCache.init(),
  ]);
  await SessionController.instance.begin();
  WidgetsBinding.instance.addObserver(_DeepLinks());

  final session = SessionController.instance;
  final needsRole = session.isSignedIn &&
      !session.supportedRoles.contains(session.role) &&
      session.supportedRoles.length > 1;
  runApp(StudentApp(
      initialRoute: !session.isSignedIn
          ? '/login'
          : needsRole
              ? '/choose-role'
              : '/home'));

  RealtimeHub.instance.bindPermissions(() => session.userId);
  SessionEvents.expired.listen((_) => _sessionExpired());
  const QuickActions()
      .initialize((type) => navigatorKey.currentState?.pushNamed(type));
  unawaited(NotificationService.start());
}

Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase initialisation failed: ${e.runtimeType}');
  }
}

bool _expiring = false;

Future<void> _sessionExpired() async {
  if (_expiring || !SessionVault.isSignedIn) return;
  _expiring = true;
  try {
    await SessionController.instance.signOut(remote: false);
    navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
    final context = navigatorKey.currentContext;
    if (context != null && context.mounted) {
      toast(context, 'Your session has ended. Please sign in again.');
    }
  } finally {
    _expiring = false;
  }
}

/// Opens `pathseekers://…` links that arrive while the app is running.
/// Flutter's own handler would drop the first path segment.
class _DeepLinks with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    if (info.uri.scheme != 'pathseekers') return false;
    navigatorKey.currentState?.pushNamed('${info.uri}');
    return true;
  }
}

class StudentApp extends StatelessWidget {
  final String initialRoute;
  const StudentApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) => OKToast(
        child: ValueListenableBuilder(
          valueListenable: ThemeController.instance,
          builder: (context, mode, _) => MaterialApp(
            title: Constants.appName,
            navigatorKey: navigatorKey,
            navigatorObservers: [RouteNameObserver()],
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: mode,
            initialRoute: initialRoute,
            onGenerateRoute: AppRouter.onGenerate,
            onGenerateInitialRoutes: _initialRoutes,
            builder: (context, child) => AppLockGate(
                child: Column(children: [
              Expanded(child: child ?? const SizedBox.shrink()),
              const _SavedDataBanner(),
            ])),
          ),
        ),
      );

  /// A link that starts the app opens on top of Home, so Back works.
  static List<Route<dynamic>> _initialRoutes(String name) {
    final (path, _) = AppRouter.parse(name);
    const plain = {'/', '/home', '/login', '/choose-role'};
    return [
      if (!plain.contains(path) && SessionVault.isSignedIn)
        AppRouter.onGenerate(const RouteSettings(name: '/home')),
      AppRouter.onGenerate(RouteSettings(name: name)),
    ];
  }
}

class _SavedDataBanner extends StatelessWidget {
  const _SavedDataBanner();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: OfflineCache.showingSaved,
        builder: (context, at, _) => at == null
            ? const SizedBox.shrink()
            : Material(
                color: const Color(0xFF7A4B00),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: Text(
                          'No connection. Showing data saved ${J.dayTime(at)}.',
                          style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                ),
              ),
      );
}
