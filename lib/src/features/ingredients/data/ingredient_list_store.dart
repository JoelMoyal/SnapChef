import 'package:shared_preferences/shared_preferences.dart';

/// Keeps each user's ingredient list between app launches, so their kitchen
/// is still there next time. Stored on the device only.
abstract interface class IngredientListStore {
  /// The names saved for [userId], newest first; empty when there are none.
  Future<List<String>> load(String userId);

  Future<void> save(String userId, List<String> names);
}

/// Stores lists in the platform's key-value storage (UserDefaults on iOS,
/// SharedPreferences on Android).
class SharedPreferencesIngredientListStore implements IngredientListStore {
  SharedPreferencesIngredientListStore([this._injected]);

  final SharedPreferencesAsync? _injected;

  // Created on first use: it needs the platform plugin, which tests lack.
  late final _preferences = _injected ?? SharedPreferencesAsync();

  static String _key(String userId) => 'ingredients.$userId';

  @override
  Future<List<String>> load(String userId) async =>
      await _preferences.getStringList(_key(userId)) ?? const [];

  @override
  Future<void> save(String userId, List<String> names) async =>
      _preferences.setStringList(_key(userId), names);
}

/// In-memory store for tests.
class MemoryIngredientListStore implements IngredientListStore {
  final lists = <String, List<String>>{};

  @override
  Future<List<String>> load(String userId) async => lists[userId] ?? const [];

  @override
  Future<void> save(String userId, List<String> names) async {
    lists[userId] = List.of(names);
  }
}
