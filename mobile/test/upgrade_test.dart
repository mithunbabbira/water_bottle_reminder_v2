import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate/app_model.dart';
import 'package:hydrate/ble/bottle_controller.dart';
import 'package:hydrate/ble/bottle_transport.dart';
import 'package:hydrate/data/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../integration_test/listing_fixture.dart';
import 'controller_test.dart' show ScriptedTransport;

class _ReminderSpy extends QuietListingReminders {
  bool ready = false;
  final actions = <String>[];
  @override
  Future<void> init() async {
    await Future<void>.delayed(Duration.zero);
    ready = true;
  }

  @override
  Future<void> cancel() async => actions.add(ready ? 'cancel' : 'too early');
  @override
  Future<void> reschedule(List<DateTime> times) async =>
      actions.add(ready && times.isNotEmpty ? 'schedule' : 'too early');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final enabled in [false, true]) {
    test(
      'cold start applies saved notifications (enabled = $enabled) only after initialization',
      () async {
        final spy = _ReminderSpy();
        final store = MemoryStore();
        await store.setBool('hydrate.notifications', enabled);
        final model = AppModel(
          bottle: BottleController(
            transport: ScriptedTransport(),
            store: MemoryListingSession(),
            pollInterval: Duration.zero,
          ),
          prefs: AppPrefs(store),
          log: DrinkLog(store),
          reminders: spy,
          clock: () => DateTime(2026, 12, 7, 9),
        );
        addTearDown(model.dispose);
        await model.start();
        expect(spy.actions, [enabled ? 'schedule' : 'cancel']);
        await model.prefs.setNotifications(!enabled);
        await Future<void>.delayed(Duration.zero);
        expect(spy.actions.last, enabled ? 'cancel' : 'schedule');
      },
    );
  }
  // Synthetic data captured by calling the original 1.0.1+2 setters at
  // 6068c78. Never regenerate this fixture with the current writer.
  test(
    'v2 preferences, drinks, export and pairing survive upgrade and restart',
    () async {
      final original = (jsonDecode(
        File('test/fixtures/version_2.json').readAsStringSync(),
      ) as Map).cast<String, Object>();
      final now = DateTime(2026, 12, 7, 2);
      SharedPreferences.setMockInitialValues({
        ...original,
        'unrelated.setting': true,
      });
      final store = await PreferencesStore.open();
      final prefs = AppPrefs(store)..load();
      final log = DrinkLog(store)..load();
      final session = PreferencesSessionStore();
      expect(prefs.goalMl, 2450);
      expect(prefs.notifications, isFalse);
      expect(
        [prefs.startMin, prefs.endMin, prefs.intervalMin],
        [1320, 390, 35],
      );
      expect(log.history.records.map((item) => item.ml), [240, 185]);
      expect(log.history.toCsv(now), contains('2026-12-06,22:15,185,bottle'));
      expect((await session.load())?.id, 'fixture-02');
      expect((await session.load())?.name, 'Desk Bottle');
      final sp = await SharedPreferences.getInstance();
      for (final field in original.entries) {
        expect(sp.get(field.key), field.value, reason: field.key);
      }
      // Simulate automatic reconnection to the same v2 device, with its
      // existing overnight schedule. The first total must not log a sip.
      final transport = ScriptedTransport();
      (transport.status['settings'] as Map<String, Object>).addAll({
        'start_min': 1320,
        'end_min': 390,
        'interval_min': 35,
      });
      transport.status['today_ml'] = 240;
      final bottle = BottleController(
        transport: transport,
        store: session,
        pollInterval: Duration.zero,
      );
      final model = AppModel(
        bottle: bottle,
        prefs: prefs,
        log: log,
        reminders: QuietListingReminders(),
        clock: () => now,
      );
      await bottle.initialize();
      expect(bottle.connected?.id, 'fixture-02');
      expect(model.progress(now).todayMl, 240);
      expect(log.history.records, hasLength(2));
      for (final field in original.entries.where(
        (f) => f.key.startsWith('hydrate.'),
      )) {
        expect(sp.get(field.key), field.value, reason: field.key);
      }
      transport.emit({'type': 'event', 'name': 'drink', 'ml': 120});
      await Future<void>.delayed(Duration.zero);
      transport.status['today_ml'] = 360;
      await bottle.refreshStatus();
      await prefs.setGoal(2600);
      expect(model.progress(now).todayMl, 360);
      model.dispose();
      await sp.reload();
      SharedPreferences.setMockInitialValues({
        for (final k in sp.getKeys()) k: sp.get(k)!,
      });
      final restart = await PreferencesStore.open();
      final updated = AppPrefs(restart)..load();
      final history = (DrinkLog(restart)..load()).history;
      expect(updated.goalMl, 2600);
      expect(updated.notifications, isFalse);
      expect(
        [updated.startMin, updated.endMin, updated.intervalMin],
        [1320, 390, 35],
      );
      expect(history.records.map((r) => r.ml), [120, 240, 185]);
      expect(history.toCsv(now).split('\n'), hasLength(4));
      expect((await session.load())?.id, 'fixture-02');
      expect((await session.load())?.name, 'Desk Bottle');
      expect(restart.getBool('unrelated.setting'), isTrue);
    },
  );
}
