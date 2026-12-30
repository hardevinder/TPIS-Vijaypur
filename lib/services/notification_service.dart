import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_keys.dart';
import '../auth/role_manager.dart';
import '../core/network/api.dart';
import '../core/session/session_vault.dart';
import '../features/notifications/notification_routing.dart';
import '../features/notifications/notification_store.dart';
import '../features/shell/app_router.dart';
import '../firebase_options.dart';

/// Must be a top-level function: Android runs it in its own isolate when a
/// message arrives while the app is in the background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await NotificationService.record(message);
}

class NotificationService {
  NotificationService._();

  /// Small status-bar icon: the white TPIS shield on transparency. Android
  /// tints it, so the coloured crest must never be used here.
  static const smallIcon = 'ic_notification_tpis';
  static const largeIcon = 'ic_notification_large_tpis';
  static const _tint = Color(0xFF3346A8);

  static const _settings = MethodChannel('tpis/settings');

  /// Added to a notification's payload so that opening it marks it as read.
  static const _idKey = '_notificationId';

  static final _local = FlutterLocalNotificationsPlugin();
  static bool _started = false;

  /// The id must stay the same: the backend sends it as `channelId`.
  static const channel = AndroidNotificationChannel(
    'high_importance_channel',
    'School notifications',
    description: 'Diary, circulars, fees, attendance and other school updates',
    importance: Importance.high,
  );

  /// Sets up channels and listeners. Safe before sign-in; it does not ask for
  /// permission.
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await _local.initialize(
        const InitializationSettings(
            android: AndroidInitializationSettings(smallIcon)),
        onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
      );
      if (Platform.isAndroid) {
        await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      }
      FirebaseMessaging.instance.onTokenRefresh.listen(_register);
      FirebaseMessaging.onMessage.listen((m) async {
        await record(m);
        await _show(m);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_opened);
      final launched = await _local.getNotificationAppLaunchDetails();
      if (launched?.didNotificationLaunchApp ?? false) {
        _openPayload(launched!.notificationResponse?.payload);
      }
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) await _opened(initial);
    } catch (e) {
      debugPrint('Notification setup failed: ${e.runtimeType}');
    }
  }

  /// Asks for permission and registers this device for the signed-in user.
  static Future<void> enableForUser() async {
    if (!SessionVault.isSignedIn) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('Push registration failed: ${e.runtimeType}');
    }
  }

  /// For the "notifications are off" notice. Android shows its permission
  /// question at most twice; after that only the settings page can help.
  static Future<void> allowOrOpenSettings() async {
    await enableForUser();
    if (await isAllowed()) return;
    try {
      await _settings.invokeMethod('openNotificationSettings');
    } catch (e) {
      debugPrint('Settings page unavailable: ${e.runtimeType}');
    }
  }

  static Future<bool> isAllowed() async {
    final s = await FirebaseMessaging.instance.getNotificationSettings();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  static Future<void> _register(String fcmToken) async {
    if (!SessionVault.isSignedIn) return;
    final p = await SharedPreferences.getInstance();
    await p.setBool('fcmTokenSynced', false);
    await Api.post('/api/notifications/register-device', {
      'token': fcmToken,
      'platform': Platform.isAndroid ? 'android' : 'ios',
      'deviceName': 'TPIS ${Platform.isAndroid ? 'Android' : 'iOS'}',
      'systemVersion': Platform.operatingSystemVersion,
    });
    await p.setBool('fcmTokenSynced', true);
  }

  /// The user tapped a notification that Android displayed itself.
  static Future<void> _opened(RemoteMessage m) async {
    await record(m, read: true);
    await open(m.data);
  }

  /// Adds a message to this device's notification history.
  static Future<void> record(RemoteMessage m, {bool read = false}) async {
    final title = m.notification?.title ?? '${m.data['title'] ?? ''}';
    final body = m.notification?.body ?? '${m.data['body'] ?? ''}';
    if (title.isEmpty && body.isEmpty) return;
    await NotificationStore.instance.add(AppNotification(
        id: m.messageId ?? '${DateTime.now().microsecondsSinceEpoch}',
        title: title.isEmpty ? 'TPIS' : title,
        body: body,
        at: m.sentTime ?? DateTime.now(),
        data: m.data,
        read: read));
  }

  static Future<void> _show(RemoteMessage m) async {
    final title = m.notification?.title ?? '${m.data['title'] ?? 'TPIS'}';
    final body = m.notification?.body ?? '${m.data['body'] ?? ''}';
    if (body.isEmpty && m.notification == null) return;
    await _local.show(
      (m.messageId ?? '${m.sentTime}').hashCode & 0x7fffffff,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: smallIcon,
          largeIcon: const DrawableResourceAndroidBitmap(largeIcon),
          color: _tint,
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
      payload: jsonEncode({...m.data, _idKey: m.messageId}),
    );
  }

  static void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final d = jsonDecode(payload);
      if (d is! Map) return;
      final data = Map<String, dynamic>.from(d);
      final id = data.remove(_idKey);
      if (id != null) NotificationStore.instance.markReadById('$id');
      open(data);
    } catch (_) {}
  }

  /// Opens the page a notification is about, or the notification centre when
  /// the current role has no such page.
  static Future<void> open(Map<String, dynamic> data) async {
    final nav = await _navigator();
    if (nav == null || !SessionVault.isSignedIn) return;
    final link = paymentLinkFrom(data);
    if (link != null) {
      await launchUrl(link, mode: LaunchMode.externalApplication);
      return;
    }
    final p = await SharedPreferences.getInstance();
    final role = AppRoles.normalize(p.getString('activeRole'));
    final target =
        routeForNotification(data, isStudent: role == AppRoles.student);
    if (target != null && AppRouter.canOpen(target.route, role)) {
      nav.pushNamed(target.route, arguments: target.args);
    } else {
      nav.pushNamed('/notifications');
    }
  }

  static Future<NavigatorState?> _navigator() async {
    for (var i = 0; i < 50; i++) {
      final n = navigatorKey.currentState;
      if (n != null) return n;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }
}
