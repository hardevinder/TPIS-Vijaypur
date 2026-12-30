import 'package:studentapp_new/core/session/session_vault.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:hypersdkflutter/hypersdkflutter.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth/role_manager.dart';
import '../constants/constants.dart';
import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/util/json.dart';
import '../core/widgets/document_viewer.dart';

/* =========================================================
  JWT + Helpers
========================================================= */

Map<String, dynamic>? parseJwt(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;

    String payload = parts[1];
    while (payload.length % 4 != 0) {
      payload += '=';
    }
    payload = payload.replaceAll('-', '+').replaceAll('_', '/');

    final jsonString = utf8.decode(base64Url.decode(payload));
    return json.decode(jsonString);
  } catch (e) {
    debugPrint('parseJwt error: $e');
    return null;
  }
}

String normalizeRole(String r) => r.toLowerCase().trim();
String normalizeAdmissionForPath(String s) => s.replaceAll('/', '-').trim();
String normalizeAdmissionRaw(String s) => s.trim();

/* =========================================================
  Screen
========================================================= */

class StudentFeeScreen extends StatefulWidget {
  const StudentFeeScreen({super.key});

  @override
  State<StudentFeeScreen> createState() => _StudentFeeScreenState();
}

class _StudentFeeScreenState extends State<StudentFeeScreen> {
  bool loading = true;
  String? error;

  Map<String, dynamic>? studentDetails;
  List<dynamic> transactionHistory = [];
  Map<int, Map<String, dynamic>> vanByHead = {};
  late final AppLifecycleListener _life;

  Map<String, dynamic>? family;
  String activeAdmission = '';
  String loggedInAdmission = '';

  List<Map<String, dynamic>> studentsList = [];
  List<String> _roles = [];
  bool canSeeStudentSwitcher = false;

  final HyperSDK _hyperSDK = HyperSDK();
  bool _hyperInitiated = false;
  bool _hyperOpening = false;

  static const String _hyperEnv = 'sandbox';
  static const String _hyperClientId = 'hdfcmaster';

  final Map<String, bool> _slipDownloading = {};

  int? _activeSessionId;
  int? _prevBalanceHeadId;
  double _prevBalanceDue = 0.0;

  /// The server could not be asked, so [_prevBalanceDue] may be too low.
  bool _prevBalanceUnknown = false;

  @override
  void initState() {
    super.initState();

    // Coming back from a payment page, or later in the day.
    _life = AppLifecycleListener(onResume: _loadPartial);
    _loadFamilyAndActive();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initHyperSDK();
    });
  }

  @override
  void dispose() {
    _life.dispose();

    try {
      _hyperSDK.terminate();
    } catch (_) {}

    super.dispose();
  }

  /* =========================================================
    Storage
  ========================================================= */

  Future<String> _getActiveAdmission() async {
    final prefs = await SharedPreferences.getInstance();

    final storedActive = prefs.getString('selectedStudentAdmissionNumber') ??
        prefs.getString('activeStudentAdmission');
    if (storedActive != null && storedActive.trim().isNotEmpty) {
      return normalizeAdmissionRaw(storedActive);
    }

    final stored =
        prefs.getString('username') ?? prefs.getString('admissionNumber');
    if (stored != null) return normalizeAdmissionRaw(stored);

    final token = SessionVault.token;
    if (token != null) {
      final payload = parseJwt(token);
      final adm = payload?['admission_number'] ?? payload?['username'];
      if (adm != null) return normalizeAdmissionRaw(adm.toString());
    }
    return '';
  }

  Future<String?> _getToken() async => SessionVault.token;

  Future<String> _getLoggedInAdmission() async {
    final prefs = await SharedPreferences.getInstance();

    final stored =
        prefs.getString('username') ?? prefs.getString('admissionNumber');
    if (stored != null && stored.trim().isNotEmpty) {
      return normalizeAdmissionRaw(stored);
    }

    final token = SessionVault.token;
    if (token != null && token.trim().isNotEmpty) {
      final payload = parseJwt(token);
      final adm = payload?['admission_number'] ??
          payload?['admissionNumber'] ??
          payload?['username'] ??
          payload?['sub'];

      if (adm != null && adm.toString().trim().isNotEmpty) {
        return normalizeAdmissionRaw(adm.toString());
      }
    }

    return '';
  }

  void _buildStudentsListFromFamily() {
    studentsList = <Map<String, dynamic>>[];

    if (family?['student'] != null) {
      final self = Map<String, dynamic>.from(family!['student']);
      self['isSelf'] = true;
      studentsList.add(self);
    }

    final siblingsList = family?['siblings'] as List? ?? [];
    for (final s in siblingsList) {
      final sib = Map<String, dynamic>.from(s);
      sib['isSelf'] = false;
      studentsList.add(sib);
    }
  }

  Future<void> _loadFamilyAndActive() async {
    final prefs = await SharedPreferences.getInstance();
    final familyJson = prefs.getString('family');
    if (familyJson != null) {
      try {
        family = json.decode(familyJson);
      } catch (e) {
        debugPrint('Failed to parse family: $e');
        family = null;
      }
    }

    activeAdmission = await _getActiveAdmission();
    loggedInAdmission = await _getLoggedInAdmission();
    _buildStudentsListFromFamily();

    await _loadRoles();
    if (mounted) setState(() {});

    if (activeAdmission.isNotEmpty) {
      final token = await _getToken();
      if (token != null && mounted) {
        await _loadAllForAdmission(activeAdmission, token);
      } else if (mounted) {
        setState(() {
          loading = false;
          error = 'Missing auth token. Please login.';
        });
      }
    } else if (mounted) {
      setState(() {
        loading = false;
        error = 'No active student found.';
      });
    }
  }

  Future<void> _loadRoles() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('roles');
    if (stored != null) {
      try {
        final list = json.decode(stored) as List;
        _roles = list.map((r) => normalizeRole(r.toString())).toList();
      } catch (e) {
        debugPrint('Failed to parse roles: $e');
      }
    }

    if (_roles.isEmpty) {
      final single = prefs.getString('userRole');
      if (single != null) _roles = [normalizeRole(single)];
    }

    if (_roles.isEmpty) {
      final tokenStr = SessionVault.token;
      if (tokenStr != null) {
        final payload = parseJwt(tokenStr);
        if (payload != null) {
          if (payload['roles'] is List) {
            _roles = (payload['roles'] as List)
                .map((r) => normalizeRole(r.toString()))
                .toList();
          } else if (payload['role'] != null) {
            _roles = [normalizeRole(payload['role'].toString())];
          }
        }
      }
    }

    final activeRole = AppRoles.normalize(prefs.getString('activeRole'));
    final isTeacherRole =
        AppRoles.isStaff(activeRole) || _roles.any(AppRoles.isStaff);

    canSeeStudentSwitcher = !isTeacherRole;
  }

  Future<void> handleStudentSwitch(String newAdmission) async {
    final raw = normalizeAdmissionRaw(newAdmission);
    if (raw == activeAdmission) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('activeStudentAdmission', raw);
    await prefs.setString('selectedStudentAdmissionNumber', raw);

    if (mounted) {
      // Never show one child's dues, or a pay button for them, under another.
      setState(() {
        activeAdmission = raw;
        studentDetails = null;
        transactionHistory = [];
        vanByHead = {};
        _prevBalanceDue = 0;
        _prevBalanceUnknown = false;
      });
    }

    final token = await _getToken();
    if (token != null && mounted) {
      await _loadAllForAdmission(raw, token);
    }
  }

  /* =========================================================
    Helpers
  ========================================================= */

  String? _stringValue(dynamic v) {
    if (v == null) return null;
    final text = v.toString().trim();
    return text.isEmpty ? null : text;
  }

  int? _intValue(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  List<dynamic> _asList(dynamic v) {
    if (v is List) return v;
    return <dynamic>[];
  }

  Future<void> _fetchSiblingStudentsForAdmission(
    String token,
    String admissionNumberRaw,
  ) async {
    if (!canSeeStudentSwitcher) {
      return;
    }

    try {
      final admissionForPath = normalizeAdmissionForPath(admissionNumberRaw);
      final profileRes = await http.get(
        Uri.parse('$baseUrl/students/admission/$admissionForPath'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (profileRes.statusCode != 200) {
        throw Exception('student profile fetch failed');
      }

      final profileJson = jsonDecode(profileRes.body);
      final profile = _asMap(profileJson) ?? <String, dynamic>{};
      final currentStudentId = _intValue(profile['id']);

      final currentAdmission = _stringValue(profile['admission_number']) ??
          _stringValue(profile['admissionNumber']) ??
          admissionNumberRaw;

      final currentStudent = <String, dynamic>{
        'id': currentStudentId,
        'name': _stringValue(profile['name']) ??
            _stringValue(studentDetails?['name']) ??
            'Current Student',
        'admission_number': currentAdmission,
        'class_name': _stringValue(_asMap(profile['Class'])?['class_name']) ??
            _stringValue(profile['class_name']) ??
            _stringValue(studentDetails?['class_name']),
        'section_name':
            _stringValue(_asMap(profile['Section'])?['section_name']) ??
                _stringValue(profile['section_name']) ??
                _stringValue(studentDetails?['section_name']),
        'photo_url': _stringValue(profile['photo_url']) ??
            _stringValue(profile['photoUrl']),
        'isSelf': normalizeAdmissionRaw(currentAdmission) == loggedInAdmission,
        'is_current': true,
      };

      if (_isStale(admissionNumberRaw)) return;
      final items = <Map<String, dynamic>>[currentStudent];

      if (currentStudentId != null) {
        final siblingsRes = await http.get(
          Uri.parse('$baseUrl/students/$currentStudentId/siblings-with-due'),
          headers: {'Authorization': 'Bearer $token'},
        );

        if (siblingsRes.statusCode == 200) {
          final siblingsJson = _asMap(jsonDecode(siblingsRes.body)) ?? {};
          final siblings = _asList(siblingsJson['siblings']);

          for (final item in siblings) {
            final map = _asMap(item);
            if (map == null) continue;

            final adm = _stringValue(map['admission_number']);
            if (adm == null ||
                normalizeAdmissionRaw(adm) ==
                    normalizeAdmissionRaw(currentAdmission)) {
              continue;
            }

            items.add({
              'id': map['id'],
              'name': _stringValue(map['name']) ?? 'Sibling',
              'admission_number': adm,
              'class_name': _stringValue(_asMap(map['Class'])?['class_name']) ??
                  _stringValue(map['class_name']) ??
                  _stringValue(_asMap(map['class'])?['name']) ??
                  _stringValue(_asMap(map['class'])?['class_name']),
              'section_name':
                  _stringValue(_asMap(map['Section'])?['section_name']) ??
                      _stringValue(map['section_name']) ??
                      _stringValue(_asMap(map['section'])?['name']) ??
                      _stringValue(_asMap(map['section'])?['section_name']),
              'isSelf': normalizeAdmissionRaw(adm) == loggedInAdmission,
              'is_current': false,
            });
          }
        }
      }

      if (!_isStale(admissionNumberRaw)) {
        setState(() {
          studentsList = items;
        });
      }
    } catch (e) {
      debugPrint('fetchSiblingStudentsForAdmission error: $e');
      _buildStudentsListFromFamily();
      if (studentDetails != null) {
        final currentAdmission =
            _stringValue(studentDetails?['admissionNumber']) ??
                _stringValue(studentDetails?['admission_number']) ??
                admissionNumberRaw;

        if (!studentsList.any((s) =>
            normalizeAdmissionRaw(_stringValue(s['admission_number']) ?? '') ==
            normalizeAdmissionRaw(currentAdmission))) {
          studentsList.insert(0, {
            'name': _stringValue(studentDetails?['name']) ?? 'Student',
            'admission_number': currentAdmission,
            'class_name': _stringValue(studentDetails?['class_name']),
            'section_name': _stringValue(studentDetails?['section_name']),
            'isSelf':
                normalizeAdmissionRaw(currentAdmission) == loggedInAdmission,
            'is_current': true,
          });
        }
      }

      if (mounted) setState(() {});
    }
  }

  void _showSnack(String msg) {
    if (mounted) toast(context, msg);
  }

  String formatINR(dynamic v) {
    final n = (v == null)
        ? 0.0
        : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
    final f =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
    return f.format(n);
  }

  double _num(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  String _safeStr(dynamic v) => v == null ? '' : v.toString().trim();

  /* =========================================================
    Fine helpers
  ========================================================= */

  double _feeFineTotal(dynamic fee) {
    if (fee is! Map) return 0.0;
    final raw = fee['fineAmount'] ??
        fee['fine_due'] ??
        fee['lateFee'] ??
        fee['LateFee'] ??
        fee['Fine'] ??
        fee['FineAmount'] ??
        fee['Fine_Amount'] ??
        0;
    return _num(raw);
  }

  double _feeFinePaid(dynamic fee) {
    if (fee is! Map) return 0.0;
    final raw = fee['fineReceived'] ??
        fee['totalFineReceived'] ??
        fee['FineReceived'] ??
        0;
    return _num(raw);
  }

  double _feeFineDue(dynamic fee) {
    final due = _feeFineTotal(fee) - _feeFinePaid(fee);
    return due > 0 ? due : 0.0;
  }

  double _txnFine(dynamic txn) {
    if (txn is! Map) return 0.0;
    final raw = txn['Fine'] ??
        txn['fine'] ??
        txn['LateFee'] ??
        txn['lateFee'] ??
        txn['FineAmount'] ??
        txn['fineAmount'] ??
        txn['fine_due'] ??
        0;
    return _num(raw);
  }

  /* =========================================================
    Session + Previous Balance
  ========================================================= */

  Future<void> _fetchActiveSessionId(String token) async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/sessions'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode != 200) {
        _activeSessionId = null;
        return;
      }

      final jsonObj = jsonDecode(res.body);
      List list = [];
      if (jsonObj is List) list = jsonObj;
      if (jsonObj is Map && jsonObj['data'] is List) list = jsonObj['data'];

      Map? active;
      for (final s in list) {
        if (s is Map && s['is_active'] == true) {
          active = s;
          break;
        }
      }
      active ??= (list.isNotEmpty && list.first is Map) ? list.first : null;

      if (active != null) {
        _activeSessionId = int.tryParse(active['id'].toString());
      } else {
        _activeSessionId = null;
      }
    } catch (e) {
      debugPrint('fetchActiveSessionId failed: $e');
      _activeSessionId = null;
    }
  }

  Future<void> _ensurePrevBalanceHeadId(String token) async {
    if (_prevBalanceHeadId != null) return;
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/fee-headings'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200) return;

      final jsonObj = jsonDecode(res.body);
      List list = [];
      if (jsonObj is List) list = jsonObj;
      if (jsonObj is Map && jsonObj['data'] is List) list = jsonObj['data'];

      for (final h in list) {
        if (h is! Map) continue;
        final name = (h['fee_heading'] ?? h['FeeHeading'] ?? '')
            .toString()
            .toLowerCase()
            .trim();
        if (name == 'previous balance') {
          _prevBalanceHeadId = int.tryParse(h['id'].toString());
          break;
        }
      }
    } catch (e) {
      debugPrint('ensurePrevBalanceHeadId failed: $e');
    }
  }

  Future<void> _fetchOpeningBalanceOutstanding(
      String token, String admission) async {
    try {
      if (_activeSessionId == null) {
        _prevBalanceDue = 0;
        return;
      }

      final uri = Uri.parse('$baseUrl/opening-balances/outstanding').replace(
        queryParameters: {
          'session_id': _activeSessionId.toString(),
          'admissionNumber': admission,
          'selectedAdmissionNumber': admission,
          'targetAdmissionNumber': admission,
        },
      );

      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (_isStale(admission)) return;
      _prevBalanceUnknown = res.statusCode >= 500;
      if (res.statusCode != 200) {
        _prevBalanceDue = 0;
        return;
      }

      final jsonObj = jsonDecode(res.body);
      final val = (jsonObj is Map)
          ? (jsonObj['outstanding'] ??
              (jsonObj['data'] is Map
                  ? jsonObj['data']['outstanding']
                  : null) ??
              jsonObj['totalOutstanding'])
          : null;

      final n = _num(val);
      _prevBalanceDue = n.isFinite ? (n > 0 ? n : 0) : 0;
    } catch (e) {
      debugPrint('OB fetch failed: $e');
      if (_isStale(admission)) return;
      _prevBalanceDue = 0;
      _prevBalanceUnknown = true;
    }
  }

  /* =========================================================
    Transport helpers
  ========================================================= */

  bool _isTransportApplicableForFee(Map fee) {
    final raw = fee['transportApplicable'] ??
        fee['transport_applicable'] ??
        fee['is_transport_applicable'] ??
        fee['TransportApplicable'] ??
        fee['isTransportApplicable'];

    if (raw == false || raw == 0 || raw == '0') return false;
    if (raw == true || raw == 1 || raw == '1') return true;
    if (fee['transport'] != null) return true;
    return false;
  }

  Map<String, dynamic>? getVanForHeadFromMap(dynamic feeHeadId) {
    if (feeHeadId == null) return null;
    final id = int.tryParse(feeHeadId.toString()) ??
        (feeHeadId is int ? feeHeadId : null);
    if (id == null) return null;

    final v = vanByHead[id];
    if (v == null) return null;

    final cost = _num(v['transportCost']);
    final received = _num(v['totalVanFeeReceived']);
    final concession = _num(v['totalVanFeeConcession']);
    final pending = (cost - (received + concession)).clamp(0, double.infinity);

    return {
      'cost': cost,
      'received': received,
      'concession': concession,
      'pending': pending,
      'due': cost,
      'source': 'map',
    };
  }

  Map<String, dynamic>? getTransportBreakdown(dynamic feeRaw) {
    if (feeRaw == null || feeRaw is! Map) return null;
    final fee = Map<String, dynamic>.from(feeRaw);

    if (!_isTransportApplicableForFee(fee)) return null;

    if (fee['transport'] != null) {
      try {
        final t = Map<String, dynamic>.from(fee['transport']);
        final due = _num(t['transportDue']);
        final received = _num(t['transportReceived']);
        final concession = _num(t['transportConcession']);
        final pending = _num(t['transportPending']);
        final cost = due + received + concession;

        return {
          'cost': cost,
          'due': due,
          'received': received,
          'concession': concession,
          'pending': pending,
          'source': 'api',
        };
      } catch (_) {}
    }

    return getVanForHeadFromMap(fee['fee_heading_id'] ?? fee['feeHeadId']);
  }

  bool _transportEnabled() {
    final sd = studentDetails;
    if (sd == null) return false;

    final global = sd['transportApplicable'] ??
        sd['transport_applicable'] ??
        sd['is_transport_applicable'];
    if (global == false || global == 0 || global == '0') return false;

    final fees = (sd['feeDetails'] as List?) ?? [];
    final anyHead =
        fees.any((f) => f is Map && _isTransportApplicableForFee(Map.from(f)));

    final v = sd['vanFee'];
    final cost =
        _num((v is Map) ? (v['perHeadTotalDue'] ?? v['transportCost']) : 0);
    final rec = _num((v is Map) ? v['totalVanFeeReceived'] : 0);
    final con = _num((v is Map) ? v['totalVanFeeConcession'] : 0);

    return anyHead || cost > 0 || rec > 0 || con > 0;
  }

  /* =========================================================
    Previous slabs auto inclusion
  ========================================================= */

  Map<String, dynamic> _computePreviousSlabsTotals(int untilIndex) {
    final feesList = (studentDetails?['feeDetails'] as List?) ?? [];
    double prevAcademic = 0, prevFine = 0, prevVan = 0;
    final List<Map<String, dynamic>> items = [];

    for (int i = 0; i < untilIndex; i++) {
      final f0 = feesList[i];
      if (f0 is! Map) continue;
      final f = Map<String, dynamic>.from(f0);

      final acadDue = _num(f['finalAmountDue']);
      final fineDue = _feeFineDue(f);
      final t = getTransportBreakdown(f);
      final vanDue = _num(t?['pending']);
      final headDue = acadDue + fineDue + vanDue;

      if (headDue > 0) {
        prevAcademic += acadDue;
        prevFine += fineDue;
        prevVan += vanDue;
        items.add({
          'feeHeading': f['fee_heading'] ?? '',
          'feeHeadId': f['fee_heading_id'],
          'academicDue': acadDue,
          'fineDue': fineDue,
          'vanDue': vanDue,
          'total': headDue,
        });
      }
    }

    return {
      'items': items,
      'totalAcademic': prevAcademic,
      'totalFine': prevFine,
      'totalVan': prevVan,
      'total': prevAcademic + prevFine + prevVan,
      'count': items.length,
    };
  }

  /* =========================================================
    API Loads
  ========================================================= */

  /// True when the parent has switched to another child since the request.
  bool _isStale(String admission) =>
      !mounted || !Family.same(admission, activeAdmission);

  Future<void> _loadAllForAdmission(String admission, String token) async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      await _fetchActiveSessionId(token);
      await _ensurePrevBalanceHeadId(token);

      await Future.wait([
        _fetchStudentDetails(admission, token),
        _fetchTransactionHistory(admission, token),
        _fetchVanFeeByHead(token, admission: admission),
        _fetchSiblingStudentsForAdmission(token, admission),
      ]);

      await _fetchOpeningBalanceOutstanding(token, admission);
    } catch (e, st) {
      debugPrint('loadAllForAdmission error $e\n$st');
      if (!_isStale(admission)) setState(() => error = 'Failed to load data');
    } finally {
      if (!_isStale(admission)) setState(() => loading = false);
    }
  }

  Future<void> _loadPartial() async {
    final admission = await _getActiveAdmission();
    if (admission.isEmpty) return;
    final token = await _getToken();
    if (token == null) return;

    try {
      await Future.wait([
        _fetchStudentDetails(admission, token),
        _fetchTransactionHistory(admission, token),
        _fetchVanFeeByHead(token, admission: admission),
      ]);
      await _fetchOpeningBalanceOutstanding(token, admission);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('partial refresh failed: $e');
    }
  }

  Future<void> _fetchStudentDetails(
      String admissionNumberRaw, String token) async {
    try {
      final admissionForPath = normalizeAdmissionForPath(admissionNumberRaw);

      final res = await http.get(
        Uri.parse('$baseUrl/StudentsApp/admission/$admissionForPath/fees'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode == 200) {
        final jsonObj = jsonDecode(res.body);
        if (!_isStale(admissionNumberRaw)) {
          setState(() {
            if (jsonObj is Map && jsonObj.containsKey('data')) {
              studentDetails = Map<String, dynamic>.from(jsonObj['data']);
            } else if (jsonObj is Map) {
              studentDetails = Map<String, dynamic>.from(jsonObj);
            } else {
              studentDetails = {};
            }

            error = null;
          });
        }
      } else {
        debugPrint('student details fetch failed: ${res.statusCode}');
        _feesFailed(admissionNumberRaw);
      }
    } catch (e) {
      debugPrint('fetchStudentDetails error: $e');
      _feesFailed(admissionNumberRaw);
    }
  }

  /// Fees already on screen stay there; otherwise the page says it failed
  /// instead of showing nothing due.
  void _feesFailed(String admission) {
    if (_isStale(admission)) return;
    if (studentDetails == null) {
      setState(() => error = 'The fee details could not be loaded.');
    } else {
      _showSnack('Could not refresh. These figures may be out of date.');
    }
  }

  Future<void> _fetchTransactionHistory(
      String admissionNumberRaw, String token) async {
    try {
      final admissionForPath = normalizeAdmissionForPath(admissionNumberRaw);

      final res = await http.get(
        Uri.parse('$baseUrl/StudentsApp/feehistory/$admissionForPath'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode == 200) {
        final jsonObj = jsonDecode(res.body);
        if (!_isStale(admissionNumberRaw)) {
          if (jsonObj is Map &&
              jsonObj['success'] == true &&
              jsonObj['data'] is List) {
            setState(
                () => transactionHistory = List<dynamic>.from(jsonObj['data']));
          } else if (jsonObj is List) {
            setState(() => transactionHistory = List<dynamic>.from(jsonObj));
          } else {
            setState(() => transactionHistory = []);
          }
        }
      } else {
        debugPrint('txn history fetch failed: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchTransactionHistory error: $e');
    }
  }

  Future<void> _fetchVanFeeByHead(String token,
      {required String admission}) async {
    try {
      final normalizedAdmission = normalizeAdmissionRaw(admission);
      final uri = normalizedAdmission.isNotEmpty
          ? Uri.parse('$baseUrl/transactions/vanfee/me').replace(
              queryParameters: {'admission_number': normalizedAdmission},
            )
          : Uri.parse('$baseUrl/transactions/vanfee/me');

      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode == 200) {
        final jsonObj = jsonDecode(res.body);
        List rows = [];
        if (jsonObj is Map && jsonObj['data'] is List) {
          rows = List.from(jsonObj['data']);
        } else if (jsonObj is List) {
          rows = List.from(jsonObj);
        }

        final Map<int, Map<String, dynamic>> map = {};
        for (final r0 in rows) {
          if (r0 is! Map) continue;
          final r = Map<String, dynamic>.from(r0);

          final id = int.tryParse((r['Fee_Head'] ?? '').toString()) ??
              (r['Fee_Head'] is int ? r['Fee_Head'] : null);
          if (id == null) continue;

          map[id] = {
            'transportCost': _num(r['TransportCost']),
            'totalVanFeeReceived': _num(r['TotalVanFeeReceived']),
            'totalVanFeeConcession': _num(r['TotalVanFeeConcession']),
          };
        }

        if (!_isStale(admission)) setState(() => vanByHead = map);
      } else {
        debugPrint('vanfee fetch failed: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchVanFeeByHead error: $e');
    }
  }

  /* =========================================================
    HyperSDK
  ========================================================= */

  Future<void> _initHyperSDK() async {
    try {
      final already = await _hyperSDK.isInitialised();
      if (already == true) {
        _hyperInitiated = true;
        return;
      }
    } catch (e) {
      debugPrint('HyperSDK check error: $e');
    }

    final initiatePayload = {
      'requestId': DateTime.now().millisecondsSinceEpoch.toString(),
      'service': 'in.juspay.hyperpay',
      'payload': {
        'clientId': _hyperClientId,
        'environment': _hyperEnv,
      }
    };

    try {
      await _hyperSDK.initiate(initiatePayload, (MethodCall call) {
        debugPrint('HyperSDK initiate cb: ${call.method} ${call.arguments}');
      });

      final ok = await _hyperSDK.isInitialised();
      _hyperInitiated = ok == true;
    } catch (e, st) {
      debugPrint('HyperSDK initiate FAILED: $e\n$st');
      _hyperInitiated = false;
    }
  }

  Future<void> _openUrlExternal(String url) async {
    try {
      final uri = Uri.parse(url);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _showSnack('Could not open link');
    } catch (e) {
      debugPrint('openUrlExternal error: $e');
      _showSnack('Invalid link');
    }
  }

  Future<void> _openHyperPayment({
    required String admission,
    required double amount,
    String? feeHeadId,
    required Map<String, dynamic> extraBody,
  }) async {
    if (_hyperOpening || !mounted) return;
    setState(() => _hyperOpening = true);

    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        _showSnack('Missing auth token. Please login again.');
        return;
      }

      final uri = Uri.parse('$baseUrl/student-fee/create-order?mode=sdk');

      final payerAdmission =
          loggedInAdmission.isNotEmpty ? loggedInAdmission : admission;
      final isSiblingPayment = payerAdmission != admission;

      final body = <String, dynamic>{
        'admissionNumber': admission,
        'targetAdmissionNumber': admission,
        'selectedAdmissionNumber': admission,
        'payerAdmissionNumber': payerAdmission,
        'loggedInAdmissionNumber': payerAdmission,
        'isSiblingPayment': isSiblingPayment,
        'amount': amount,
        'clientComputedDueAmount': amount,
        'feeHeadId': (feeHeadId != null && feeHeadId.trim().isNotEmpty)
            ? feeHeadId.trim()
            : 'VAN_FEE',
        'gateway': 'hdfc',
        ...extraBody,
      };

      final res = await http.post(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'x-client': 'flutter',
        },
        body: jsonEncode(body),
      );

      if (res.statusCode != 200) {
        debugPrint('Create order failed: ${res.statusCode}');
        String msg = 'Failed to create payment order';
        try {
          final errJson = jsonDecode(res.body);
          if (errJson is Map) {
            msg = (errJson['message'] ??
                    errJson['error'] ??
                    errJson['details'] ??
                    msg)
                .toString();
          }
        } catch (_) {}
        _showSnack(msg);
        return;
      }

      final jsonObj = jsonDecode(res.body);

      dynamic processPayload =
          (jsonObj is Map ? jsonObj['processPayload'] : null) ??
              (jsonObj is Map && jsonObj['data'] is Map
                  ? (jsonObj['data'] as Map)['processPayload']
                  : null) ??
              (jsonObj is Map ? jsonObj['payload'] : null) ??
              (jsonObj is Map && jsonObj['data'] is Map
                  ? (jsonObj['data'] as Map)['payload']
                  : null);

      if (processPayload == null &&
          jsonObj is Map &&
          jsonObj['data'] is Map &&
          (jsonObj['data']['process_payload'] != null)) {
        processPayload = (jsonObj['data'] as Map)['process_payload'];
      }

      String paymentPageUrl = '';
      if (jsonObj is Map) {
        paymentPageUrl = (jsonObj['paymentPageUrl'] ?? '').toString().trim();
        if (paymentPageUrl.isEmpty && jsonObj['data'] is Map) {
          paymentPageUrl = ((jsonObj['data'] as Map)['paymentPageUrl'] ?? '')
              .toString()
              .trim();
        }
      }

      if (processPayload == null) {
        if (paymentPageUrl.isNotEmpty) {
          await _openUrlExternal(paymentPageUrl);
          if (mounted) await _loadPartial();
          return;
        }
        _showSnack('Invalid payment payload from server');
        return;
      }

      if (!_hyperInitiated) await _initHyperSDK();
      if (!_hyperInitiated) {
        if (paymentPageUrl.isNotEmpty) {
          await _openUrlExternal(paymentPageUrl);
          if (mounted) await _loadPartial();
          return;
        }
        _showSnack('Payment SDK not initialized');
        return;
      }

      await _hyperSDK.processWithActivity(processPayload,
          (MethodCall call) async {
        debugPrint('HyperSDK cb: ${call.method} ${call.arguments}');
        if (mounted) await _loadPartial();
      });
    } catch (e, st) {
      debugPrint('_openHyperPayment error: $e\n$st');
      _showSnack('Payment failed to start');
    } finally {
      if (mounted) setState(() => _hyperOpening = false);
    }
  }

  /* =========================================================
    Slip Download / Open
  ========================================================= */

  Future<Uint8List?> _fetchSlipPdfBytes(String slipId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return null;

    final selectedAdmission = activeAdmission.isNotEmpty
        ? normalizeAdmissionRaw(activeAdmission)
        : normalizeAdmissionRaw(await _getActiveAdmission());

    final uri = selectedAdmission.isNotEmpty
        ? Uri.parse('$baseUrl/transactions/slip/$slipId/me').replace(
            queryParameters: {'admission_number': selectedAdmission},
          )
        : Uri.parse('$baseUrl/transactions/slip/$slipId/me');

    final res = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/pdf',
      },
    );

    final ct = (res.headers['content-type'] ?? '').toLowerCase();
    final bytes = res.bodyBytes;

    final startsWithPdf = bytes.length >= 4 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46;

    if (res.statusCode == 200 &&
        (ct.contains('application/pdf') || startsWithPdf)) {
      return bytes;
    }

    debugPrint('Slip NOT pdf. status=${res.statusCode} ct=$ct');
    return null;
  }

  Future<File?> _writeBytesToTempPdf(Uint8List bytes, String filename) async {
    try {
      final dir = await documentCache(); // emptied at sign-out
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } catch (e) {
      debugPrint('write temp pdf error: $e');
      return null;
    }
  }

  Future<void> _openSlip(String slipId) async {
    if ((_slipDownloading[slipId] ?? false) == true) return;

    setState(() => _slipDownloading[slipId] = true);
    try {
      final bytes = await _fetchSlipPdfBytes(slipId);
      if (bytes == null) {
        _showSnack('Slip not available / invalid PDF from server');
        return;
      }

      final file = await _writeBytesToTempPdf(bytes, 'fee_slip_$slipId.pdf');
      if (file == null) {
        _showSnack('Unable to save slip');
        return;
      }

      await OpenFilex.open(file.path);
    } catch (e, st) {
      debugPrint('_openSlip error: $e\n$st');
      _showSnack('Failed to open slip');
    } finally {
      if (mounted) setState(() => _slipDownloading[slipId] = false);
    }
  }

  Future<void> _downloadSlipToDevice(String slipId) async {
    if ((_slipDownloading[slipId] ?? false) == true) return;

    setState(() => _slipDownloading[slipId] = true);
    try {
      final bytes = await _fetchSlipPdfBytes(slipId);
      if (bytes == null) {
        _showSnack('Slip not available / invalid PDF from server');
        return;
      }

      final tempFile =
          await _writeBytesToTempPdf(bytes, 'fee_slip_$slipId.pdf');
      if (tempFile == null) {
        _showSnack('Unable to save slip');
        return;
      }

      final params = SaveFileDialogParams(
        sourceFilePath: tempFile.path,
        fileName: 'fee_slip_$slipId.pdf',
        mimeTypesFilter: const ['application/pdf'],
      );

      final savedPath = await FlutterFileDialog.saveFile(params: params);
      if (savedPath == null) return;

      _showSnack('Slip saved');
    } catch (e, st) {
      debugPrint('_downloadSlipToDevice error: $e\n$st');
      _showSnack('Failed to download slip');
    } finally {
      if (mounted) setState(() => _slipDownloading[slipId] = false);
    }
  }

  /* =========================================================
    Payment handlers
  ========================================================= */

  Future<bool> _confirmPaymentDialog({
    required String title,
    required List<Map<String, String>> rows,
    required String totalText,
  }) async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final r in rows) _line(c, r['k'] ?? '', r['v'] ?? ''),
                const Divider(height: Space.xl),
                _line(c, 'Total', totalText, bold: true),
              ]),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Pay now')),
            ],
          ),
        ) ??
        false;
  }

  Future<void> handlePayFee(Map<String, dynamic> fee, int feeIndex) async {
    final academicDue = _num(fee['finalAmountDue']);
    final fineDue = _feeFineDue(fee);

    final t = getTransportBreakdown(fee);
    final vanDueHead = _num(t?['pending']);

    final prev = _computePreviousSlabsTotals(feeIndex);
    final prevTotal = _num(prev['total']);
    final prevCount = (prev['count'] as int?) ?? 0;

    final openingBalanceDue = _prevBalanceDue;
    final dueAmount =
        academicDue + fineDue + vanDueHead + prevTotal + openingBalanceDue;

    if (!dueAmount.isFinite || dueAmount <= 0) {
      _showSnack('Nothing due to pay');
      return;
    }

    final rows = <Map<String, String>>[
      {'k': 'Academic (this head)', 'v': formatINR(academicDue)},
      {'k': 'Fine (this head)', 'v': formatINR(fineDue)},
      {'k': 'Transport (this head)', 'v': formatINR(vanDueHead)},
    ];

    if (prevCount > 0) {
      rows.add({'k': 'Prev Heads ($prevCount)', 'v': formatINR(prevTotal)});
      rows.add({'k': 'Prev Academic', 'v': formatINR(prev['totalAcademic'])});
      rows.add({'k': 'Prev Fine', 'v': formatINR(prev['totalFine'])});
      rows.add({'k': 'Prev Transport', 'v': formatINR(prev['totalVan'])});
    }

    if (openingBalanceDue > 0) {
      rows.add({'k': 'Previous Balance', 'v': formatINR(openingBalanceDue)});
    }

    final ok = await _confirmPaymentDialog(
      title: 'Proceed to pay ${formatINR(dueAmount)}?',
      rows: rows,
      totalText: formatINR(dueAmount),
    );

    if (!ok) return;

    final feeHeadId =
        (fee['fee_heading_id'] ?? fee['feeHeadId'] ?? '').toString().trim();

    await _openHyperPayment(
      admission: activeAdmission,
      amount: dueAmount,
      feeHeadId: feeHeadId.isNotEmpty ? feeHeadId : null,
      extraBody: {
        'fineAmount': fineDue,
        'vanFeeAmount': vanDueHead,
        'openingBalanceAmount': openingBalanceDue,
        'openingBalanceHeadId': _prevBalanceHeadId,
        'previousSlabs': prev['items'] ?? [],
        'previousSlabsTotal': prevTotal,
        'breakdown': {
          'academicDue': academicDue,
          'fineDue': fineDue,
          'vanDueHead': vanDueHead,
          'openingBalanceDue': openingBalanceDue,
          'previous': {
            'total': prevTotal,
            'academic': _num(prev['totalAcademic']),
            'fine': _num(prev['totalFine']),
            'van': _num(prev['totalVan']),
            'count': prevCount,
            'items': prev['items'] ?? [],
          }
        },
      },
    );
  }

  Future<void> handlePayVanFee() async {
    final van = (studentDetails?['vanFee'] is Map)
        ? Map<String, dynamic>.from(studentDetails!['vanFee'])
        : <String, dynamic>{};

    final vanCost = _num(van['perHeadTotalDue'] ?? van['transportCost']);
    final received = _num(van['totalVanFeeReceived']);
    final concession = _num(van['totalVanFeeConcession']);
    final vanDueOnly =
        (vanCost - (received + concession)).clamp(0, double.infinity);

    final openingBalanceDue = _prevBalanceDue;
    final totalToPay = vanDueOnly + openingBalanceDue;

    if (totalToPay <= 0) {
      _showSnack("You're all clear on Van Fee and Previous Balance.");
      return;
    }

    final ok = await _confirmPaymentDialog(
      title: 'Pay ${formatINR(totalToPay)}?',
      rows: [
        {'k': 'Van Fee', 'v': formatINR(vanDueOnly)},
        {'k': 'Previous Balance', 'v': formatINR(openingBalanceDue)},
      ],
      totalText: formatINR(totalToPay),
    );

    if (!ok) return;

    await _openHyperPayment(
      admission: activeAdmission,
      amount: totalToPay,
      feeHeadId: 'VAN_FEE',
      extraBody: {
        'openingBalanceAmount': openingBalanceDue,
        'openingBalanceHeadId': _prevBalanceHeadId,
        'breakdown': {
          'vanDue': vanDueOnly,
          'openingBalanceDue': openingBalanceDue,
        },
      },
    );
  }

  Future<void> handlePayPreviousBalanceOnly() async {
    final openingBalanceDue = _prevBalanceDue;

    if (openingBalanceDue <= 0) {
      _showSnack('No previous balance due');
      return;
    }

    final ok = await _confirmPaymentDialog(
      title: 'Pay ${formatINR(openingBalanceDue)}?',
      rows: [
        {'k': 'Previous Balance', 'v': formatINR(openingBalanceDue)},
      ],
      totalText: formatINR(openingBalanceDue),
    );

    if (!ok) return;

    await _openHyperPayment(
      admission: activeAdmission,
      amount: openingBalanceDue,
      feeHeadId: _prevBalanceHeadId?.toString(),
      extraBody: {
        'openingBalanceAmount': openingBalanceDue,
        'openingBalanceHeadId': _prevBalanceHeadId,
        'breakdown': {
          'openingBalanceDue': openingBalanceDue,
        },
      },
    );
  }

  /* =========================================================
    Totals
  ========================================================= */

  Map<String, double> _calcTotals() {
    double totalOriginal = 0,
        totalEffective = 0,
        totalDue = 0,
        totalReceived = 0,
        totalConcession = 0,
        totalFineRemaining = 0,
        headVanCost = 0,
        headVanReceived = 0,
        headVanConcession = 0,
        headVanDue = 0;

    final fees = (studentDetails?['feeDetails'] as List?) ?? [];
    for (final f0 in fees) {
      if (f0 is! Map) continue;
      final f = Map<String, dynamic>.from(f0);

      totalOriginal += _num(f['originalFeeDue']);
      totalEffective += _num(f['effectiveFeeDue']);
      totalDue += _num(f['finalAmountDue']);
      totalReceived += _num(f['totalFeeReceived']);
      totalConcession += _num(f['totalConcessionReceived']);
      totalFineRemaining += _feeFineDue(f);

      final t = getTransportBreakdown(f);
      if (t != null) {
        headVanCost += _num(t['cost']);
        headVanReceived += _num(t['received']);
        headVanConcession += _num(t['concession']);
        headVanDue += _num(t['pending']);
      }
    }

    final van = (studentDetails?['vanFee'] is Map)
        ? Map<String, dynamic>.from(studentDetails!['vanFee'])
        : <String, dynamic>{};

    final vanCost = _num(van['perHeadTotalDue'] ?? van['transportCost']);
    final vanReceived = _num(van['totalVanFeeReceived']);
    final vanConcession = _num(van['totalVanFeeConcession']);
    final globalVanDue =
        (vanCost - (vanReceived + vanConcession)).clamp(0, double.infinity);
    final hasHeadTransport =
        headVanCost > 0 || headVanReceived > 0 || headVanConcession > 0;

    return {
      'original': totalOriginal,
      'effective': totalEffective,
      'due': totalDue,
      'received': totalReceived,
      'concession': totalConcession,
      'fineRemaining': totalFineRemaining,
      'prevBalanceDue': _prevBalanceDue,
      'vanCost': hasHeadTransport ? headVanCost : vanCost,
      'vanReceived': hasHeadTransport ? headVanReceived : vanReceived,
      'vanConcession': hasHeadTransport ? headVanConcession : vanConcession,
      'vanDue': hasHeadTransport ? headVanDue : globalVanDue.toDouble(),
    };
  }

  Map<String, double> _calcPayableSummary() {
    final totals = _calcTotals();

    final academicDue = totals['due'] ?? 0.0;
    final fineDue = totals['fineRemaining'] ?? 0.0;
    final vanDue = totals['vanDue'] ?? 0.0;
    final prevBalanceDue = totals['prevBalanceDue'] ?? 0.0;

    return {
      'academicDue': academicDue,
      'fineDue': fineDue,
      'vanDue': vanDue,
      'prevBalanceDue': prevBalanceDue,
      'totalPayable': academicDue + fineDue + vanDue + prevBalanceDue,
    };
  }

  String _extractFeeHeading(Map<String, dynamic> txn) {
    final fh = txn['FeeHeading'];
    if (fh is Map) {
      final name = fh['fee_heading'] ?? fh['FeeHeading'] ?? fh['name'];
      if (name != null) return name.toString();
    }
    final direct = txn['FeeHeading'] ?? txn['fee_heading'] ?? txn['feeHeading'];
    if (direct != null) return direct.toString();
    return 'N/A';
  }

  DateTime? _extractTxnDate(Map<String, dynamic> txn) {
    final raw =
        txn['createdAt'] ?? txn['created_at'] ?? txn['date'] ?? txn['Date'];
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  String _extractPaymentMode(Map<String, dynamic> txn) {
    final m = txn['PaymentMode'] ?? txn['paymentMode'] ?? txn['mode'];
    return _safeStr(m);
  }

  String _extractOrderId(Map<String, dynamic> txn) {
    final v = txn['Order_ID'] ??
        txn['order_id'] ??
        txn['vendorOrderId'] ??
        txn['orderId'];
    return _safeStr(v);
  }

  String _extractTxnId(Map<String, dynamic> txn) {
    final v = txn['Transaction_ID'] ??
        txn['transaction_id'] ??
        txn['txnId'] ??
        txn['transactionId'];
    return _safeStr(v);
  }

  String _extractSerial(Map<String, dynamic> txn) {
    final v = txn['Serial'] ?? txn['serial'];
    return _safeStr(v);
  }

  String _extractSlipId(Map<String, dynamic> txn) {
    final v = txn['Slip_ID'] ?? txn['slip_id'] ?? txn['slipId'];
    return _safeStr(v);
  }

  /* =========================================================
    Layout
  ========================================================= */

  static String _rupees(dynamic v) => J.money(
      v is num ? v : double.tryParse('${v ?? ''}'.replaceAll(',', '')) ?? 0);

  static Widget _line(BuildContext context, String label, String value,
          {bool bold = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: MergeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Text(label,
                    style: bold
                        ? context.text.titleSmall
                        : context.text.bodyMedium
                            ?.copyWith(color: context.tpis.textSoft))),
            const SizedBox(width: Space.m),
            Text(value,
                style: (bold
                        ? context.text.titleSmall
                        : context.text.bodyMedium)
                    ?.copyWith(
                        color: color,
                        fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      );

  Widget _payButton(String label, VoidCallback onPay, {bool main = true}) {
    final icon = _hyperOpening
        ? const SizedBox.square(
            dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.lock_rounded, size: 18);
    final text = Text(_hyperOpening ? 'Opening payment…' : label,
        textAlign: TextAlign.center);
    return main
        ? FilledButton.icon(
            onPressed: _hyperOpening ? null : onPay, icon: icon, label: text)
        : OutlinedButton.icon(
            onPressed: _hyperOpening ? null : onPay, icon: icon, label: text);
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (Platform.isAndroid) {
          try {
            final res = await _hyperSDK.onBackPress();
            return res.toString().toLowerCase() != 'true';
          } catch (_) {
            return true;
          }
        }
        return true;
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Fees'),
            bottom: const TabBar(
                tabs: [Tab(text: 'Dues'), Tab(text: 'Payment history')]),
          ),
          body: TabBarView(children: [
            FamilyPage(
                onRefresh: _loadFamilyAndActive, children: _dues(context)),
            FamilyPage(
                onRefresh: _loadFamilyAndActive, children: _history(context)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _switcher() => [
        if (canSeeStudentSwitcher)
          ChildSwitcher(
              students: studentsList,
              active: activeAdmission,
              onChoose: handleStudentSwitch),
        const SizedBox(height: Space.m),
      ];

  List<Widget> _dues(BuildContext context) {
    if (studentDetails == null) {
      return [
        ..._switcher(),
        if (loading)
          const Skeleton(count: 5, height: 96)
        else
          ErrorState(error ?? 'The fee details could not be loaded.',
              onRetry: _loadFamilyAndActive),
      ];
    }
    final payable = _calcPayableSummary();
    final total = payable['totalPayable'] ?? 0;
    final vanDue = payable['vanDue'] ?? 0;
    final showVan = _transportEnabled() && vanDue > 0;
    final fees = _asList(studentDetails!['feeDetails']);
    return [
      ..._switcher(),
      PageHero(
        title: total > 0 ? _rupees(total) : 'Nothing due',
        subtitle: [
          if (total > 0) 'Total due',
          _stringValue(studentDetails!['name']),
        ].whereType<String>().join(' · '),
        icon: total > 0
            ? Icons.account_balance_wallet_rounded
            : Icons.verified_rounded,
        child: total <= 0
            ? null
            : HeroFigures({
                'Fees': _rupees(payable['academicDue']),
                if ((payable['fineDue'] ?? 0) > 0)
                  'Fine': _rupees(payable['fineDue']),
                if (vanDue > 0) 'Transport': _rupees(vanDue),
                if (_prevBalanceDue > 0) 'Previous': _rupees(_prevBalanceDue),
              }),
      ),
      if (_prevBalanceUnknown) ...[
        const SizedBox(height: Space.m),
        ToneNote(Icons.info_outline_rounded,
            'The balance from earlier years could not be checked, so the total may be higher.',
            tone: Tone.warning,
            trailing: TextButton(
                onPressed: _loadPartial, child: const Text('Retry'))),
      ],
      if (_prevBalanceDue > 0) ...[
        const SizedBox(height: Space.m),
        TCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _line(context, 'Previous balance', _rupees(_prevBalanceDue),
                bold: true, color: context.tpis.danger),
            Text(
                'Brought forward from earlier dues. Pay it here, or together with any fee below.',
                style: context.text.bodySmall
                    ?.copyWith(color: context.tpis.textSoft)),
            const SizedBox(height: Space.m),
            _payButton('Pay previous balance', handlePayPreviousBalanceOnly,
                main: false),
          ]),
        ),
      ],
      if (showVan) ...[
        const SizedBox(height: Space.m),
        TCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _line(context, 'Transport fee', _rupees(vanDue),
                bold: true, color: context.tpis.danger),
            const SizedBox(height: Space.m),
            _payButton(
                _prevBalanceDue > 0
                    ? 'Pay transport and previous balance'
                    : 'Pay transport fee',
                handlePayVanFee,
                main: false),
          ]),
        ),
      ],
      const SectionTitle('Fee details'),
      if (fees.isEmpty)
        const EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'No fee details yet',
            message: 'Fees appear here when the school adds them.'),
      for (var i = 0; i < fees.length; i++)
        if (_asMap(fees[i]) case final Map<String, dynamic> fee)
          _feeCard(context, fee, i),
      if (fees.isNotEmpty) ...[
        const SectionTitle('This year'),
        _yearCard(context),
      ],
    ];
  }

  Widget _feeCard(BuildContext context, Map<String, dynamic> fee, int i) {
    final t = getTransportBreakdown(fee);
    final academic = _num(fee['finalAmountDue']);
    final fine = _feeFineDue(fee);
    final van = _num(t?['pending']);
    final due = academic + fine + van;
    final earlier = _computePreviousSlabsTotals(i);
    final earlierDue = _num(earlier['total']);
    final payTotal = due + earlierDue + _prevBalanceDue; // as in handlePayFee
    final effective = _num(fee['effectiveFeeDue']);
    final settled =
        _num(fee['totalFeeReceived']) + _num(fee['totalConcessionReceived']);
    final share = effective > 0
        ? (settled / effective).clamp(0.0, 1.0)
        : (due > 0 ? 0.0 : 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          key: PageStorageKey(
              'fee-$activeAdmission-${fee['fee_heading_id'] ?? i}'),
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(
              horizontal: Space.l, vertical: Space.xs),
          childrenPadding:
              const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
          title: Row(children: [
            Expanded(
                child: Text('${fee['fee_heading'] ?? 'Fee'}',
                    style: context.text.titleSmall)),
            const SizedBox(width: Space.s),
            if (due > 0)
              Text(_rupees(due),
                  style: context.text.titleSmall
                      ?.copyWith(color: context.tpis.danger))
            else
              const StatusPill('Paid', tone: Tone.success),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(
                  value: share,
                  minHeight: 6,
                  semanticsLabel: 'Share of the fee settled',
                  color: context.tpis.success,
                  backgroundColor: context.tpis.muted),
            ),
          ),
          children: [
            _line(context, 'Fee', _rupees(fee['originalFeeDue'])),
            if (effective != _num(fee['originalFeeDue']))
              _line(context, 'After adjustment', _rupees(effective)),
            _line(context, 'Received', _rupees(fee['totalFeeReceived'])),
            if (_num(fee['totalConcessionReceived']) > 0)
              _line(context, 'Concession',
                  _rupees(fee['totalConcessionReceived'])),
            _line(context, 'Fee due', _rupees(academic)),
            if (fine > 0) _line(context, 'Fine due', _rupees(fine)),
            if (t != null) ...[
              const Divider(),
              _line(context, 'Transport received', _rupees(t['received'])),
              if (_num(t['concession']) > 0)
                _line(
                    context, 'Transport concession', _rupees(t['concession'])),
              _line(context, 'Transport due', _rupees(van)),
            ],
            const Divider(),
            _line(context, 'Due for this fee', _rupees(due), bold: true),
            if (payTotal > 0 && payTotal > due) ...[
              if (earlierDue > 0)
                _line(context, 'Earlier fees still due', _rupees(earlierDue)),
              if (_prevBalanceDue > 0)
                _line(context, 'Previous balance', _rupees(_prevBalanceDue)),
              _line(context, 'Total to pay', _rupees(payTotal), bold: true),
              Text('Earlier dues are paid first, so they are included.',
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
            ],
            if (payTotal > 0) ...[
              const SizedBox(height: Space.m),
              SizedBox(
                  width: double.infinity,
                  child: _payButton(
                      'Pay ${_rupees(payTotal)}', () => handlePayFee(fee, i))),
            ],
          ],
        ),
      ),
    );
  }

  Widget _yearCard(BuildContext context) {
    final t = _calcTotals();
    final p = _calcPayableSummary();
    return TCard(
      child: Column(children: [
        _line(context, 'Total fee', _rupees(t['original'])),
        if (t['effective'] != t['original'])
          _line(context, 'After adjustment', _rupees(t['effective'])),
        _line(context, 'Received', _rupees(t['received'])),
        if ((t['concession'] ?? 0) > 0)
          _line(context, 'Concession', _rupees(t['concession'])),
        _line(context, 'Fee due', _rupees(p['academicDue'])),
        if ((p['fineDue'] ?? 0) > 0)
          _line(context, 'Fine due', _rupees(p['fineDue'])),
        if (_transportEnabled()) ...[
          _line(context, 'Transport received', _rupees(t['vanReceived'])),
          _line(context, 'Transport due', _rupees(p['vanDue'])),
        ],
        if (_prevBalanceDue > 0)
          _line(context, 'Previous balance', _rupees(_prevBalanceDue)),
        const Divider(),
        _line(context, 'Total due', _rupees(p['totalPayable']), bold: true),
      ]),
    );
  }

  List<Widget> _history(BuildContext context) {
    if (transactionHistory.isEmpty) {
      return [
        ..._switcher(),
        if (loading)
          const Skeleton(count: 5, height: 96)
        else if (error != null)
          ErrorState(error!, onRetry: _loadFamilyAndActive)
        else
          const EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'No payments yet',
              message: 'Payments and their receipts appear here.'),
      ];
    }
    final rows = [
      for (final e in transactionHistory)
        if (_asMap(e) case final Map<String, dynamic> m) m
    ]..sort((a, b) => (_extractTxnDate(b) ?? DateTime(0))
        .compareTo(_extractTxnDate(a) ?? DateTime(0)));
    String month(Map<String, dynamic> r) {
      final d = _extractTxnDate(r)?.toLocal();
      return d == null ? 'Undated' : DateFormat('MMMM yyyy').format(d);
    }

    return [
      ..._switcher(),
      for (var i = 0; i < rows.length; i++) ...[
        if (i == 0 || month(rows[i]) != month(rows[i - 1]))
          SectionTitle(month(rows[i])),
        _receipt(context, rows[i]),
      ],
    ];
  }

  Widget _receipt(BuildContext context, Map<String, dynamic> r) {
    final mode = _extractPaymentMode(r);
    final slip = _extractSlipId(r);
    final busy = _slipDownloading[slip] ?? false;
    final facts = {
      'Receipt no.': slip,
      'Serial': _extractSerial(r),
      'Order ID': _extractOrderId(r),
      'Transaction ID': _extractTxnId(r),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_extractFeeHeading(r), style: context.text.titleSmall),
                    Text(J.dayTime(_extractTxnDate(r)?.toLocal()),
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                  ]),
            ),
            if (mode.isNotEmpty)
              StatusPill(J.humanize(mode),
                  tone: mode.toUpperCase() == 'ONLINE'
                      ? Tone.info
                      : Tone.neutral),
          ]),
          const SizedBox(height: Space.s),
          _line(context, 'Fee received', _rupees(r['Fee_Recieved']),
              bold: true),
          if (_num(r['VanFee']) > 0)
            _line(context, 'Transport', _rupees(r['VanFee'])),
          if (_txnFine(r) > 0) _line(context, 'Fine', _rupees(_txnFine(r))),
          if (_num(r['Concession']) > 0)
            _line(context, 'Concession', _rupees(r['Concession'])),
          for (final f in facts.entries)
            if (f.value.isNotEmpty)
              Text('${f.key}: ${f.value}',
                  style: context.text.bodySmall
                      ?.copyWith(color: context.tpis.textSoft)),
          if (slip.isNotEmpty) ...[
            const SizedBox(height: Space.s),
            Wrap(spacing: Space.s, children: [
              TextButton.icon(
                  onPressed: busy ? null : () => _openSlip(slip),
                  icon: const Icon(Icons.receipt_long_rounded),
                  label: Text(busy ? 'Please wait…' : 'Open receipt')),
              TextButton.icon(
                  onPressed: busy ? null : () => _downloadSlipToDevice(slip),
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Save')),
            ]),
          ],
        ]),
      ),
    );
  }
}
