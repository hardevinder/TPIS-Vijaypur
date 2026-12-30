import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_routing.dart';

class AppNotification {
  final String id, title, body;
  final DateTime at;
  final Map<String, dynamic> data;
  bool read;
  AppNotification(
      {required this.id,
      required this.title,
      required this.body,
      required this.at,
      required this.data,
      this.read = false});

  NotificationCategory get category => categoryFor(data);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'at': at.toIso8601String(),
        'data': data,
        'read': read
      };

  static AppNotification? fromJson(dynamic j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['at']}');
    if (at == null) return null;
    return AppNotification(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        body: '${j['body'] ?? ''}',
        at: at,
        data: j['data'] is Map
            ? Map<String, dynamic>.from(j['data'])
            : <String, dynamic>{},
        read: j['read'] == true);
  }
}

/// Notifications received on this device. The backend has no history endpoint,
/// so this list starts empty on a new device and is removed at sign-out.
class NotificationStore extends ChangeNotifier {
  NotificationStore._();
  static final instance = NotificationStore._();
  @visibleForTesting
  NotificationStore.forTest();

  static const key = 'notifications.history.v1';
  static const maxItems = 200;

  List<AppNotification> items = [];
  int get unread => items.where((n) => !n.read).length;

  /// Re-reads storage: the background isolate writes there while the app is
  /// not running.
  Future<void> load() => _change((_) {}, save: false);

  Future<void> _last = Future.value();

  /// Applies [edit] at once for the screen, then again to what is stored,
  /// one change after another. Two messages arriving together, or one that
  /// came in while the app was in the background, are therefore never lost.
  Future<void> _change(void Function(List<AppNotification>) edit,
      {bool save = true}) {
    if (save) {
      edit(items);
      notifyListeners();
    }
    return _last = _last.then((_) async {
      final p = await SharedPreferences.getInstance();
      await p.reload();
      final fresh = decode(p.getStringList(key));
      if (save) {
        edit(fresh);
        await p.setStringList(
            key, [for (final n in fresh) jsonEncode(n.toJson())]);
      }
      items = fresh;
      notifyListeners();
    }).catchError((Object e) {
      debugPrint('Notification history failed: ${e.runtimeType}');
    });
  }

  static List<AppNotification> decode(List<String>? raw) {
    final out = <AppNotification>[];
    for (final s in raw ?? const <String>[]) {
      try {
        final n = AppNotification.fromJson(jsonDecode(s));
        if (n != null) out.add(n);
      } catch (_) {}
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  /// A message already in the list is kept once; opening it marks it as read.
  Future<void> add(AppNotification n) => _change((all) {
        final known = all.where((e) => e.id == n.id).firstOrNull;
        if (known != null) {
          known.read = known.read || n.read;
          return;
        }
        all.insert(0, n);
        if (all.length > maxItems) all.length = maxItems;
      });

  Future<void> markRead(AppNotification n, [bool read = true]) =>
      markReadById(n.id, read);

  Future<void> markReadById(String id, [bool read = true]) => _change((all) {
        for (final n in all) {
          if (n.id == id) n.read = read;
        }
      });

  Future<void> markAllRead() => _change((all) {
        for (final n in all) {
          n.read = true;
        }
      });

  Future<void> remove(AppNotification n) =>
      _change((all) => all.removeWhere((e) => e.id == n.id));

  Future<void> removeAll() => _change((all) => all.clear());

  void forget() {
    items = [];
    notifyListeners();
  }
}
