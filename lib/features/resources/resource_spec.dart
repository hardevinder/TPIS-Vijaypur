import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/util/json.dart';
import 'catalog/catalog_academics.dart';
import 'catalog/catalog_admin.dart';
import 'catalog/catalog_android.dart';
import 'catalog/catalog_exams.dart';
import 'catalog/catalog_extras.dart';
import 'catalog/catalog_finance.dart';
import 'catalog/catalog_masters.dart';
import 'catalog/catalog_people.dart';
import 'catalog/catalog_reports.dart';
import 'catalog/catalog_transport.dart';
import 'catalog/catalog_transport2.dart';

/// A data-driven description of an ERP page that is a list, master, report or
/// simple workflow. Every endpoint and field comes from the matching web page.
/// `ResourceScreen` renders it.
class RKind {
  final String name;
  final List<RChoice> choices;
  final RSource? source;
  final String? param;
  final RAccept? accept;
  final String? path;
  const RKind._(this.name,
      {this.choices = const [],
      this.source,
      this.param,
      this.accept,
      this.path});

  static const text = RKind._('text');
  static const multiline = RKind._('multiline');
  static const number = RKind._('number');
  static const money = RKind._('money');
  static const percent = RKind._('percent');
  static const date = RKind._('date');
  static const dateTime = RKind._('dateTime');
  static const flag = RKind._('bool');
  static const status = RKind._('status');
  static const phone = RKind._('phone');
  static const email = RKind._('email');

  /// Required on create only; left out when blank on edit.
  static const password = RKind._('password');

  /// Comma-separated entry sent as an array of strings.
  static const list = RKind._('list');

  factory RKind.select(List<RChoice> c) => RKind._('select', choices: c);
  factory RKind.multiSelect(List<RChoice> c) =>
      RKind._('multiSelect', choices: c);
  factory RKind.lookup(RSource s) => RKind._('lookup', source: s);
  factory RKind.multiLookup(RSource s) => RKind._('multiLookup', source: s);

  /// Type-ahead lookup for large lists such as students.
  factory RKind.search(RSource s, {required String param}) =>
      RKind._('search', source: s, param: param);
  factory RKind.file(RAccept a) => RKind._('file', accept: a);

  /// Uploads at once to [path] and stores the returned `url`.
  factory RKind.uploadedURL(String path) =>
      RKind._('uploadedURL', path: path, accept: RAccept.image);

  bool get isMulti => name == 'multiLookup' || name == 'multiSelect';
  bool get isNumeric =>
      name == 'number' || name == 'money' || name == 'percent';
  bool get isDate => name == 'date' || name == 'dateTime';
}

enum RAccept { image, document, spreadsheet, any }

class RChoice {
  final String value;
  final String label;
  RChoice(this.value, [String? label]) : label = label ?? _capitalized(value);
  static String _capitalized(String v) => v
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

List<RChoice> humanChoices(List<String> v) =>
    [for (final e in v) RChoice(e, J.humanize(e))];
List<RChoice> sameChoices(List<String> v) => [for (final e in v) RChoice(e, e)];
List<RChoice> plainChoices(List<String> v) => [for (final e in v) RChoice(e)];
final monthChoices = [
  for (final (i, m) in const [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December'
  ].indexed)
    RChoice('${i + 1}', m)
];
List<RField> readOnly(List<RField> f) =>
    [for (final e in f) e.copy(inForm: false)];

/// Shorthand for certificate edit fields: in the form but not in the detail.
RField d(String key, String label, [RKind kind = RKind.text]) =>
    RField(key: key, label: label, kind: kind, inDetail: false);

final Set<String> everyMobileRole = AppRoles.mobileRolePriority.toSet();

class RSource {
  final String path;
  final Map<String, String> query;
  final String value;
  final String label;
  final String? detail;
  final List<String> keys;
  const RSource(
      {required this.path,
      this.query = const {},
      this.value = 'id',
      this.label =
          'name|class_name|title|section_name|subject_name|heading|label',
      this.detail,
      this.keys = const ['data', 'rows', 'items', 'results']});
}

class RField {
  /// Display path ("a.b", alternatives "x|y").
  final String key;
  final String label;
  final RKind kind;
  final bool required;

  /// Payload key; defaults to the first alternative of [key].
  final String? formKey;
  final bool inForm;
  final bool inDetail;

  /// Also shown when editing, not only when creating.
  final bool editable;
  final String? placeholder;

  /// False when the value only fills the request path.
  final bool inBody;

  /// Sends the display label chosen in another lookup field.
  final String? labelOf;
  final bool inCreate;

  const RField(
      {required this.key,
      required this.label,
      this.kind = RKind.text,
      this.required = false,
      this.formKey,
      this.inForm = true,
      this.inDetail = true,
      this.editable = true,
      this.placeholder,
      this.inBody = true,
      this.labelOf,
      this.inCreate = true});

  RField copy({bool? inForm, bool? editable, bool? inCreate}) => RField(
      key: key,
      label: label,
      kind: kind,
      required: required,
      formKey: formKey,
      inForm: inForm ?? this.inForm,
      inDetail: inDetail,
      editable: editable ?? this.editable,
      placeholder: placeholder,
      inBody: inBody,
      labelOf: labelOf,
      inCreate: inCreate ?? this.inCreate);
  RField editOnly() => copy(inCreate: false);
  RField createOnly() => copy(editable: false);

  String get payloadKey => formKey ?? key.split('|').first;
}

class RFilter {
  final String param;
  final String label;
  final RKind kind;
  final bool required;

  /// today, monthStart, yearStart, thisMonth, thisMonthNumber, thisYear or a
  /// literal value.
  final String? defaultValue;
  const RFilter(
      {required this.param,
      required this.label,
      this.kind = RKind.text,
      this.required = false,
      this.defaultValue});
}

class RAction {
  final String title;
  final IconData symbol;
  final String method;

  /// "/x/{id}/approve": {key} is replaced from the record.
  final String path;
  final String? confirm;
  final bool destructive;
  final List<RField> inputs;
  final Map<String, String> fixedBody;
  final String? visibleKey;
  final List<String> visibleValues;

  /// Null means everyone who can open the page.
  final Set<String>? roles;

  /// GET returning a document.
  final bool opensFile;
  final String? wrapKey;
  final String? idAs;
  final bool multipart;
  final bool prefill;
  final String? bodyBuilder;
  const RAction(
      {required this.title,
      this.symbol = Icons.bolt_rounded,
      this.method = 'POST',
      required this.path,
      this.confirm,
      this.destructive = false,
      this.inputs = const [],
      this.fixedBody = const {},
      this.visibleKey,
      this.visibleValues = const [],
      this.roles,
      this.opensFile = false,
      this.wrapKey,
      this.idAs,
      this.multipart = false,
      this.prefill = false,
      this.bodyBuilder});

  bool isVisibleFor(Json row) {
    final key = visibleKey;
    if (key == null) return true;
    final token = J.token(row, key);
    final empty = token.isEmpty || token == 'null';
    if (visibleValues.length == 1 && visibleValues.first == '!empty') {
      return !empty;
    }
    if (visibleValues.length == 1 && visibleValues.first == 'empty') {
      return empty;
    }
    final negated = [
      for (final v in visibleValues)
        if (v.startsWith('!') && v != '!empty') v.substring(1).toLowerCase()
    ];
    if (negated.isNotEmpty) return !negated.contains(token);
    return visibleValues.any((v) => v.toLowerCase() == token);
  }
}

class RSummary {
  final String label;

  /// Null counts the records.
  final String? key;
  final RKind kind;
  const RSummary({required this.label, this.key, this.kind = RKind.number});
}

class ResourceSpec {
  final String route, title, subtitle;
  final IconData symbol;
  final String listPath;
  final Map<String, String> listQuery;
  final List<String> listKeys;
  final String idKey, titleKey;
  final List<String> subtitleKeys;
  final String? trailingKey;
  final RKind trailingKind;
  final String? statusKey;
  final List<String> searchKeys;
  final List<RFilter> filters;
  final List<RField> fields;
  final String? createPath, updatePath, deletePath;
  final String updateMethod;
  final List<RAction> actions;
  final List<RSummary> summaries;
  final Set<String>? writeRoles, deleteRoles;
  final String? note;
  final bool objectAsRecord, multipart;
  final Map<String, String> roleListPaths;
  final Set<String> readOnlyRoles;
  final Map<String, String> createFixed;
  final String? exportPath, exportLabel, pdfExportPath, importPath;
  final String exportFormat;
  final List<String> importFormFields;
  final List<RAction> toolActions;

  const ResourceSpec(
      {required this.route,
      required this.title,
      this.subtitle = '',
      this.symbol = Icons.list_alt_rounded,
      required this.listPath,
      this.listQuery = const {},
      this.listKeys = J.defaultKeys,
      this.idKey = 'id',
      this.titleKey = 'name|title',
      this.subtitleKeys = const [],
      this.trailingKey,
      this.trailingKind = RKind.text,
      this.statusKey,
      this.searchKeys = const [],
      this.filters = const [],
      this.fields = const [],
      this.createPath,
      this.updatePath,
      this.updateMethod = 'PUT',
      this.deletePath,
      this.actions = const [],
      this.summaries = const [],
      this.writeRoles,
      this.deleteRoles,
      this.note,
      this.objectAsRecord = false,
      this.multipart = false,
      this.roleListPaths = const {},
      this.readOnlyRoles = const {},
      this.createFixed = const {},
      this.exportPath,
      this.exportFormat = 'pdf',
      this.exportLabel,
      this.pdfExportPath,
      this.importPath,
      this.importFormFields = const [],
      this.toolActions = const []});

  bool canWrite(String role) =>
      !readOnlyRoles.contains(AppRoles.accessRole(role, route)) &&
      (writeRoles == null || AppRoles.actionAllows(writeRoles!, role));

  bool canDelete(String role) {
    if (deletePath == null ||
        readOnlyRoles.contains(AppRoles.accessRole(role, route))) {
      return false;
    }
    final allowed = deleteRoles ?? writeRoles;
    return allowed == null || AppRoles.actionAllows(allowed, role);
  }

  String listPathFor(String role) =>
      roleListPaths[AppRoles.accessRole(role, route)] ?? listPath;

  List<RAction> actionsFor(Json row, String role) => [
        for (final a in actions)
          if ((a.roles == null || AppRoles.actionAllows(a.roles!, role)) &&
              (a.opensFile || canWrite(role)) &&
              a.isVisibleFor(row))
            a
      ];
}

class ResourceEntry {
  final ResourceSpec spec;
  final Set<String> roles;
  const ResourceEntry({required this.spec, required this.roles});
}

class ResourceCatalog {
  ResourceCatalog._();

  static final Map<String, ResourceEntry> byRoute = {
    for (final e in [
      ...masters,
      ...academics,
      ...exams,
      ...finance,
      ...transport,
      ...people,
      ...reports,
      ...extras,
      ...adminPages,
      ...transportPages,
      ...androidPages,
    ])
      e.spec.route: e
  };

  /// The page for [route], or null when [role] may not open it.
  static ResourceSpec? specFor(String route, String role) {
    final e = byRoute[route.toLowerCase()];
    return e != null && e.roles.contains(AppRoles.accessRole(role, route))
        ? e.spec
        : null;
  }
}

/// Text for a value as the web shows it.
String displayValue(Map row, String key, RKind kind) {
  switch (kind.name) {
    case 'money':
      final n = J.number(row, key);
      return n == null ? '—' : J.money(n);
    case 'percent':
      final n = J.number(row, key);
      return n == null ? '—' : '${n.toStringAsFixed(1)}%';
    case 'number':
      final n = J.number(row, key);
      if (n == null) return J.str(row, key) ?? '—';
      return n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(2);
    case 'bool':
      final v = J.raw(row, key);
      return v == null ? '—' : (J.truthy(v) ? 'Yes' : 'No');
    case 'date':
      return J.day(J.raw(row, key), fallback: J.str(row, key) ?? '—');
    case 'dateTime':
      return J.dayTime(J.raw(row, key), fallback: J.str(row, key) ?? '—');
    case 'select':
      final s = J.str(row, key) ?? '';
      for (final c in kind.choices) {
        if (c.value == s) return c.label;
      }
      return s.isEmpty ? '—' : s;
    default:
      return J.str(row, key) ?? '—';
  }
}

String defaultFilterValue(String? v, [DateTime? now]) {
  final n = now ?? DateTime.now();
  return switch (v) {
    null => '',
    'today' => J.iso(n),
    'monthStart' => J.iso(DateTime(n.year, n.month)),
    'yearStart' => J.iso(DateTime(n.year)),
    'thisMonth' => J.iso(n).substring(0, 7),
    'thisMonthNumber' => '${n.month}',
    'thisYear' => '${n.year}',
    _ => v,
  };
}

/// Converts form text to the JSON value the web form would send.
dynamic encodeValue(String text, RKind kind) {
  final t = text.trim();
  if (t.isEmpty) return null;
  List<String> parts() =>
      t.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  switch (kind.name) {
    case 'number' || 'money' || 'percent':
      return int.tryParse(t) ?? double.tryParse(t) ?? t;
    case 'bool':
      return t == 'true' || t == '1';
    case 'lookup':
      return int.tryParse(t) ?? t;
    case 'multiSelect' || 'list':
      return parts();
    case 'multiLookup':
      return [for (final p in parts()) int.tryParse(p) ?? p];
    default:
      return t;
  }
}
