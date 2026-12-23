import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../constants/constants.dart';
import '../util/json.dart';
import 'permission_store.dart';
import 'session_vault.dart';

class HubEvent {
  final String name;
  final Json data;
  const HubEvent(this.name, this.data);
}

/// One authenticated Socket.IO connection for the whole app: School Chat,
/// unread counts and live permission updates share it.
class RealtimeHub {
  RealtimeHub._();
  static final instance = RealtimeHub._();

  static const _forwarded = [
    'schoolchat:ready',
    'schoolchat:message',
    'schoolchat:message-updated',
    'schoolchat:thread-updated',
    'schoolchat:typing',
    'schoolchat:seen',
    'schoolchat:delivered',
    'schoolchat:presence-changed',
    'schoolchat:error',
  ];

  io.Socket? _socket;
  String? _token;
  final _events = StreamController<HubEvent>.broadcast();

  /// False until the server has installed the chat handlers for this socket.
  final ValueNotifier<bool> online = ValueNotifier(false);

  Stream<HubEvent> get events => _events.stream;

  void connect() {
    final token = SessionVault.token;
    if (token == null) return;
    if (_socket != null && _token == token) return;
    disconnect();
    _token = token;
    final s = io.io(Constants.apiBase, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
      'reconnection': true,
      'reconnectionDelay': 1000,
      'reconnectionDelayMax': 15000,
      'auth': {'token': token},
    });
    for (final name in _forwarded) {
      s.on(name, (d) {
        if (name == 'schoolchat:ready') online.value = true;
        _events.add(HubEvent(name, J.map(d)));
      });
    }
    s.on('rbac:permissions-updated', (_) => _permissionsChanged());
    s.on('disconnect', (_) => online.value = false);
    s.on('reconnect', (_) => _permissionsChanged());
    s.connect();
    _socket = s;
  }

  void _permissionsChanged() =>
      _events.add(const HubEvent('rbac:permissions-updated', {}));

  void emit(String event, Json payload) => _socket?.emit(event, payload);

  /// Emits and waits for the server's acknowledgement.
  Future<Json> request(String event, Json payload) {
    final s = _socket;
    if (s == null || !s.connected) {
      return Future.error(StateError('offline'));
    }
    final c = Completer<Json>();
    s.emitWithAck(event, payload, ack: (d) {
      if (!c.isCompleted)
        c.complete(J.map(d is List && d.isNotEmpty ? d.first : d));
    });
    return c.future.timeout(const Duration(seconds: 15));
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _token = null;
    online.value = false;
  }

  /// Keeps permissions current; call once at start-up.
  void bindPermissions(String Function() userId) {
    _events.stream
        .where((e) => e.name == 'rbac:permissions-updated')
        .listen((_) => PermissionStore.instance.refresh(userId()));
  }
}
