import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api.dart';
import '../util/json.dart';
import 'page_modules.g.dart';

/// Effective permissions from `GET /rbac/me`, with the same rules as the web
/// client: the backend always enforces; this only decides what to show.
///
/// It fails open (nothing hidden) when RBAC is not installed or cannot be
/// read, because the server still refuses anything the user may not do.
class PermissionStore extends ChangeNotifier {
  PermissionStore._();
  static final instance = PermissionStore._();
  @visibleForTesting
  PermissionStore.forTest();

  static const _cacheKey = 'tpis.rbac.me';

  bool _enforced = false;
  bool _super = false;
  int version = 0;
  DateTime? _fetchedAt;
  Map<String, Set<String>> _modules = const {};
  Map<String, Set<String>> _withdrawn = const {};
  Map<String, Set<String>> _extra = const {};
  Set<String> _managed = const {};
  Set<String> _legacy = const {};

  bool get isSuperAdmin => _super;
  bool get isEnforced => _enforced && !_super;

  void apply(dynamic json) {
    final m = J.map(json);
    _enforced = m['ready'] == true && m['enforcement'] == true;
    _super = m['isSuperAdmin'] == true;
    version = J.integer(m, 'version');
    _modules = _group(m['modules']);
    _withdrawn = _group(m['withdrawn']);
    _extra = _group(m['extra']);
    _managed = _set(m['managedModules']);
    _legacy = _set(m['legacyPermissions']);
    notifyListeners();
  }

  static Set<String> _set(dynamic v) =>
      v is List ? {for (final e in v) '$e'.toLowerCase()} : const {};
  static Map<String, Set<String>> _group(dynamic v) => v is Map
      ? {for (final e in v.entries) '${e.key}'.toLowerCase(): _set(e.value)}
      : const {};

  Future<void> restore(String userId) async {
    final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw);
      if (j is Map && j['user'] == userId) apply(j['data']);
    } catch (_) {}
  }

  Future<void> refresh(String userId) async {
    try {
      final data = await Api.get('/rbac/me');
      _fetchedAt = DateTime.now();
      apply(data);
      await (await SharedPreferences.getInstance())
          .setString(_cacheKey, jsonEncode({'user': userId, 'data': data}));
    } on ApiException catch (e) {
      if (e.status == 404) apply(const {}); // backend without RBAC
      // Otherwise keep the last known permissions.
    }
  }

  bool get isStale =>
      _fetchedAt == null ||
      DateTime.now().difference(_fetchedAt!) > const Duration(minutes: 5);

  Future<void> clear() async {
    apply(const {});
    _fetchedAt = null;
    await (await SharedPreferences.getInstance()).remove(_cacheKey);
  }

  /// Exact check for an action, e.g. `can('diaries', 'delete')`.
  bool can(String module, [String action = 'view']) {
    if (!isEnforced) return true;
    final m = module.toLowerCase();
    if (!_managed.contains(m)) return true;
    return _modules[m]?.contains(action.toLowerCase()) ?? false;
  }

  bool hasLegacy(String slug) =>
      !isEnforced || _legacy.contains(slug.toLowerCase());

  static String? moduleFor(String route) =>
      pageModules[route.split('?').first.toLowerCase()];

  /// A page is hidden only when its View permission was withdrawn.
  bool canOpen(String route) {
    if (!isEnforced) return true;
    final m = moduleFor(route);
    if (m == null) return true;
    return !(_withdrawn[m]?.contains('view') ?? false) ||
        (_extra[m]?.contains('view') ?? false);
  }

  /// In-page action check for the module behind [route].
  bool canDo(String route, String action) {
    final m = moduleFor(route);
    return m == null || can(m, action);
  }
}
