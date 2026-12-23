import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api.dart';
import '../util/json.dart';

class Branch {
  final int id;
  final String name;
  final String code;
  const Branch(this.id, this.name, this.code);
}

/// Branch selection, equivalent to the web BranchContext. The server decides
/// which branches a user may see; this only chooses among them.
class BranchStore extends ChangeNotifier {
  BranchStore._();
  static final instance = BranchStore._();

  static const _key = 'tpis.activeBranchId';
  static String? _header;

  /// A branch id, "all", or null (no header is sent).
  static String? get headerValue => _header;

  List<Branch> branches = const [];
  bool allowAll = false;

  bool get canSwitch => branches.length > 1;

  String get activeName {
    if (_header == 'all') return 'All branches';
    for (final b in branches) {
      if ('${b.id}' == _header) return b.name;
    }
    return '';
  }

  Future<void> restore() async {
    _header = (await SharedPreferences.getInstance()).getString(_key);
  }

  Future<void> load() async {
    try {
      final root = await Api.get('/branches');
      final rows = J.rows(root, const ['branches', 'data']);
      branches = [
        for (final r in rows)
          if (J.integer(r, 'id') > 0)
            Branch(J.integer(r, 'id'), J.str(r, 'name') ?? '',
                J.str(r, 'code') ?? '')
      ];
      allowAll = root is Map && J.truthy(root['allow_all']);
      int? defaultId;
      for (final r in rows) {
        if (J.truthy(r['is_default'])) {
          defaultId = J.integer(r, 'id');
          break;
        }
      }
      await _set(choose(
        stored: _header,
        ids: [for (final b in branches) b.id],
        defaultId: defaultId,
        allowAll: allowAll,
      ));
    } on ApiException {
      // Keep the stored choice; the server pins users to an allowed branch.
    }
    notifyListeners();
  }

  /// Same rule as the web client's loadBranches().
  static String? choose({
    required String? stored,
    required List<int> ids,
    required int? defaultId,
    required bool allowAll,
  }) {
    if (stored != null) {
      final ok =
          stored == 'all' ? allowAll : ids.contains(int.tryParse(stored) ?? -1);
      if (ok) return stored;
    }
    final preferred = defaultId ?? (ids.isEmpty ? null : ids.first);
    if (preferred != null) return '$preferred';
    return allowAll ? 'all' : null;
  }

  Future<void> select(String value) async {
    final ok =
        value == 'all' ? allowAll : branches.any((b) => '${b.id}' == value);
    if (!ok) return;
    await _set(value);
    notifyListeners();
  }

  Future<void> clear() async {
    branches = const [];
    allowAll = false;
    await _set(null);
    notifyListeners();
  }

  Future<void> _set(String? value) async {
    _header = value;
    final prefs = await SharedPreferences.getInstance();
    value == null
        ? await prefs.remove(_key)
        : await prefs.setString(_key, value);
  }

  @visibleForTesting
  static void debugSetHeader(String? value) => _header = value;
}
