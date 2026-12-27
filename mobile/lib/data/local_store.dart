import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/hydration.dart';

abstract class KeyValueStore {
  String? getString(String key);
  int? getInt(String key);
  bool? getBool(String key);
  Future<void> setString(String key, String value);
  Future<void> setInt(String key, int value);
  Future<void> setBool(String key, bool value);
  Future<void> remove(String key);
}

class MemoryStore implements KeyValueStore {
  final _values = <String, Object>{};

  @override
  String? getString(String key) => _values[key] as String?;
  @override
  int? getInt(String key) => _values[key] as int?;
  @override
  bool? getBool(String key) => _values[key] as bool?;
  @override
  Future<void> setString(String key, String value) async => _values[key] = value;
  @override
  Future<void> setInt(String key, int value) async => _values[key] = value;
  @override
  Future<void> setBool(String key, bool value) async => _values[key] = value;
  @override
  Future<void> remove(String key) async => _values.remove(key);
}

class PreferencesStore implements KeyValueStore {
  PreferencesStore(this._prefs);
  final SharedPreferences _prefs;

  static Future<PreferencesStore> open() async =>
      PreferencesStore(await SharedPreferences.getInstance());

  @override
  String? getString(String key) => _prefs.getString(key);
  @override
  int? getInt(String key) => _prefs.getInt(key);
  @override
  bool? getBool(String key) => _prefs.getBool(key);
  @override
  Future<void> setString(String key, String value) => _prefs.setString(key, value);
  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);
  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);
  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class AppPrefs extends ChangeNotifier {
  AppPrefs(this._store);

  final KeyValueStore _store;
  static const goalKey = 'hydrate.goal_ml';
  static const notifyKey = 'hydrate.notifications';
  static const startKey = 'hydrate.start_min';
  static const endKey = 'hydrate.end_min';
  static const intervalKey = 'hydrate.interval_min';

  int goalMl = 2200;
  bool notifications = true;
  int startMin = 8 * 60;
  int endMin = 21 * 60 + 30;
  int intervalMin = 45;

  void load() {
    goalMl = clampGoal(_store.getInt(goalKey) ?? goalMl);
    notifications = _store.getBool(notifyKey) ?? notifications;
    startMin = _store.getInt(startKey) ?? startMin;
    endMin = _store.getInt(endKey) ?? endMin;
    intervalMin = _store.getInt(intervalKey) ?? intervalMin;
    notifyListeners();
  }

  Future<void> setGoal(int ml) async {
    goalMl = clampGoal(ml);
    await _store.setInt(goalKey, goalMl);
    notifyListeners();
  }

  Future<void> setNotifications(bool value) async {
    notifications = value;
    await _store.setBool(notifyKey, value);
    notifyListeners();
  }

  Future<void> setSchedule({
    int? start,
    int? end,
    int? interval,
  }) async {
    if (start != null && start >= 0 && start <= 1439) startMin = start;
    if (end != null && end >= 0 && end <= 1439) endMin = end;
    if (interval != null && interval >= 1 && interval <= 240) {
      intervalMin = interval;
    }
    await _store.setInt(startKey, startMin);
    await _store.setInt(endKey, endMin);
    await _store.setInt(intervalKey, intervalMin);
    notifyListeners();
  }
}

class DrinkLog extends ChangeNotifier {
  DrinkLog(this._store) : history = DrinkHistory();

  final KeyValueStore _store;
  final DrinkHistory history;
  static const historyKey = 'hydrate.history';

  void load() {
    final raw = _store.getString(historyKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final item in decoded) {
        final record = DrinkRecord.fromJson(item);
        if (record != null) history.add(record);
      }
    } on FormatException {
      /* Keep an empty log rather than crashing on a bad save. */
    }
    notifyListeners();
  }

  Future<bool> add(DrinkRecord record) async {
    if (!history.add(record)) return false;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> _persist() => _store.setString(
    historyKey,
    jsonEncode(history.records.map((record) => record.toJson()).toList()),
  );
}
