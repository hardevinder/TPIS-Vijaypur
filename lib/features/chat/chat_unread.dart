import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/network/api.dart';
import '../../core/session/realtime_hub.dart';
import '../../core/session/session_vault.dart';
import '../../core/util/json.dart';

/// Unread School Chat messages, refreshed by the shared realtime connection
/// instead of polling.
class ChatUnread extends ValueNotifier<int> {
  ChatUnread._() : super(0);
  static final instance = ChatUnread._();

  StreamSubscription<HubEvent>? _sub;
  Timer? _debounce;

  void start() {
    _sub ??= RealtimeHub.instance.events.listen((e) {
      if (const {
        'schoolchat:ready',
        'schoolchat:message',
        'schoolchat:thread-updated',
        'schoolchat:seen'
      }.contains(e.name)) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 600), refresh);
      }
    });
    refresh();
  }

  Future<void> refresh() async {
    if (!SessionVault.isSignedIn) {
      value = 0;
      return;
    }
    try {
      final rows = J.rows(await Api.get('/api/school-chat/threads'),
          const ['threads', 'data', 'items']);
      value = rows.fold(
          0,
          (a, t) =>
              a +
              (t['archivedAt'] != null || t['mutedUntil'] != null
                  ? 0
                  : J.integer(t, 'unreadCount|unread_count|unread')));
    } on ApiException {
      // Chat is optional for some roles; leave the badge as it is.
    }
  }
}
