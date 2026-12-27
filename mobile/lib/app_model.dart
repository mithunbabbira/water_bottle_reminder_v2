import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import 'ble/bottle_controller.dart';
import 'data/local_store.dart';
import 'logic/hydration.dart';
import 'notifications/reminder_scheduler.dart';

class AppModel extends ChangeNotifier {
  AppModel({
    required this.bottle,
    required this.prefs,
    required this.log,
    required this.reminders,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    bottle.addListener(_onBottle);
    prefs.addListener(_onPrefs);
    log.addListener(notifyListeners);
    bottle.onEvent = _onBottleEvent;
  }

  final BottleController bottle;
  final AppPrefs prefs;
  final DrinkLog log;
  final ReminderScheduler reminders;
  final DateTime Function() _clock;
  final IntakeTracker tracker = IntakeTracker();

  bool _remindersReady = false;
  Future<void> _reminderQueue = Future.value();
  int? _appliedStart;
  int? _appliedEnd;
  int? _appliedInterval;
  bool? _appliedNotify;

  Future<void> start() async {
    prefs.load();
    log.load();
    try {
      await reminders.init();
      _remindersReady = true;
      await _syncReminders();
    } catch (_) {
      bottle.reportError('Drink reminders on this phone could not be set up.');
    }
    await _allowBluetooth();
    await bottle.initialize();
  }

  Future<bool> _allowBluetooth() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      final allowed = statuses.values.every((status) => status.isGranted);
      if (!allowed) {
        bottle.reportError(
          'Allow Bluetooth so Smart Bottle can find your bottle.',
        );
      }
      return allowed;
    } catch (_) {
      return true;
    }
  }

  Future<bool> prepareRadio() => _allowBluetooth();

  void _onPrefs() {
    if (_remindersReady) unawaited(_syncReminders());
    notifyListeners();
  }

  void _onBottle() {
    final settings = bottle.snapshot?.settings;
    if (settings != null &&
        bottle.snapshot?.number('protocol') == 2 &&
        bottle.snapshot?.data['ready'] != false &&
        bottle.snapshot?.data['storage_fault'] != true) {
      final start = settings['start_min'];
      final end = settings['end_min'];
      final interval = settings['interval_min'];
      if (start is int && end is int && interval is int) {
        if (start != prefs.startMin ||
            end != prefs.endMin ||
            interval != prefs.intervalMin) {
          unawaited(
            prefs.setSchedule(start: start, end: end, interval: interval),
          );
        }
      }
    }
    final today = bottle.snapshot?.number('protocol') == 2
        ? bottle.snapshot?.number('today_ml')
        : null;
    if (today != null) {
      final extra = tracker.deltaFromStatus(today.toDouble(), _clock());
      if (extra != null && extra > 0) {
        unawaited(log.add(DrinkRecord(at: _clock(), ml: extra)));
      }
    }
    notifyListeners();
  }

  void _onBottleEvent(BottleEvent event) {
    if (event.name == 'drink' && event.ml != null && event.ml! >= 5) {
      final at = _clock();
      tracker.noteDrinkEvent(at);
      unawaited(log.add(DrinkRecord(at: at, ml: event.ml!.round())));
    } else if (event.name == 'reminder' && prefs.notifications) {
      unawaited(
        reminders.showNow(
          'Time for a sip',
          'Your bottle is reminding you to drink.',
        ),
      );
    }
  }

  // Loading preferences also fires _onPrefs. Wait until the platform service
  // is ready, then serialize updates so a late schedule cannot undo a mute.
  Future<void> _syncReminders() {
    _reminderQueue = _reminderQueue.then((_) => _applyReminders()).catchError((
      Object _,
    ) {
      _appliedNotify = null;
      bottle.reportError('Drink reminders on this phone could not be updated.');
    });
    return _reminderQueue;
  }

  Future<void> _applyReminders() async {
    if (_appliedStart == prefs.startMin &&
        _appliedEnd == prefs.endMin &&
        _appliedInterval == prefs.intervalMin &&
        _appliedNotify == prefs.notifications) {
      return;
    }
    _appliedStart = prefs.startMin;
    _appliedEnd = prefs.endMin;
    _appliedInterval = prefs.intervalMin;
    _appliedNotify = prefs.notifications;
    if (!prefs.notifications) {
      await reminders.cancel();
      return;
    }
    await reminders.reschedule(
      upcomingReminders(
        now: _clock(),
        startMin: prefs.startMin,
        endMin: prefs.endMin,
        intervalMin: prefs.intervalMin,
      ),
    );
  }

  Future<void> setNotifications(bool value) async {
    if (value) {
      try {
        await reminders.requestPermission();
      } catch (_) {
        bottle.reportError('Notifications are blocked in phone settings.');
      }
    }
    await prefs.setNotifications(value);
  }

  DayProgress progress(DateTime now) {
    final today = bottle.snapshot?.number('today_ml')?.toDouble();
    final logged = log.history
        .lastDays(now, 1, prefs.goalMl)
        .fold<int>(0, (sum, day) => sum + day.ml);
    final ml = today ?? logged.toDouble();
    return DayProgress(todayMl: ml, goalMl: prefs.goalMl);
  }

  HomeStatus homeStatus(DateTime now) => describeHome(
    connected: bottle.isConnected,
    connecting: bottle.connecting,
    scanning: bottle.scanning,
    status: bottle.snapshot,
    progress: bottle.snapshot == null ? null : progress(now),
    now: now,
  );

  @override
  void dispose() {
    bottle.removeListener(_onBottle);
    prefs.removeListener(_onPrefs);
    log.removeListener(notifyListeners);
    bottle.dispose();
    prefs.dispose();
    log.dispose();
    super.dispose();
  }
}
