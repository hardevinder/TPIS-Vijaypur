import '../notifications/notifications_page.dart';
import '../profile/profile_tab.dart';
import '../resources/resource_spec.dart';
import '../search/search_page.dart';
import '../shell/app_router.dart';
import '../tasks/tasks_page.dart';

/// Dedicated screens for workflows that are more than a list of records.
/// Roles come from the web route guards.
final Map<String, AppPage> customPages = {
  '/notifications':
      AppPage(everyMobileRole, (_, __) => const NotificationsPage()),
  '/settings': AppPage(everyMobileRole, (_, __) => const SettingsPage()),
  '/profile': AppPage(everyMobileRole, (_, __) => const ProfileTab()),
  '/search': AppPage(everyMobileRole, (_, __) => const SearchPage()),
  '/my-tasks': AppPage(everyMobileRole, (_, __) => const TasksPage()),
};
