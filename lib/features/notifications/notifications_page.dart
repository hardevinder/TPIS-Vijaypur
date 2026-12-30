import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/util/json.dart';
import '../../services/notification_service.dart';
import 'notification_routing.dart';
import 'notification_store.dart';

const _icons = {
  NotificationCategory.academics: Icons.menu_book_rounded,
  NotificationCategory.examinations: Icons.fact_check_rounded,
  NotificationCategory.attendance: Icons.event_available_rounded,
  NotificationCategory.fees: Icons.currency_rupee_rounded,
  NotificationCategory.transport: Icons.directions_bus_rounded,
  NotificationCategory.communication: Icons.campaign_rounded,
  NotificationCategory.health: Icons.health_and_safety_rounded,
  NotificationCategory.approvals: Icons.inbox_rounded,
  NotificationCategory.documents: Icons.description_rounded,
  NotificationCategory.general: Icons.notifications_rounded,
};

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with WidgetsBindingObserver {
  final _store = NotificationStore.instance;
  NotificationCategory? _category;
  bool _unreadOnly = false;
  String _q = '';
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    await _store.load();
    try {
      final ok = await NotificationService.isAllowed();
      if (mounted) setState(() => _allowed = ok);
    } catch (_) {}
  }

  static String _day(DateTime d) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(d.year, d.month, d.day))
        .inDays;
    return switch (days) { 0 => 'Today', 1 => 'Yesterday', _ => J.day(d) };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final q = _q.toLowerCase();
        final shown = [
          for (final n in _store.items)
            if ((_category == null || n.category == _category) &&
                (!_unreadOnly || !n.read) &&
                (q.isEmpty || '${n.title} ${n.body}'.toLowerCase().contains(q)))
              n
        ];
        final present = {for (final n in _store.items) n.category};
        return Scaffold(
          appBar: AppBar(title: const Text('Notifications'), actions: [
            PopupMenuButton<VoidCallback>(
                tooltip: 'Notification options',
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                      PopupMenuItem(
                          value: _store.markAllRead,
                          enabled: _store.unread > 0,
                          child: const Text('Mark all as read')),
                      PopupMenuItem(
                          value: () async {
                            if (await confirm(context,
                                title: 'Clear notification history?',
                                message:
                                    'This removes the list from this device only.',
                                action: 'Clear',
                                destructive: true)) {
                              await _store.removeAll();
                            }
                          },
                          enabled: _store.items.isNotEmpty,
                          child: const Text('Clear history')),
                    ]),
          ]),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(Space.gutter),
              children: [
                Readable(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_allowed)
                          const TCard(
                              onTap: NotificationService.allowOrOpenSettings,
                              child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading:
                                      Icon(Icons.notifications_off_rounded),
                                  title: Text('Notifications are off'),
                                  subtitle: Text(
                                      'Tap to allow school updates on this phone.'))),
                        if (_store.items.length > 5)
                          TextField(
                              decoration: const InputDecoration(
                                  hintText: 'Search notifications',
                                  prefixIcon: Icon(Icons.search_rounded)),
                              onChanged: (v) => setState(() => _q = v)),
                        if (_store.items.isNotEmpty)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(vertical: Space.m),
                            child: Row(children: [
                              FilterChip(
                                  label: Text('Unread (${_store.unread})'),
                                  selected: _unreadOnly,
                                  onSelected: (v) =>
                                      setState(() => _unreadOnly = v)),
                              for (final c in NotificationCategory.values)
                                if (present.contains(c))
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(left: Space.s),
                                    child: FilterChip(
                                        label: Text(c.label),
                                        selected: _category == c,
                                        onSelected: (v) => setState(
                                            () => _category = v ? c : null)),
                                  ),
                            ]),
                          ),
                        if (shown.isEmpty)
                          EmptyState(
                              icon: Icons.notifications_none_rounded,
                              title: _store.items.isEmpty
                                  ? 'No notifications yet'
                                  : 'Nothing matches',
                              message: _store.items.isEmpty
                                  ? 'School updates received on this device appear here.'
                                  : null),
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i == 0 ||
                              _day(shown[i].at) != _day(shown[i - 1].at))
                            SectionTitle(_day(shown[i].at)),
                          _tile(shown[i]),
                        ],
                      ]),
                ),
              ],
            ),
          ),
        );
      });

  /// Notices without a page of their own; the list cuts long text off.
  void _showFull(AppNotification n) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (c) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xxl),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(n.title, style: c.text.titleLarge),
                const SizedBox(height: Space.xs),
                Text('${n.category.label} · ${J.dayTime(n.at)}',
                    style: c.text.bodySmall?.copyWith(color: c.tpis.textSoft)),
                const SizedBox(height: Space.l),
                SelectableText(n.body, style: c.text.bodyLarge),
              ]),
        ),
      );

  Widget _tile(AppNotification n) => Dismissible(
        key: ValueKey(n.id),
        onDismissed: (_) => _store.remove(n),
        child: Semantics(
          label: n.read ? null : 'Unread',
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
            leading: IconBadge(_icons[n.category]!, size: 40),
            title: Text(n.title,
                style: TextStyle(
                    fontWeight: n.read ? FontWeight.w400 : FontWeight.w700)),
            subtitle: Text(
                '${n.body}\n${n.category.label} · ${TimeOfDay.fromDateTime(n.at).format(context)}',
                maxLines: 4,
                overflow: TextOverflow.ellipsis),
            trailing: n.read
                ? null
                : Icon(Icons.circle, size: 10, color: context.scheme.primary),
            onLongPress: () => _store.markRead(n, !n.read),
            onTap: () {
              _store.markRead(n);
              if (routeForNotification(n.data, isStudent: true) != null ||
                  paymentLinkFrom(n.data) != null) {
                NotificationService.open(n.data);
              } else {
                _showFull(n);
              }
            },
          ),
        ),
      );
}
