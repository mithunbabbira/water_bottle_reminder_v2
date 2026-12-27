import 'dart:async';

import 'package:bottle_tester/bottle_ble_controller.dart';
import 'package:bottle_tester/bottle_protocol.dart';
import 'package:bottle_tester/main.dart';
import 'package:bottle_tester/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class PendingScan extends FakeTransport {
  final scanDone = Completer<void>();
  @override
  Future<void> scan() => scanDone.future;
}

void main() {
  late FakeTransport transport;
  late BottleBleController c;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    transport = FakeTransport();
    c = BottleBleController(
      transport: transport,
      sessionStore: MemorySessionStore(),
      pollInterval: Duration.zero,
    );
  });
  tearDown(() => c.dispose());

  Future<void> mount(
    WidgetTester t, {
    double width = 390,
    double height = 844,
    double scale = 1,
  }) async {
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await c.connect(testBottle);
    await t.pumpWidget(BottleTesterApp(controller: c, store: prefs));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  test(
    'a cancelled scan cannot publish an empty result or late discoveries',
    () async {
      final p = PendingScan();
      final ctrl = BottleBleController(
        transport: p,
        sessionStore: MemorySessionStore(),
      );
      addTearDown(ctrl.dispose);
      final scan = ctrl.startScan();
      await ctrl.stopScan();
      p.discoveryController.add([testBottle]);
      p.scanDone.complete();
      await scan;
      expect(ctrl.devices, isEmpty);
      expect(ctrl.notice, isNull);
    },
  );

  test(
    'device calendar handles fixed offset midnight and rejects invalid dates',
    () {
      final edge =
          DateTime.utc(2026, 12, 31, 18, 30).millisecondsSinceEpoch ~/ 1000;
      final data = deviceStatus()..['epoch'] = edge;
      expect(bottleDay(BottleStatus(data)), DateTime.utc(2027));
      data['epoch'] = edge - 1;
      expect(bottleDay(BottleStatus(data)), DateTime.utc(2026, 12, 31));
      data['tz_min'] = -75;
      expect(bottleDay(BottleStatus(data)), DateTime.utc(2026, 12, 31));
      data['clock_valid'] = false;
      expect(bottleDay(BottleStatus(data)), isNull);
      data['clock_valid'] = true;
      data['epoch'] = 0;
      expect(bottleDay(BottleStatus(data)), isNull);
    },
  );

  test('history is opt-in, device-specific, bounded and leaves gaps', () async {
    final p = LocalProgress(prefs);
    addTearDown(p.dispose);
    await c.connect(testBottle);
    p.observe(c);
    expect(p.lastDay, isNull);
    p.track(testBottle.id);
    final first = bottleDay(c.snapshot!)!;
    final epoch = transport.status['epoch'] as int;
    void record(int n, int ml, {bool valid = true}) {
      transport.emit({
        ...transport.status,
        'today_ml': ml,
        'epoch': epoch + n * 86400,
        'clock_valid': valid,
      });
      p.observe(c);
    }

    record(0, 700);
    record(1, 400);
    record(1, 400);
    record(1, 650);
    record(2, 300, valid: false);
    record(7, 0);
    expect(p.total(first), isNull);
    expect(p.total(first.add(const Duration(days: 1))), 650);
    expect(p.total(first.add(const Duration(days: 2))), isNull);
    expect(p.total(first.add(const Duration(days: 7))), 0);
    await c.disconnect();
    await c.connect(const ScannedBottle(id: 'different', name: 'Second'));
    record(8, 80);
    expect(p.lastDay, first.add(const Duration(days: 7)));
    await Future<void>.delayed(Duration.zero);
    final restored = LocalProgress(prefs);
    addTearDown(restored.dispose);
    expect(restored.lastDay, p.lastDay);
    restored.track(null);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.containsKey('bottle.progress.v1'), isFalse);
  });

  testWidgets('goal is local, validates input and survives restart', (t) async {
    await mount(t);
    await tap(t, find.byKey(const Key('edit-goal')));
    await t.enterText(find.byKey(const Key('goal-ml')), '0');
    await tap(t, find.text('Save goal'));
    expect(find.textContaining('positive whole'), findsOneWidget);
    await t.enterText(find.byKey(const Key('goal-ml')), '1000');
    await tap(t, find.text('Save goal'));
    expect(find.text('750 ml to go'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    final restored = LocalProgress(prefs);
    expect(restored.goalMl, 1000);
    expect(restored.deviceId, isNull);
    restored.dispose();
    expect(transport.commands.map((e) => e['cmd']), ['status']);
  });

  testWidgets('a positive ACK with mismatched readback preserves edits', (
    t,
  ) async {
    await mount(t);
    await tap(t, find.text('Settings').last);
    await t.enterText(find.byKey(const ValueKey('setting-interval_min')), '31');
    await t.pumpAndSettle();
    transport.onCommand = (command) {
      transport.emit({'type': 'ack', 'id': command['id'], 'ok': true});
      if (command['cmd'] == 'status') transport.emit(transport.status);
    };
    await tap(t, find.text('Save settings'));
    expect(find.textContaining('different settings'), findsOneWidget);
    expect(find.textContaining('Unsaved changes'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    await tap(t, find.text('Home').last);
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('scale check excludes duplicate frames and never calibrates', (
    t,
  ) async {
    await mount(t);
    await tap(t, find.text('Check scale accuracy'));
    final input = find.byKey(const Key('check-mass'));
    await t.enterText(input, '500,0');
    await tap(t, find.text('Check accuracy'));
    void emit(int i, double g) =>
        transport.emit({...transport.status, 'uptime_sec': i, 'weight_g': g});
    emit(1, 499);
    emit(1, 900);
    emit(2, 501);
    emit(3, 500);
    emit(4, 500);
    await t.pumpAndSettle();
    expect(find.text('Cancel check (4/5)'), findsOneWidget);
    emit(5, 500);
    await t.pumpAndSettle();
    expect(find.textContaining('Mean 500.0 g'), findsOneWidget);
    expect(find.textContaining('Spread 2.0 g'), findsOneWidget);
    await tap(t, find.text('Check again'));
    emit(6, 500);
    transport.emit({...transport.status, 'weight_g': null});
    await t.pumpAndSettle();
    expect(find.textContaining('Readings interrupted'), findsOneWidget);
    expect(transport.commands.map((e) => e['cmd']), ['status']);
  });

  testWidgets('stale frames are not presented as current scale or countdown', (
    t,
  ) async {
    await mount(t);
    c.lastStatusAt = DateTime.now().subtract(const Duration(seconds: 12));
    c.clearBanner();
    await t.pumpAndSettle();
    expect(find.text('LAST READING'), findsOneWidget);
    expect(find.text('650.5 g'), findsNothing);
    expect(find.text('In 15 min'), findsNothing);
    expect(c.presenceState, 'unknown');
  });

  testWidgets(
    'phone layout supports large text, dark mode and a keyboard',
    (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await mount(t, width: 320, height: 640, scale: 1.45);
      for (final page in ['Setup', 'Advanced', 'Settings']) {
        await tap(t, find.text(page).last);
        expect(t.takeException(), isNull);
      }
      await t.enterText(
        find.byKey(const ValueKey('setting-interval_min')),
        '25',
      );
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      expect(find.text('Save settings'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
    variant: TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
