import 'package:flutter/material.dart';

import '../../auth/role_manager.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import '../../services/role_dashboard_api.dart';
import '../../widgets/admin_module_widgets.dart';

/// A figure on the Home tab. A null [value] means the server did not provide
/// it; it is then left out rather than shown as zero.
class HomeStat {
  final String label;
  final String value;
  final IconData icon;
  final String? route;
  final String? helper;
  const HomeStat(this.label, this.value, this.icon, {this.route, this.helper});
}

class HomeData {
  final List<HomeStat> stats;

  /// True when at least one source failed, so the page can say so.
  final bool partial;
  const HomeData(this.stats, {this.partial = false});
}

typedef _Load = Future<HomeStat?> Function();

/// Live figures for a role. Each source is independent: one failing endpoint
/// does not empty the dashboard.
Future<HomeData> loadHome(String role) async {
  final r = AppRoles.normalize(role);
  switch (r) {
    case AppRoles.superadmin || AppRoles.admin:
      return _legacy(RoleDashboardApi.superadmin(), const {
        'user': '/users',
        'class': '/classes',
        'section': '/sections',
        'collect': '/reports/day-wise',
        'due': '/student-due',
        'session': '/sessions',
      });
    case AppRoles.accounts:
      return _legacy(RoleDashboardApi.accounts(), const {
        'collect': '/reports/day-wise',
        'due': '/student-due',
        'cancel': '/cancelled-transactions',
        'concession': '/reports/concession',
        'receipt': '/reports/day-wise',
      });
    case AppRoles.hr:
      return _legacy(RoleDashboardApi.hr(), const {
        'leave': '/hr/leave-requests',
        'employee': '/employees',
        'present': '/employee-attendance',
        'absent': '/employee-attendance',
      });
    case AppRoles.transport:
      return _legacy(RoleDashboardApi.transport(), const {
        'bus': '/buses',
        'route': '/transportations',
        'student': '/student-transport-assignments',
        'staff': '/transport-staff',
      });
    case AppRoles.examination:
      return _legacy(RoleDashboardApi.examination(), const {
        'mark': '/marks-access-management',
        'scheme': '/exam-schemes',
        'format': '/report-card-formats',
        'exam': '/exams',
      });
    case AppRoles.principal || AppRoles.coordinator:
      return _command();
    case AppRoles.student:
      return _all(_studentLoads);
    case AppRoles.teacher || AppRoles.departmentHod:
      return _all(_teacherLoads);
    case AppRoles.librarian:
      return _library();
    case AppRoles.inventoryAdmin ||
          AppRoles.storeIncharge ||
          AppRoles.labIncharge:
      return _inventory();
    case AppRoles.frontoffice:
      return _all([
        () => _count('Passes out now', '/gate-pass', Icons.logout_rounded,
            route: '/gate-pass', query: {'status': 'OUT', 'limit': '200'}),
        () => _count('Visitors today', '/visitors', Icons.badge_rounded,
            route: '/visitors', query: {'date': J.iso(DateTime.now())}),
      ]);
    case AppRoles.admission:
      return _admission();
    default:
      return const HomeData([]);
  }
}

Future<HomeData> _all(List<_Load> loads) async {
  var failed = false;
  final stats = await Future.wait([
    for (final l in loads)
      () async {
        try {
          return await l();
        } catch (_) {
          failed = true;
          return null;
        }
      }()
  ]);
  return HomeData(stats.whereType<HomeStat>().toList(), partial: failed);
}

Future<HomeStat?> _count(String label, String path, IconData icon,
    {String? route, Map<String, String>? query}) async {
  final rows = J.rows(await Api.get(path, query),
      const ['data', 'rows', 'items', 'results', 'visitors']);
  return HomeStat(label, '${rows.length}', icon, route: route);
}

Future<HomeData> _legacy(
    Future<AdminDashboardPayload> source, Map<String, String> routes) async {
  final p = await source;
  return HomeData([
    for (final m in p.metrics ?? const <AdminMetric>[])
      HomeStat(m.label, m.value, m.icon,
          helper: m.helper.length > 32 ? null : m.helper,
          route: routes.entries
              .where((e) => m.label.toLowerCase().contains(e.key))
              .map((e) => e.value)
              .firstOrNull)
  ]);
}

final List<_Load> _studentLoads = [
  () async {
    final rows = J.rows(await Api.get('/attendance/student/me'));
    if (rows.isEmpty) return null;
    var present = 0.0, counted = 0;
    for (final r in rows) {
      final s = J.token(r, 'status');
      if (s.contains('holiday') || s.isEmpty) continue;
      counted++;
      if (s == 'present' || s == 'late') present++;
      if (s.contains('half')) present += .5;
    }
    if (counted == 0) return null;
    return HomeStat(
        'Attendance',
        '${(present / counted * 100).toStringAsFixed(1)}%',
        Icons.event_available_rounded,
        route: '/attendance',
        helper: '$counted marked days');
  },
  () async {
    final root = await Api.get('/diaries/student/feed/list', {
      'page': 1,
      'pageSize': 1,
      'onlyUnacknowledged': true,
    });
    final n = J.number(
        J.map(root), 'total|pagination.total|meta.total|count|totalItems');
    return n == null
        ? null
        : HomeStat(
            'Diary to acknowledge', '${n.toInt()}', Icons.menu_book_rounded,
            route: '/diaries');
  },
  () => _count(
      'Assignments', '/student-assignments/student', Icons.description_rounded,
      route: '/assignments'),
];

final List<_Load> _teacherLoads = [
  _inbox,
  () async {
    final root =
        await Api.get('/period-class-teacher-subject/timetable-teacher');
    final today = const [
      'monday', 'tuesday', 'wednesday', 'thursday', 'friday', //
      'saturday', 'sunday'
    ][DateTime.now().weekday - 1];
    final rows = J.rows(root, const ['data', 'timetable', 'rows', 'records']);
    if (rows.isEmpty) return null;
    final n = rows.where((r) => J.token(r, 'day|day_of_week') == today).length;
    return HomeStat('Periods today', '$n', Icons.view_timeline_rounded,
        route: '/teacher-timetable-display');
  },
];

Future<HomeStat?> _inbox() async {
  final root = J.map(await Api.get('/action-inbox/count'));
  final n = J.number(root, 'count|total|data.count|data.total|pending');
  return n == null
      ? null
      : HomeStat('Waiting for me', '${n.toInt()}', Icons.inbox_rounded,
          route: '/action-inbox');
}

Future<HomeData> _command() async {
  final j = J.map(await Api.get('/command-center/summary'));
  HomeStat? pick(String label, String key, IconData icon, String route,
      {String suffix = ''}) {
    final n = J.number(j, key);
    return n == null
        ? null
        : HomeStat(
            label,
            '${n == n.roundToDouble() ? n.toInt() : n.toStringAsFixed(1)}$suffix',
            icon,
            route: route);
  }

  return HomeData([
    pick('Students present', 'attendance.students.present_of_marked_percent',
        Icons.school_rounded, '/command-center',
        suffix: '%'),
    pick('Attendance marked', 'attendance.students.marking_coverage_percent',
        Icons.fact_check_rounded, '/command-center',
        suffix: '%'),
    pick('Staff present', 'attendance.staff.present_of_marked_percent',
        Icons.groups_rounded, '/command-center',
        suffix: '%'),
    pick('Action items', 'headline.actionable_items', Icons.inbox_rounded,
        '/action-inbox'),
    pick('Exams today', 'academic.exams_today', Icons.quiz_rounded,
        '/exam-schedules'),
    pick('Buses active', 'transport.buses_active', Icons.directions_bus_rounded,
        '/live-bus-tracking'),
  ].whereType<HomeStat>().toList());
}

Future<HomeData> _library() async {
  final j = J.map(await Api.get('/api/library/dashboard'));
  return HomeData([
    for (final (label, key, icon, route) in const [
      ('Books', 'books', Icons.menu_book_rounded, '/library/books'),
      (
        'Available copies',
        'availableCopies',
        Icons.check_circle_rounded,
        '/library/reports'
      ),
      ('Issued', 'issuedCopies', Icons.outbox_rounded, '/library/issue-return'),
      ('Overdue', 'overdueIssues', Icons.error_rounded, '/library/fines'),
    ])
      if (J.number(j, 'totals.$key') case final double n)
        HomeStat(label, '${n.toInt()}', icon, route: route)
  ]);
}

Future<HomeData> _inventory() async {
  final rows = J.rows(await Api.get('/api/inventory/stock-report'));
  return HomeData([
    HomeStat('Items', '${rows.length}', Icons.inventory_2_rounded,
        route: '/inventory/items'),
    HomeStat(
        'Low stock',
        '${rows.where((r) => J.truthy(r['is_low_stock'])).length}',
        Icons.warning_amber_rounded,
        route: '/inventory/stock-report'),
  ]);
}

Future<HomeData> _admission() async {
  final rows = J.rows(await Api.get('/enquiries'));
  final now = DateTime.now();
  final open = rows.where((r) => J.token(r, 'status') == 'open').toList();
  return HomeData([
    HomeStat('Open enquiries', '${open.length}', Icons.contact_phone_rounded,
        route: '/enquiries'),
    HomeStat(
        'Follow-ups due',
        '${open.where((r) {
          final d = J.date(r['next_follow_up_at']);
          return d != null && !d.isAfter(now);
        }).length}',
        Icons.phone_callback_rounded,
        route: '/enquiries'),
  ]);
}
