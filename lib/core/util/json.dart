import 'package:intl/intl.dart';

typedef Json = Map<String, dynamic>;

/// Tolerant JSON access. ERP endpoints differ in casing and nesting, so keys
/// accept nested paths ("Class.class_name") and alternatives ("a|b").
class J {
  J._();

  static Json map(dynamic v) =>
      v is Map ? v.map((k, val) => MapEntry('$k', val)) : <String, dynamic>{};

  static List<Json> list(dynamic v) => v is List
      ? [
          for (final e in v)
            if (e is Map) map(e)
        ]
      : <Json>[];

  static const defaultKeys = ['data', 'rows', 'items', 'results', 'list'];

  /// Rows of a list response, whatever envelope the endpoint uses.
  static List<Json> rows(dynamic root,
      [List<String> keys = defaultKeys, bool objectAsRecord = false]) {
    if (root is List) return list(root);
    if (root is! Map) return [];
    for (final key in keys) {
      final v = root[key];
      if (v is List) return list(v);
      if (v is Map) {
        for (final k2 in keys) {
          if (v[k2] is List) return list(v[k2]);
        }
        // An object keyed by id becomes rows; the key is kept as "_key".
        if (v.isNotEmpty && v.values.every((e) => e is Map)) {
          final ks = v.keys.map((e) => '$e').toList()
            ..sort((a, b) {
              final n = (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0);
              return n != 0 ? n : a.compareTo(b);
            });
          return [
            for (final k in ks) {'_key': k, ...map(v[k])}
          ];
        }
      }
    }
    if (objectAsRecord) return [map(root)];
    for (final v in root.values) {
      if (v is List) return list(v);
    }
    return [];
  }

  static dynamic raw(Map row, String key) {
    // "sum:list.a+b" totals a and b over every element of row["list"].
    if (key.startsWith('sum:')) {
      final spec = key.substring(4);
      final dot = spec.indexOf('.');
      if (dot < 0 || row[spec.substring(0, dot)] is! List) return null;
      final fields = spec.substring(dot + 1).split('+');
      var total = 0.0;
      for (final item in list(row[spec.substring(0, dot)])) {
        for (final f in fields) {
          total += number(item, f) ?? 0;
        }
      }
      return total;
    }
    for (final alt in key.split('|')) {
      dynamic current = row;
      for (final part in alt.split('.')) {
        current = current is Map ? current[part] : null;
      }
      if (current == null) continue;
      if (current is String && current.trim().isEmpty) continue;
      return current;
    }
    return null;
  }

  static String? str(Map row, String key) => _text(raw(row, key));

  static String? _text(dynamic v) {
    if (v == null) return null;
    if (v is String) return v;
    if (v is bool) return v ? 'Yes' : 'No';
    if (v is num) return v == v.roundToDouble() ? '${v.toInt()}' : '$v';
    if (v is List) {
      return [
        for (final e in v)
          if ((e is Map ? str(e, 'name|title|label|section_name') : _text(e))
              case final String s)
            s
      ].join(', ');
    }
    if (v is Map) return str(v, 'name|title|label|class_name');
    return '$v';
  }

  static double? number(Map row, String key) {
    final v = raw(row, key);
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '').trim());
    return null;
  }

  static int integer(Map row, String key) => number(row, key)?.toInt() ?? 0;

  static bool truthy(dynamic v) =>
      v == true ||
      v == 1 ||
      (v is String &&
          const {'true', '1', 'yes', 'active'}.contains(v.toLowerCase()));

  /// Lower-case comparison token; booleans become "true"/"false", missing "".
  static String token(Map row, String key) {
    final v = raw(row, key);
    if (v == null) return '';
    if (v is bool) return v ? 'true' : 'false';
    return (_text(v) ?? '').toLowerCase();
  }

  static DateTime? date(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    if (s.length < 8) return null;
    // Plain dates and midnight-UTC timestamps are calendar dates, not instants.
    final plain =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})(T00:00:00(\.0+)?Z?)?$').firstMatch(s);
    if (plain != null) {
      return DateTime(
          int.parse(plain[1]!), int.parse(plain[2]!), int.parse(plain[3]!));
    }
    return DateTime.tryParse(s)?.toLocal();
  }

  static final _money =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  static final _moneyWhole =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  static String money(num v) =>
      (v == v.roundToDouble() ? _moneyWhole : _money).format(v);

  static String day(dynamic v, {String fallback = '—'}) {
    final d = v is DateTime ? v : date(v);
    return d == null ? fallback : DateFormat('d MMM yyyy').format(d);
  }

  static String dayTime(dynamic v, {String fallback = '—'}) {
    final d = v is DateTime ? v : date(v);
    return d == null ? fallback : DateFormat('d MMM, h:mm a').format(d);
  }

  static String iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  static String humanize(String key) {
    final spaced = key
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .trim();
    return spaced
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }

  /// Replaces {key} placeholders in a path with (URL-encoded) row values.
  static String fill(String template, Map row) => template.replaceAllMapped(
      RegExp(r'\{([A-Za-z0-9_.|]+)\}'),
      (m) => Uri.encodeComponent(str(row, m[1]!) ?? ''));
}
