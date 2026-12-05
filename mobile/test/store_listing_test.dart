import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hydrate/app_model.dart';
import 'package:hydrate/ble/bottle_controller.dart';
import 'package:hydrate/ble/bottle_transport.dart';
import 'package:hydrate/data/local_store.dart';
import 'package:hydrate/logic/hydration.dart';
import 'package:hydrate/theme/hydrate_theme.dart';
import 'package:hydrate/ui/app_shell.dart';
import 'package:hydrate/ui/settings_page.dart';
import 'package:material_ui/material_ui.dart';

import '../integration_test/listing_fixture.dart';

/// Checks that the store screens are the real app widgets, filled from the
/// scripted bottle. Readable PNGs are written by
/// integration_test/store_shots_test.dart, because `flutter test` draws every
/// glyph with the Ahem test font.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 6, 15, 42);
  late AppModel model;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final live = await connectedListingModel(now);
    final snapshot = live.bottle.snapshot!;
    final device = live.bottle.connected!;
    final records = List<DrinkRecord>.of(live.log.history.records);
    final goal = live.prefs.goalMl;
    live.dispose();

    final controller = BottleController(
      transport: ScriptedListingTransport(),
      store: MemoryListingSession(),
      pollInterval: Duration.zero,
    );
    controller
      ..connected = device
      ..connectionLabel = 'Connected'
      ..snapshot = snapshot;
    final store = MemoryStore();
    final prefs = AppPrefs(store)..load();
    await prefs.setGoal(goal);
    final log = DrinkLog(store)..load();
    for (final record in records) {
      await log.add(record);
    }
    model = AppModel(
      bottle: controller,
      prefs: prefs,
      log: log,
      reminders: QuietListingReminders(),
      clock: () => now,
    );
  });

  tearDownAll(() => model.dispose());

  testWidgets('store listing screens use the real app widgets', (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.padding = const FakeViewPadding(top: 141, bottom: 72);
    tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 72);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('store-frame'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hydrateTheme(),
          home: AppShell(model: model, clock: () => now),
        ),
      ),
    );

    expect(find.text('Smart Bottle'), findsOneWidget);
    await _save(tester, 'phone_1.png');
    expect(find.text('1,480'), findsOneWidget);
    expect(find.text('On track'), findsOneWidget);
    expect(find.text('Next reminder in 20 min'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pump();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Today · 1480 ml'), findsOneWidget);
    await _save(tester, 'phone_2.png');

    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(find.text('Remind me on this phone'), findsOneWidget);
    expect(find.text('8:00 AM'), findsOneWidget);
    expect(find.text('9:30 PM'), findsOneWidget);
    await _save(tester, 'phone_3.png');

    final settingsScroll = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Set empty bottle'),
      400,
      scrollable: settingsScroll,
    );
    expect(find.text('Set empty bottle'), findsOneWidget);
    expect(find.text('500 g'), findsWidgets);
    expect(find.text('Save this weight'), findsOneWidget);
    await _save(tester, 'phone_4.png');
  });
}

Future<void> _save(WidgetTester tester, String name) async {
  final dir = Platform.environment['STORE_LISTING_DIR'];
  if (dir == null || dir.isEmpty) return;
  final boundary =
      tester.renderObject(find.byKey(const Key('store-frame')))
          as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 3));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File('$dir/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
}
