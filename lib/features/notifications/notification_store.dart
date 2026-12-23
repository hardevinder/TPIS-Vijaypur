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
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    items = decode(p.getStringList(key));
    notifyListeners();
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

  Future<void> add(AppNotification n) async {
    await load();
    if (items.any((e) => e.id == n.id)) return;
    items.insert(0, n);
    if (items.length > maxItems) items.length = maxItems;
    await _save();
  }

  Future<void> markRead(AppNotification n, [bool read = true]) async {
    n.read = read;
    await _save();
  }

  Future<void> markAllRead() async {
    for (final n in items) {
      n.read = true;
    }
    await _save();
  }

  Future<void> remove(AppNotification n) async {
    items.remove(n);
    await _save();
  }

  Future<void> removeAll() async {
    items.clear();
    await _save();
  }

  void forget() {
    items = [];
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, [for (final n in items) jsonEncode(n.toJson())]);
  }
}
