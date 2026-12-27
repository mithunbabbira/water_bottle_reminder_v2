import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_model.dart';
import 'ble/bottle_controller.dart';
import 'data/local_store.dart';
import 'notifications/reminder_scheduler.dart';
import 'theme/hydrate_theme.dart';
import 'ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await PreferencesStore.open();
  final model = AppModel(
    bottle: BottleController(),
    prefs: AppPrefs(store),
    log: DrinkLog(store),
    reminders: SystemReminderScheduler(),
  );
  runApp(HydrateApp(model: model));
  unawaited(model.start());
}

class HydrateApp extends StatelessWidget {
  const HydrateApp({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Bottle',
      debugShowCheckedModeBanner: false,
      theme: hydrateTheme(),
      darkTheme: hydrateTheme(Brightness.dark),
      home: AppShell(model: model),
    );
  }
}
