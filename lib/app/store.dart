import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Set in main() once the saved values are loaded.
final storeProvider = Provider<Store>((ref) => throw UnimplementedError());

/// Everything the app remembers, on this phone only.
class Store {
  Store(this._prefs);

  final SharedPreferences _prefs;

  String? text(String key) => _prefs.getString(key);
  bool flag(String key, {bool orElse = false}) => _prefs.getBool(key) ?? orElse;
  int number(String key) => _prefs.getInt(key) ?? 0;
  List<String> list(String key) => _prefs.getStringList(key) ?? const [];

  Future<void> setText(String key, String value) =>
      _prefs.setString(key, value);
  Future<void> setFlag(String key, bool value) => _prefs.setBool(key, value);
  Future<void> setList(String key, List<String> value) =>
      _prefs.setStringList(key, value);
  Future<void> add(String key, [int by = 1]) =>
      _prefs.setInt(key, number(key) + by);
  Future<void> remove(String key) => _prefs.remove(key);

  /// A saved game, or null if there is none or it cannot be read.
  Map<String, dynamic>? json(String key) {
    final raw = text(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on Object {
      return null;
    }
  }

  Future<void> setJson(String key, Map<String, dynamic> value) =>
      setText(key, jsonEncode(value));
}
