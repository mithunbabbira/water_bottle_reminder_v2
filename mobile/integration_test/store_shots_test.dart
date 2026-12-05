import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hydrate/theme/hydrate_theme.dart';
import 'package:hydrate/ui/app_shell.dart';
import 'package:hydrate/ui/settings_page.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'listing_fixture.dart';

/// Renders the real screens in Chrome, where glyphs are real fonts rather than
/// the Ahem font used by `flutter test`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 6, 15, 42);

  testWidgets('store listing screenshots', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = true;
    final model = await tester.runAsync(() => connectedListingModel(now));
    expect(model, isNotNull);

    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.padding = const FakeViewPadding(top: 141, bottom: 72);
    tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 72);

    Future<void> settleFonts() async {
      await tester.pump();
      await tester.runAsync(
        () => GoogleFonts.pendingFonts().timeout(const Duration(seconds: 20)),
      );
      await tester.pump();
    }

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hydrateTheme(),
        home: AppShell(model: model!, clock: () => now),
      ),
    );
    await settleFonts();
    expect(find.text('Smart Bottle'), findsOneWidget);
    await binding.takeScreenshot('phone_1');

    await tester.tap(find.text('History'));
    await tester.pump();
    await settleFonts();
    expect(find.text('Last 7 days'), findsOneWidget);
    await binding.takeScreenshot('phone_2');

    await tester.tap(find.text('Settings'));
    await tester.pump();
    await settleFonts();
    expect(find.text('Remind me on this phone'), findsOneWidget);
    await binding.takeScreenshot('phone_3');

    final settingsScroll = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Set empty bottle'),
      400,
      scrollable: settingsScroll,
    );
    await tester.pump();
    expect(find.text('Set empty bottle'), findsOneWidget);
    await binding.takeScreenshot('phone_4');
  });
}
