import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate/ble/bottle_controller.dart';
import 'package:hydrate/ble/bottle_transport.dart';
import 'package:hydrate/theme/hydrate_theme.dart';
import 'package:hydrate/ui/app_shell.dart';
import 'package:hydrate/ui/scale_check.dart';
import 'package:hydrate/ui/settings_editor.dart';
import 'package:material_ui/material_ui.dart';

import '../integration_test/listing_fixture.dart';
import 'controller_test.dart' show MemorySession, ScriptedTransport;

class _DeferredScan extends ScriptedTransport {
  final scans = <Completer<void>>[];
  @override
  Future<void> scan() {
    final next = Completer<void>();
    scans.add(next);
    return next.future;
  }
}

Future<BottleController> _connected(ScriptedTransport transport) async {
  final c = BottleController(
    transport: transport,
    store: MemorySession(),
    pollInterval: Duration.zero,
  );
  await c.initialize();
  await c.connect(const ScannedBottle(id: 'desk', name: 'Desk'));
  addTearDown(c.dispose);
  return c;
}

void main() {
  test(
    'a cancelled discovery cannot clear a newer scan or raise a false error',
    () async {
      final radio = _DeferredScan();
      final c = BottleController(transport: radio, store: MemorySession());
      addTearDown(c.dispose);
      await c.initialize();
      final first = c.startScan();
      await c.stopScan();
      final second = c.startScan();
      radio.scans[0].completeError(StateError('canceled'));
      await first;
      expect(c.scanning, isTrue);
      expect(c.bannerError, isNull);
      expect(c.notice, isNull);
      radio.scans[1].complete();
      await second;
      expect(c.scanning, isFalse);
      expect(c.notice, contains('No bottle found'));
    },
  );

  test(
    'a settings ACK requires matching readback and healthy device storage',
    () async {
      final radio = ScriptedTransport();
      final c = await _connected(radio);
      await expectLater(
        c.saveSettings({'dnd': true}),
        throwsA(isA<BottleCommandException>()),
      );
      expect(c.notice, isNull);
      expect(c.bannerError, contains('Could not confirm'));
      radio.status['settings']['dnd'] = true;
      await c.saveSettings({'dnd': true});
      expect(c.notice, contains('Saved'));
      radio.status['storage_fault'] = true;
      await expectLater(
        c.saveSettings({'dnd': true}),
        throwsA(isA<BottleCommandException>()),
      );
      expect(c.notice, isNull);
    },
  );

  testWidgets(
    'single field draft survives refresh and mismatch then saves only that field',
    (t) async {
      final radio = ScriptedTransport();
      final c = await _connected(radio);
      await t.pumpWidget(
        MaterialApp(
          theme: hydrateTheme(),
          home: SettingsEditor(controller: c),
        ),
      );
      final field = find.byKey(const Key('setting-interval_min'));
      await t.ensureVisible(field);
      await t.enterText(field, '60');
      radio.emit(radio.status);
      await t.pumpAndSettle();
      expect(find.text('Discard edits'), findsOneWidget);
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      expect(c.bannerError, contains('Could not confirm'));
      expect(find.text('Discard edits'), findsOneWidget);
      final write = radio.commands.firstWhere(
        (cmd) => cmd['cmd'] == 'settings',
      );
      expect(write['interval_min'], 60);
      expect(write.containsKey('start_min'), isFalse);
      radio.status['settings']['interval_min'] = 60;
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      expect(find.text('Discard edits'), findsNothing);
      expect(c.snapshot!.settings['interval_min'], 60);
    },
  );

  testWidgets(
    'five distinct frames measure error and spread with no calibration writes',
    (t) async {
      final radio = ScriptedTransport();
      radio.status.addAll({'uptime_sec': 10, 'weight_g': 500});
      final c = await _connected(radio);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ScaleCheck(controller: c)),
        ),
      );
      await t.enterText(find.byKey(const Key('check-mass')), '500');
      await t.tap(find.text('Check accuracy'));
      await t.pump();
      for (final (i, mass) in [499, 501, 500, 502, 498].indexed) {
        radio.emit({...radio.status, 'weight_g': mass, 'uptime_sec': 11 + i});
        radio.emit({...radio.status, 'weight_g': 900, 'uptime_sec': 11 + i});
        await t.pump();
      }
      expect(find.textContaining('Mean 500.0 g'), findsOneWidget);
      expect(
        find.textContaining('Error 0.0 g  ·  Spread 4.0 g'),
        findsOneWidget,
      );
      await t.tap(find.text('Check again'));
      await t.pump(const Duration(seconds: 8));
      await t.pump();
      expect(find.textContaining('Readings interrupted'), findsOneWidget);
      expect(radio.commands.map((m) => m['cmd']), ['status']);
    },
  );

  testWidgets(
    'narrow dark layout, enlarged text, goal bounds and original tabs',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 690);
      addTearDown(t.view.reset);
      final now = DateTime(2026, 12, 6, 15, 42);
      final model = await connectedListingModel(now);
      addTearDown(model.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: hydrateTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: AppShell(model: model, clock: () => now),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.byKey(const Key('edit-goal')));
      await t.tap(find.byKey(const Key('edit-goal')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('goal-ml')), '50');
      await t.tap(find.text('Save goal'));
      await t.pumpAndSettle();
      expect(model.prefs.goalMl, 2200);
      await t.enterText(find.byKey(const Key('goal-ml')), '2500');
      await t.tap(find.text('Save goal'));
      await t.pumpAndSettle();
      expect(model.prefs.goalMl, 2500);
      for (final tab in ['History', 'Settings', 'Home']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
        expect(find.text(tab),findsWidgets);
      }
    },
  );
}
