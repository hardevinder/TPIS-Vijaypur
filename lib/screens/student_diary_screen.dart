import 'package:studentapp_new/core/session/session_vault.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/constants.dart';

class StudentDiaryScreen extends StatefulWidget {
  final String? initialDiaryId;

  const StudentDiaryScreen({super.key, this.initialDiaryId});

  @override
  State<StudentDiaryScreen> createState() => _StudentDiaryScreenState();
}

class _StudentDiaryScreenState extends State<StudentDiaryScreen>
    with WidgetsBindingObserver {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> diaryList = [];
  int? expandedIndex;
  bool _showHistory = false;
  bool _historyLoading = false;
  bool _historyHasMore = true;
  String? _historyError;
  int _historyPage = 0;
  static const int _historyPageSize = 20;
  List<Map<String, dynamic>> _historyEntries = [];
  DateTime? _historyDate;
  String? _historyAdmission;

  Timer? _pollTimer;
  final Duration _pollInterval = const Duration(seconds: 60);

  bool _isFetching = false;
  DateTime? _lastFetchAt;

  List<Map<String, dynamic>> students = [];
  String? activeAdmission;
  String? loggedInAdmission;
  final Set<String> _acknowledgingDiaryIds = <String>{};
  bool _initialDiaryOpened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _loadFamily().then((_) {
      _fetchDiaries();
      _startPolling();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _fetchDiaries(force: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopPolling();
    }
  }

  void _startPolling() {
    _stopPolling();
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (!mounted) return;
      _fetchDiaries();
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.toLowerCase().trim();
      return v == 'true' || v == '1' || v == 'yes';
    }
    return false;
  }

  String _normalizeAdmission(dynamic value) {
    return (value == null) ? '' : value.toString().trim();
  }

  bool _isDiaryAcknowledged(Map<String, dynamic> d) {
    if (_asBool(d['acknowledged'])) return true;
    if (_asBool(d['isAcknowledged'])) return true;
    if (_asBool(d['is_acknowledged'])) return true;
    if (_asBool(d['studentAcknowledged'])) return true;
    if (_asBool(d['student_acknowledged'])) return true;
    if (_asBool(d['acknowledgedByMe'])) return true;

    final currentAdmission = _normalizeAdmission(activeAdmission);
    final acknowledgements = d['acknowledgements'];

    if (acknowledgements is List) {
      for (final item in acknowledgements) {
        if (item is Map) {
          final ackMap = Map<String, dynamic>.from(item);

          final admission = _normalizeAdmission(
            ackMap['admission_number'] ??
                ackMap['admissionNumber'] ??
                ackMap['studentAdmission'] ??
                ackMap['username'],
          );

          if (currentAdmission.isNotEmpty &&
              admission.isNotEmpty &&
              admission == currentAdmission) {
            return true;
          }

          if (_asBool(ackMap['acknowledged']) ||
              _asBool(ackMap['isAcknowledged']) ||
              _asBool(ackMap['is_acknowledged'])) {
            return true;
          }
        }
      }
    }

    return false;
  }

  void _markDiaryAcknowledgedLocally(String id) {
    diaryList = diaryList.map((item) {
      final itemId = _safeStr(item['id']);
      if (itemId != id) return item;

      final updated = Map<String, dynamic>.from(item);
      updated['acknowledged'] = true;
      updated['isAcknowledged'] = true;
      updated['is_acknowledged'] = true;
      updated['studentAcknowledged'] = true;
      updated['student_acknowledged'] = true;
      updated['acknowledgedByMe'] = true;

      final currentAdmission = _normalizeAdmission(activeAdmission);
      final existingAcks = updated['acknowledgements'];

      if (currentAdmission.isNotEmpty) {
        final ackList = existingAcks is List
            ? List<Map<String, dynamic>>.from(
                existingAcks.map((e) => Map<String, dynamic>.from(e as Map)),
              )
            : <Map<String, dynamic>>[];

        final alreadyExists = ackList.any((ack) {
          final admission = _normalizeAdmission(
            ack['admission_number'] ??
                ack['admissionNumber'] ??
                ack['studentAdmission'] ??
                ack['username'],
          );
          return admission == currentAdmission;
        });

        if (!alreadyExists) {
          ackList.add({
            'admission_number': currentAdmission,
            'acknowledged': true,
          });
        }

        updated['acknowledgements'] = ackList;
      }

      return updated;
    }).toList();
  }

  Future<void> _loadFamily() async {
    final prefs = await SharedPreferences.getInstance();
    final storedFamily = prefs.getString('family');
    final storedActive = prefs.getString('activeStudentAdmission');
    final storedLogged = prefs.getString('username');

    List<Map<String, dynamic>> famList = [];

    if (storedFamily != null) {
      try {
        final parsed = json.decode(storedFamily);
        if (parsed is Map) {
          if (parsed['student'] != null) {
            famList.add(
              Map<String, dynamic>.from(parsed['student'])..['isSelf'] = true,
            );
          }
          if (parsed['siblings'] is List) {
            famList.addAll(
              List<Map<String, dynamic>>.from(parsed['siblings']),
            );
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      students = famList;
      activeAdmission = storedActive ?? storedLogged;
      loggedInAdmission = storedLogged;
    });
  }

  Future<void> _handleStudentSwitch(String admission) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('activeStudentAdmission', admission);

    if (!mounted) return;
    setState(() {
      activeAdmission = admission;
      expandedIndex = null;
      _showHistory = false;
      _resetHistory();
    });

    _fetchDiaries(force: true);
  }

  void _resetHistory() {
    _historyEntries = [];
    _historyPage = 0;
    _historyHasMore = true;
    _historyError = null;
    _historyLoading = false;
    _historyAdmission = null;
    expandedIndex = null;
  }

  Future<void> _loadHistory({bool reset = false}) async {
    if (_historyLoading) return;
    if (!reset && !_historyHasMore) return;
    if (reset) setState(_resetHistory);

    final prefs = await SharedPreferences.getInstance();
    final token = SessionVault.token;
    final loggedIn = prefs.getString('username');
    final active = prefs.getString('activeStudentAdmission') ?? loggedIn;
    final admissionKey = active ?? '';
    final requestedPage = _historyPage + 1;
    final dateFilter = _historyDate;
    final switchedStudent =
        active != null && loggedIn != null && active != loggedIn;
    final endpoint = switchedStudent
        ? '$baseUrl/diaries/by-admission/${Uri.encodeComponent(active)}'
        : '$baseUrl/diaries/student/feed/list';
    final params = <String, String>{
      'page': '$requestedPage',
      'pageSize': '$_historyPageSize',
      'order': 'desc',
      if (dateFilter != null)
        'dateFrom': DateFormat('yyyy-MM-dd').format(dateFilter),
      if (dateFilter != null)
        'dateTo': DateFormat('yyyy-MM-dd').format(dateFilter),
    };

    setState(() {
      _historyLoading = true;
      _historyError = null;
    });
    try {
      final response = await http.get(
        Uri.parse(endpoint).replace(queryParameters: params),
        headers: {
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 20));
      if (!mounted || !_showHistory) return;
      if (response.statusCode != 200) {
        throw Exception('Could not load history (${response.statusCode})');
      }
      final decoded = json.decode(response.body);
      List<dynamic> items = [];
      dynamic pagination;
      if (decoded is List) {
        items = decoded;
      } else if (decoded is Map) {
        final data = decoded['data'];
        if (data is List) {
          items = data;
          pagination = decoded['pagination'];
        } else if (data is Map && data['items'] is List) {
          items = data['items'];
          pagination = data['pagination'] ?? decoded['pagination'];
        } else if (decoded['diaries'] is List) {
          items = decoded['diaries'];
          pagination = decoded['pagination'];
        }
      }

      // Ignore a response for a student or date the user has since changed.
      if (admissionKey !=
              (await SharedPreferences.getInstance())
                  .getString('activeStudentAdmission') &&
          admissionKey !=
              (await SharedPreferences.getInstance()).getString('username')) {
        return;
      }
      if (_historyDate != dateFilter) return;

      final rows = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final knownIds = _historyEntries.map((e) => '${e['id']}').toSet();
      final fresh = rows.where((row) => knownIds.add('${row['id']}')).toList();
      bool more = rows.length >= _historyPageSize && fresh.isNotEmpty;
      if (pagination is Map) {
        if (pagination['hasNextPage'] is bool) {
          more = pagination['hasNextPage'];
        } else if (pagination['hasMore'] is bool) {
          more = pagination['hasMore'];
        } else {
          final totalPages = int.tryParse('${pagination['totalPages']}');
          if (totalPages != null) more = requestedPage < totalPages;
          final total = int.tryParse('${pagination['total']}');
          if (total != null) {
            more = _historyEntries.length + fresh.length < total;
          }
        }
      }
      setState(() {
        _historyEntries.addAll(fresh);
        _historyPage = requestedPage;
        _historyHasMore = more && fresh.isNotEmpty;
        _historyAdmission = admissionKey;
      });
    } catch (e) {
      if (mounted) setState(() => _historyError = '$e');
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _selectHistoryDate() async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: _historyDate ?? DateTime.now(),
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (chosen == null || !mounted) return;
    setState(() => _historyDate = chosen);
    _loadHistory(reset: true);
  }

  Widget _buildHistory() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _selectHistoryDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(_historyDate == null
                      ? 'Filter by date'
                      : DateFormat.yMMMd().format(_historyDate!)),
                ),
              ),
              if (_historyDate != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Clear date filter',
                  onPressed: () {
                    setState(() => _historyDate = null);
                    _loadHistory(reset: true);
                  },
                  icon: const Icon(Icons.clear),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _loadHistory(reset: true),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
              itemCount: _historyEntries.length + 1,
              itemBuilder: (context, index) {
                if (index < _historyEntries.length) {
                  return _buildDiaryCard(_historyEntries[index], index,
                      history: true);
                }
                if (_historyLoading) {
                  return const Padding(
                    padding: EdgeInsets.all(22),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (_historyError != null) {
                  return Center(
                    child: TextButton.icon(
                      onPressed: () => _loadHistory(),
                      icon: const Icon(Icons.refresh),
                      label: Text('Retry: $_historyError'),
                    ),
                  );
                }
                if (_historyHasMore) {
                  return Center(
                    child: OutlinedButton.icon(
                      onPressed: () => _loadHistory(),
                      icon: const Icon(Icons.history),
                      label: const Text('Load older diaries'),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(_historyEntries.isEmpty
                        ? 'No diary entries for this selection'
                        : 'End of diary history'),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _fetchDiaries({bool force = false}) async {
    if (_isFetching) return;

    if (!force && _lastFetchAt != null) {
      final diff = DateTime.now().difference(_lastFetchAt!);
      if (diff.inSeconds < 3) return;
    }

    _isFetching = true;
    _lastFetchAt = DateTime.now();

    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = SessionVault.token;
      final loggedIn = prefs.getString('username');
      final active = prefs.getString('activeStudentAdmission') ?? loggedIn;

      String url = '$baseUrl/diaries/student/feed/list';
      if (active != null && loggedIn != null && active != loggedIn) {
        url = '$baseUrl/diaries/by-admission/$active';
      }

      final res = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final decoded = json.decode(res.body);

        List<Map<String, dynamic>> rows = [];
        if (decoded is Map && decoded['data'] is List) {
          rows = List<Map<String, dynamic>>.from(decoded['data']);
        } else if (decoded is List) {
          rows = List<Map<String, dynamic>>.from(decoded);
        }

        setState(() {
          diaryList = rows;
          error = null;
        });
        _openInitialDiaryIfAvailable();
      } else if (res.statusCode == 401) {
        setState(() => error = 'Unauthorized. Please login again.');
      } else {
        setState(() => error = 'Failed to load diaries (${res.statusCode})');
      }
    } catch (e, st) {
      debugPrint('Diary fetch error: $e\n$st');
      if (!mounted) return;
      setState(() => error = 'Error: $e');
    } finally {
      _isFetching = false;
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  void _openInitialDiaryIfAvailable() {
    if (_initialDiaryOpened) return;
    final targetId = (widget.initialDiaryId ?? '').trim();
    if (targetId.isEmpty) return;
    final index =
        diaryList.indexWhere((row) => _safeStr(row['id']) == targetId);
    if (index < 0) return;
    _initialDiaryOpened = true;
    final diary = diaryList[index];
    setState(() => expandedIndex = index);
    if (!_isDiaryAcknowledged(diary)) {
      _acknowledgeDiary(targetId);
    }
  }

  Future<void> _acknowledgeDiary(String id) async {
    if (id.isEmpty || _acknowledgingDiaryIds.contains(id)) return;

    setState(() {
      _acknowledgingDiaryIds.add(id);
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = SessionVault.token;
      final url = '$baseUrl/diaries/$id/ack';

      final res = await http.post(
        Uri.parse(url),
        headers: {
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (!mounted) return;

      if (res.statusCode == 200 || res.statusCode == 201) {
        setState(() {
          _markDiaryAcknowledgedLocally(id);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Acknowledged successfully')),
        );

        _fetchDiaries(force: true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed (${res.statusCode}) to acknowledge')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _acknowledgingDiaryIds.remove(id);
      });
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return dateStr;
    return DateFormat.yMMMd().add_jm().format(dt);
  }

  Color _typeTint(String type) {
    switch (type.toUpperCase()) {
      case 'HOMEWORK':
        return Colors.indigo;
      case 'REMARK':
        return Colors.orange;
      case 'ANNOUNCEMENT':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  Color _typeCardBg(String type) {
    switch (type.toUpperCase()) {
      case 'HOMEWORK':
        return Colors.indigo.shade50;
      case 'REMARK':
        return Colors.orange.shade50;
      case 'ANNOUNCEMENT':
        return Colors.green.shade50;
      default:
        return Colors.grey.shade50;
    }
  }

  IconData _typeIcon(String type) {
    switch (type.toUpperCase()) {
      case 'HOMEWORK':
        return Icons.menu_book_rounded;
      case 'REMARK':
        return Icons.warning_amber_rounded;
      case 'ANNOUNCEMENT':
        return Icons.campaign_rounded;
      default:
        return Icons.sticky_note_2_rounded;
    }
  }

  String _safeStr(dynamic v) => (v == null) ? '' : v.toString();

  Future<void> handleDownload(String rawUrl, String fileName) async {
    if (rawUrl.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file URL provided')),
      );
      return;
    }

    String finalUrl = rawUrl;
    if (!rawUrl.startsWith('http')) {
      finalUrl = baseUrl.replaceAll(RegExp(r'\/$'), '') +
          '/' +
          rawUrl.replaceAll(RegExp(r'^\/'), '');
    }

    try {
      final Directory dir = Platform.isAndroid
          ? (await getExternalStorageDirectory() ??
              await getApplicationDocumentsDirectory())
          : await getApplicationDocumentsDirectory();

      final saveDir = Directory('${dir.path}/StudentApp');
      if (!await saveDir.exists()) {
        await saveDir.create(recursive: true);
      }

      final safeName = fileName.trim().isEmpty ? 'Attachment' : fileName.trim();
      final savePath = '${saveDir.path}/$safeName';

      final dio = Dio();

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const DownloadProgressDialog(),
        );
      }

      final response = await dio.download(finalUrl, savePath);

      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
      }

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Text('✅ File downloaded'),
            content: Text('$safeName\n\nSaved to:\n${saveDir.path}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await OpenFilex.open(savePath);
                },
                child: const Text('Open'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: ${response.statusCode}')),
        );
      }
    } catch (e, st) {
      debugPrint('Download error: $e\n$st');
      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e')),
        );
      }
    }
  }

  Widget _buildAttachmentChip(Map<String, dynamic> a) {
    final url = _safeStr(
      a['url'] ?? a['fileUrl'] ?? a['filePath'] ?? a['file'] ?? a['path'],
    );
    final name = _safeStr(
      a['name'] ??
          a['originalName'] ??
          a['fileName'] ??
          a['filename'] ??
          (url.split('/').isNotEmpty ? url.split('/').last : 'Attachment'),
    );

    return ActionChip(
      avatar: const Icon(Icons.download_rounded, size: 18),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: Text(name, overflow: TextOverflow.ellipsis),
      ),
      onPressed: url.isEmpty ? null : () => handleDownload(url, name),
    );
  }

  Widget _buildStudentSwitcher() {
    if (students.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Wrap(
          spacing: 8,
          children: students.map((s) {
            final adm = _safeStr(s['admission_number']);
            final isActive = adm == (activeAdmission ?? '');
            final label = (s['isSelf'] == true ? 'Me • ' : '') +
                (_safeStr(s['name']).isNotEmpty ? _safeStr(s['name']) : adm);

            return ChoiceChip(
              selected: isActive,
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(label, overflow: TextOverflow.ellipsis),
              ),
              onSelected: (_) => _handleStudentSwitch(adm),
              selectedColor: Colors.indigo.shade600,
              labelStyle: TextStyle(
                color: isActive ? Colors.white : Colors.indigo.shade700,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(color: Colors.indigo.shade200),
              backgroundColor: Colors.white,
              showCheckmark: false,
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildTopSummary() {
    final last =
        _lastFetchAt == null ? null : DateFormat.Hm().format(_lastFetchAt!);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Diaries',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.indigo.shade800,
              ),
            ),
          ),
          if (last != null)
            Text(
              'Updated $last',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => _fetchDiaries(force: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 140),
        Center(child: Text('No diary entries found')),
        SizedBox(height: 140),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 40, color: Colors.redAccent),
            const SizedBox(height: 10),
            Text(
              error ?? 'Something went wrong',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.red, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _fetchDiaries(force: true),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiaryCard(Map<String, dynamic> d, int index,
      {bool history = false}) {
    final type = _safeStr(d['type']).isEmpty ? 'NOTE' : _safeStr(d['type']);
    final isExpanded = expandedIndex == index;
    final diaryId = _safeStr(d['id']);
    final isAcking = _acknowledgingDiaryIds.contains(diaryId);
    final isAcknowledged = _isDiaryAcknowledged(d);

    final title =
        _safeStr(d['title']).isEmpty ? 'Untitled' : _safeStr(d['title']);
    final content = _safeStr(d['content']);
    final dateStr = _formatDate(_safeStr(d['date']));

    final attachments = (d['attachments'] is List)
        ? List<Map<String, dynamic>>.from(d['attachments'])
        : <Map<String, dynamic>>[];

    final tint = _typeTint(type);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 2,
      color: _typeCardBg(type),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (!mounted) return;

          final openingNow = !isExpanded;

          setState(() {
            expandedIndex = isExpanded ? null : index;
          });

          if (openingNow &&
              !isAcknowledged &&
              !isAcking &&
              diaryId.isNotEmpty) {
            _acknowledgeDiary(diaryId);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: Icon(_typeIcon(type), color: tint),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              label: Text(
                                type.toUpperCase(),
                                style: const TextStyle(fontSize: 11),
                              ),
                              labelStyle: TextStyle(
                                color: tint,
                                fontWeight: FontWeight.w800,
                              ),
                              backgroundColor: Colors.white,
                              side: BorderSide(color: tint.withOpacity(0.25)),
                            ),
                            if (isAcknowledged)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                avatar: const Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                label: const Text(
                                  'Acknowledged',
                                  style: TextStyle(fontSize: 11),
                                ),
                                labelStyle: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w800,
                                ),
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.green.withOpacity(0.25),
                                ),
                              ),
                            if (dateStr.isNotEmpty)
                              Text(
                                dateStr,
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.black54,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AnimatedCrossFade(
                firstChild: Text(
                  content.length > 140
                      ? '${content.substring(0, 140)}…'
                      : content,
                  style: const TextStyle(color: Colors.black87),
                ),
                secondChild: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(content,
                        style: const TextStyle(color: Colors.black87)),
                    if (attachments.isNotEmpty) const SizedBox(height: 10),
                    if (attachments.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            attachments.map(_buildAttachmentChip).toList(),
                      ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isAcknowledged
                                  ? Colors.green.shade600
                                  : Colors.indigo.shade700,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: isAcknowledged
                                  ? Colors.green.shade600
                                  : Colors.indigo.shade400,
                              disabledForegroundColor: Colors.white,
                              elevation: 1,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed:
                                isAcking || isAcknowledged || diaryId.isEmpty
                                    ? null
                                    : () => _acknowledgeDiary(diaryId),
                            icon: isAcking
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    isAcknowledged
                                        ? Icons.verified_rounded
                                        : Icons.check_circle_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                            label: Text(
                              isAcking
                                  ? 'Acknowledging...'
                                  : isAcknowledged
                                      ? 'Acknowledged'
                                      : 'Acknowledge',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () {
                            if (!mounted) return;
                            setState(() => expandedIndex = null);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.indigo.shade700,
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
                crossFadeState: isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 220),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_showHistory ? 'Diary History' : 'Student Diaries'),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() {
                _showHistory = !_showHistory;
                expandedIndex = null;
              });
              if (_showHistory && _historyEntries.isEmpty) {
                _loadHistory();
              }
            },
            icon: Icon(_showHistory ? Icons.today : Icons.history,
                color: Colors.white),
            label: Text(_showHistory ? 'Recent' : 'History',
                style: const TextStyle(color: Colors.white)),
          ),
        ],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildStudentSwitcher(),
            if (!_showHistory) _buildTopSummary(),
            if (_showHistory)
              Expanded(child: _buildHistory())
            else
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : (error != null)
                        ? _buildError()
                        : RefreshIndicator(
                            onRefresh: () => _fetchDiaries(force: true),
                            child: diaryList.isEmpty
                                ? _buildEmpty()
                                : ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 0, 12, 12),
                                    itemCount: diaryList.length,
                                    itemBuilder: (context, index) {
                                      final d = diaryList[index];
                                      return _buildDiaryCard(d, index);
                                    },
                                  ),
                          ),
              ),
          ],
        ),
      ),
    );
  }
}

class DownloadProgressDialog extends StatelessWidget {
  const DownloadProgressDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: const Padding(
        padding: EdgeInsets.all(18),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Expanded(child: Text('Downloading...')),
          ],
        ),
      ),
    );
  }
}
