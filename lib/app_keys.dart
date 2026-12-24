import 'core/network/load_failures.dart';
import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Name of the page on top, used to hide the chat button where it would cover
/// the page's own controls.
final ValueNotifier<String?> currentRouteName = ValueNotifier<String?>(null);

class RouteNameObserver extends NavigatorObserver {
  void _set(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    LoadFailures.clear();
    final name = route.settings.name;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      currentRouteName.value = name;
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(previousRoute);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(previousRoute);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _set(newRoute);
}
