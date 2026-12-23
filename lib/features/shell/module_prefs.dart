import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Favourite and recent modules, per user and role. Only route names are
/// stored. Removed at sign-out with the rest of the user's data.
class ModulePrefs extends ChangeNotifier {
  ModulePrefs._();
  static final instance = ModulePrefs._();
  static const maxRecents = 8;

  String _scope = '';
  List<String> favourites = [];
  List<String> recents = [];

  Future<void> load(String userId, String role) async {
    _scope = 'modules.$userId.$role';
    final p = await SharedPreferences.getInstance();
    favourites = p.getStringList('$_scope.fav') ?? [];
    recents = p.getStringList('$_scope.recent') ?? [];
    notifyListeners();
  }

  bool isFavourite(String route) => favourites.contains(route);

  Future<void> toggle(String route) async {
    favourites.contains(route)
        ? favourites.remove(route)
        : favourites.add(route);
    notifyListeners();
    await _save('fav', favourites);
  }

  Future<void> visited(String route) async {
    recents
      ..remove(route)
      ..insert(0, route);
    if (recents.length > maxRecents) recents.length = maxRecents;
    notifyListeners();
    await _save('recent', recents);
  }

  Future<void> _save(String key, List<String> v) async =>
      (await SharedPreferences.getInstance()).setStringList('$_scope.$key', v);
}
