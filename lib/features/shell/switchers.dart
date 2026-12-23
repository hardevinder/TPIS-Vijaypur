import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/design/tokens.dart';
import '../../core/session/branch_store.dart';
import '../../core/session/session_controller.dart';

Future<void> showRoleSwitcher(BuildContext context) async {
  final s = SessionController.instance;
  final next = await _pick(context, 'Switch role', [
    for (final r in s.supportedRoles)
      (r, AppRoles.label(r), AppRoles.icon(r), r == s.role)
  ]);
  if (next == null || next == s.role) return;
  await s.switchRole(next);
  if (context.mounted) {
    Navigator.of(context).popUntil((r) => r.isFirst);
  }
}

Future<void> showBranchSwitcher(BuildContext context) async {
  final b = BranchStore.instance;
  final next = await _pick(context, 'Switch branch', [
    if (b.allowAll)
      (
        'all',
        'All branches',
        Icons.account_tree_rounded,
        BranchStore.headerValue == 'all'
      ),
    for (final x in b.branches)
      (
        '${x.id}',
        x.name,
        Icons.apartment_rounded,
        BranchStore.headerValue == '${x.id}'
      )
  ]);
  if (next != null) await b.select(next);
}

Future<String?> _pick(BuildContext context, String title,
        List<(String, String, IconData, bool)> items) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: context.text.titleLarge),
            const SizedBox(height: Space.s),
            for (final (value, label, icon, active) in items)
              ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  selected: active,
                  trailing: active ? const Icon(Icons.check_rounded) : null,
                  onTap: () => Navigator.pop(context, value)),
          ]),
        ),
      ),
    );
