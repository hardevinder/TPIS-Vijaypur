import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/role_manager.dart';
import '../../core/design/components.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/session/branch_store.dart';
import '../../core/session/session_controller.dart';
import '../custom/flow.dart';
import '../resources/resource_spec.dart';
import '../security/app_lock.dart';
import '../shell/switchers.dart';

Future<void> signOutFlow(BuildContext context,
    {bool everywhere = false}) async {
  final nav = Navigator.of(context);
  final yes = await confirm(context,
      title: everywhere ? 'Sign out on all devices?' : 'Sign out?',
      message: everywhere
          ? 'Every phone and browser using your account will be signed out.'
          : 'You will stop receiving notifications on this device.',
      action: 'Sign out',
      destructive: true);
  if (!yes) return;
  if (everywhere) {
    try {
      await Api.post('/users/logout-all');
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e), error: true);
      return;
    }
  }
  await SessionController.instance.signOut(remote: !everywhere);
  nav.pushNamedAndRemoveUntil('/login', (_) => false);
}

/// Roles the server lets change their own record (PUT /users/edit-profile).
const _mayEdit = {
  AppRoles.student,
  AppRoles.teacher,
  AppRoles.coordinator,
  AppRoles.admin,
  AppRoles.superadmin,
  AppRoles.hr,
  AppRoles.accounts,
  AppRoles.transport,
  AppRoles.driver,
};

Future<void> editProfile(BuildContext context) async {
  final s = SessionController.instance;
  final saved = await openForm(context, title: 'Edit Profile', fields: [
    textField('name', 'Name', required: true),
    textField('email', 'E-mail', kind: RKind.email),
    textField('profilePhoto', 'New photo (optional)',
        kind: RKind.file(RAccept.image)),
  ], initial: {
    'name': s.name,
    'email': s.email
  }, onSubmit: (v, files) async {
    final name = '${v['name']}'.trim(), email = '${v['email'] ?? ''}'.trim();
    await Api.send('PUT', '/users/edit-profile', body: {
      'name': name,
      if (email.isNotEmpty) 'email': email,
    }, files: [
      for (final f in files.values) ApiFile('profilePhoto', f.name, f.bytes)
    ]);
    final p = await SharedPreferences.getInstance();
    await p.setString('name', name);
    if (email.isNotEmpty) await p.setString('email', email);
    await s.load();
  });
  if (saved && context.mounted) toast(context, 'Profile updated');
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(
            [SessionController.instance, BranchStore.instance]),
        builder: (context, _) {
          final s = SessionController.instance;
          final b = BranchStore.instance;
          void go(String r) => Navigator.pushNamed(context, r);
          return Scaffold(
            appBar: AppBar(title: const Text('Profile')),
            body: ListView(
              padding: const EdgeInsets.all(Space.gutter),
              children: [
                Readable(
                  child: Column(children: [
                    TCard(
                      child: Row(children: [
                        Monogram(s.name, size: 60),
                        const SizedBox(width: Space.l),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.name, style: context.text.titleLarge),
                                Text(s.username),
                                if (s.email.isNotEmpty) Text(s.email),
                                const SizedBox(height: Space.s),
                                StatusPill(AppRoles.label(s.role),
                                    tone: Tone.info),
                              ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: Space.m),
                    TCard(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        if (s.supportedRoles.length > 1)
                          _Item(Icons.switch_account_rounded, 'Switch role',
                              () => showRoleSwitcher(context),
                              subtitle:
                                  '${s.supportedRoles.length} roles available'),
                        if (b.canSwitch)
                          _Item(Icons.apartment_rounded, 'Switch branch',
                              () => showBranchSwitcher(context),
                              subtitle: b.activeName),
                        if (_mayEdit.contains(s.role))
                          _Item(Icons.edit_rounded, 'Edit profile',
                              () => editProfile(context)),
                        _Item(Icons.settings_rounded, 'Settings',
                            () => go('/settings')),
                        _Item(Icons.key_rounded, 'Change password',
                            () => go('/change-password')),
                        _Item(Icons.contact_support_rounded, 'Help & support',
                            () => go('/support')),
                      ]),
                    ),
                    const SizedBox(height: Space.m),
                    TCard(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        _Item(Icons.logout_rounded, 'Sign out',
                            () => signOutFlow(context)),
                        _Item(Icons.devices_rounded, 'Sign out on all devices',
                            () => signOutFlow(context, everywhere: true)),
                      ]),
                    ),
                    const SizedBox(height: Space.xl),
                    Text(Brand.poweredBy,
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                  ]),
                ),
              ],
            ),
          );
        },
      );
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const _Item(this.icon, this.title, this.onTap, {this.subtitle});
  @override
  Widget build(BuildContext context) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap);
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _lockSupported = false;

  @override
  void initState() {
    super.initState();
    AppLock.isSupported().then((v) {
      if (mounted) setState(() => _lockSupported = v);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(
          padding: const EdgeInsets.all(Space.gutter),
          children: [
            Readable(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle('Appearance'),
                    ValueListenableBuilder(
                      valueListenable: ThemeController.instance,
                      builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                                value: ThemeMode.system, label: Text('System')),
                            ButtonSegment(
                                value: ThemeMode.light, label: Text('Light')),
                            ButtonSegment(
                                value: ThemeMode.dark, label: Text('Dark')),
                          ],
                          selected: {
                            mode
                          },
                          onSelectionChanged: (v) =>
                              ThemeController.instance.set(v.first)),
                    ),
                    const SectionTitle('Security'),
                    TCard(
                      padding: EdgeInsets.zero,
                      child: SwitchListTile(
                          title: const Text('App lock'),
                          subtitle: Text(_lockSupported
                              ? 'Ask for fingerprint, face or device PIN when you return to the app.'
                              : 'Set a screen lock on this device to use this.'),
                          value: AppLock.enabled,
                          onChanged: _lockSupported
                              ? (v) async {
                                  await AppLock.setEnabled(v);
                                  if (mounted) setState(() {});
                                }
                              : null),
                    ),
                    const SectionTitle('Notifications'),
                    TCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                          leading: const Icon(Icons.notifications_rounded),
                          title: const Text('Notification history'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () =>
                              Navigator.pushNamed(context, '/notifications')),
                    ),
                  ]),
            ),
          ],
        ),
      );
}
