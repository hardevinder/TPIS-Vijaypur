import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/role_manager.dart';
import '../constants/constants.dart';
import '../core/design/theme.dart';
import '../core/design/components.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/session/session_controller.dart';
import '../core/session/session_vault.dart';
import '../core/util/json.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final login = _login.text.trim();
    final password = _password.text.trim();
    if (login.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = J.map(await Api.post('/users/login', {
        'login': login,
        'password': password,
        'device': Platform.isAndroid ? 'Android' : 'iOS',
      }));
      if (data['success'] != true || data['token'] == null) {
        throw ApiException(
            J.str(data, 'message|error') ?? 'Invalid credentials.');
      }
      final user = J.map(data['user']);
      final roles = AppRoles.extractRoles(data, user);
      final supported = AppRoles.supportedFrom(roles);
      if (supported.isEmpty) {
        throw const ApiException(
            'Your role is not available in this app. Please use the web portal.');
      }
      final role = supported.length == 1
          ? supported.first
          : await _chooseRole(supported);
      if (role == null) return;
      await _store(data, user, roles, role, login);
      await SessionController.instance.begin();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
    } on ApiException catch (e) {
      _fail(e.status == 401 || e.status == 400
          ? (e.message.startsWith('Your session')
              ? 'Wrong username or password.'
              : e.message)
          : e.message);
    } catch (_) {
      _fail('Sign in did not work. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<String?> _chooseRole(List<String> roles) => showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Continue as'),
          children: [
            for (final r in roles)
              ListTile(
                  leading: Icon(AppRoles.icon(r)),
                  title: Text(AppRoles.label(r)),
                  onTap: () => Navigator.pop(c, r)),
          ],
        ),
      );

  /// Replaces the previous user's data. The preference names are read by many
  /// screens, so they stay as they were; the token goes to secure storage.
  Future<void> _store(Json data, Json user, List<String> roles, String role,
      String login) async {
    await ApiService.clearLocalSession();
    await SessionVault.save('${data['token']}');
    final p = await SharedPreferences.getInstance();
    Future<void> put(String key, String? value) async {
      if (value != null && value.trim().isNotEmpty) {
        await p.setString(key, value.trim());
      }
    }

    await put('username', J.str(user, 'username') ?? login);
    await put('userId', J.str(user, 'id'));
    await put('name', J.str(user, 'name'));
    await put('email', J.str(user, 'email'));
    await put('currentUser', jsonEncode(user));
    await put('roles', jsonEncode(roles));
    await put('activeRole', role);
    await put('selectedRole', role);
    await put('employeeId', J.str(user, 'employeeId|employee_id'));
    await put('teacherId', J.str(user, 'teacherId|teacher_id'));

    final family = data['family'];
    if (family is Map) await put('family', jsonEncode(family));
    if (family is Map || role == AppRoles.student) {
      final admission = J.str({
            'f': family,
            'u': user
          }, 'f.student.admission_number|f.student.admissionNumber|u.admission_number|u.admissionNumber|u.username') ??
          login;
      await put('activeStudentAdmission', admission);
      await put('selectedStudentAdmissionNumber', admission);
      await put('admissionNumber', admission);
      await put(
          'studentId',
          J.str({
            'f': family,
            'u': user
          }, 'f.student.id|f.student.student_id|u.studentId|u.student_id|u.Student_ID'));
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBars(Brightness.dark),
        child: Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(gradient: roleGradient('')),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Space.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(children: [
                      Image.asset(Brand.logo,
                          width: 104, height: 104, excludeFromSemantics: true),
                      const SizedBox(height: Space.l),
                      Text(Constants.appName,
                          style: context.text.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                      const Text(Brand.school,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white)),
                      const Text(Brand.motto,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Brand.goldSoft)),
                      const SizedBox(height: Space.xl),
                      TCard(
                        padding: const EdgeInsets.all(Space.xl),
                        child: AutofillGroup(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                    controller: _login,
                                    autofillHints: const [
                                      AutofillHints.username
                                    ],
                                    autocorrect: false,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                        labelText:
                                            'Username or admission number',
                                        prefixIcon:
                                            Icon(Icons.person_rounded))),
                                const SizedBox(height: Space.l),
                                TextField(
                                    controller: _password,
                                    autofillHints: const [
                                      AutofillHints.password
                                    ],
                                    obscureText: _hidden,
                                    enableSuggestions: false,
                                    autocorrect: false,
                                    onSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                        labelText: 'Password',
                                        prefixIcon:
                                            const Icon(Icons.lock_rounded),
                                        suffixIcon: IconButton(
                                            tooltip: _hidden
                                                ? 'Show password'
                                                : 'Hide password',
                                            icon: Icon(_hidden
                                                ? Icons.visibility_rounded
                                                : Icons.visibility_off_rounded),
                                            onPressed: () => setState(
                                                () => _hidden = !_hidden)))),
                                if (_error != null)
                                  Semantics(
                                    liveRegion: true,
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.only(top: Space.m),
                                      child: Text(_error!,
                                          style: TextStyle(
                                              color: context.tpis.danger)),
                                    ),
                                  ),
                                const SizedBox(height: Space.xl),
                                FilledButton(
                                    onPressed: _busy ? null : _submit,
                                    child: _busy
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2))
                                        : const Text('Sign in')),
                                const SizedBox(height: Space.m),
                                Text(
                                    'Forgot your password? Ask the school office to reset it.',
                                    textAlign: TextAlign.center,
                                    style: context.text.bodySmall?.copyWith(
                                        color: context.tpis.textSoft)),
                              ]),
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      const Text(Brand.poweredBy,
                          style: TextStyle(color: Colors.white70)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
