import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bottle_ble_controller.dart';
import 'bottle_protocol.dart';

/// Date-only UTC objects represent calendar days in the *bottle's* fixed offset.
/// Never assign a device total to the phone's date or interpolate missed days.
DateTime? bottleDay(BottleStatus s) {
  final epoch = s.data['epoch'];
  final offset = s.data['tz_min'];
  if (!s.flag('clock_valid') ||
      epoch is! int ||
      epoch < 1700000000 ||
      epoch > 4102444800 ||
      offset is! int ||
      offset < -720 ||
      offset > 840 ||
      offset % 15 != 0) {
    return null;
  }
  final local = DateTime.fromMillisecondsSinceEpoch(
    (epoch + offset * 60) * 1000,
    isUtc: true,
  );
  return DateTime.utc(local.year, local.month, local.day);
}

int? dailyTotal(BottleStatus s) {
  final n = s.number('today_ml');
  return n != null && n.isFinite && n >= 0 ? n.round() : null;
}

/// Keeps one explicitly selected bottle's latest observed daily totals.
/// No event summation, no background BLE and no automatic reconnect.
class LocalProgress extends ChangeNotifier {
  LocalProgress(this._store) {
    try {
      final raw = _store?.getString(_key);
      if (raw == null) return;
      final doc = jsonDecode(raw) as Map<String, dynamic>;
      final goal = doc['goal'];
      if (goal is int && goal > 0 && goal <= 99999) goalMl = goal;
      final id = doc['id'];
      if (id is! String || id.isEmpty) return;
      final values = doc['days'] as Map<String, dynamic>;
      for (final entry in values.entries) {
        final date = DateTime.tryParse(entry.key);
        final ml = entry.value;
        if (date != null && date.isUtc && ml is int && ml >= 0) {
          _days[date] = ml;
        }
      }
      deviceId = id;
      _trim();
    } catch (_) {
      _days.clear();
      problem = 'Could not read saved progress. Save a new goal or start history again.';
    }
  }
  static const _key = 'bottle.progress.v1';
  final SharedPreferences? _store;
  bool get available => _store != null;
  int? goalMl;
  String? deviceId;
  String? problem;
  final Map<DateTime, int> _days = {};
  DateTime? get lastDay =>
      _days.isEmpty ? null : _days.keys.reduce((a, b) => a.isAfter(b) ? a : b);
  int? total(DateTime day) => _days[day];
  Future<void> _pending = Future.value();
  bool _disposed = false;
  void setGoal(int? ml) {
    if (ml != null && (ml <= 0 || ml > 99999)) {
      throw RangeError.range(ml, 1, 99999);
    }
    goalMl = ml;
    _save();
  }

  void track(String? id) {
    if (deviceId != id) _days.clear();
    deviceId = id;
    _save();
  }

  void observe(BottleBleController c) {
    final s = c.snapshot;
    if (deviceId == null ||
        deviceId != c.connected?.id ||
        c.connecting ||
        c.stale ||
        s == null ||
        s.number('protocol') != 2 ||
        !s.flag('ready') ||
        s.flag('storage_fault')) {
      return;
    }
    final date = bottleDay(s);
    final value = dailyTotal(s);
    if (date == null ||
        value == null ||
        (date == lastDay && _days[date] == value)) {
      return;
    }
    // A corrected clock can move backwards. Remove dates that no longer exist.
    _days.removeWhere((day, _) => day.isAfter(date));
    _days[date] = value;
    _trim();
    _save();
  }

  void _trim() {
    final last = lastDay;
    if (last != null) {
      _days.removeWhere((day, _) => last.difference(day).inDays >= 7);
    }
  }

  void _save() {
    final prefs = _store;
    if (prefs == null) return;
    final value = goalMl == null && deviceId == null
        ? null
        : jsonEncode({
            'goal': goalMl,
            'id': deviceId,
            'days': {
              for (final e in _days.entries) e.key.toIso8601String(): e.value,
            },
          });
    _pending = _pending.then((_) async {
      try {
        final ok = value == null
            ? await prefs.remove(_key)
            : await prefs.setString(_key, value);
        if (!ok) throw StateError('write failed');
        if (problem != null) {
          problem = null;
          if (!_disposed) notifyListeners();
        }
      } catch (_) {
        problem =
            'Progress changes could not be saved on this device. Try again.';
        if (!_disposed) notifyListeners();
      }
    });
    notifyListeners();
  }

  void retry() => _save();
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
