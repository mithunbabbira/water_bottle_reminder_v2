import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import 'connect_sheet.dart';
import 'history_page.dart';
import 'home_page.dart';
import 'settings_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.model,
    this.clock,
    this.initialPage = 0,
  });
  final AppModel model;

  /// When set, screens use this clock instead of [DateTime.now].
  final DateTime Function()? clock;

  /// 0 home, 1 history, 2 settings. Used by the store-listing capture.
  final int initialPage;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _page = widget.initialPage;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.clock == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final now = widget.clock?.call() ?? DateTime.now();
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                if (model.bottle.bannerError != null)
                  MaterialBanner(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .errorContainer,
                    content: Text(model.bottle.bannerError!),
                    actions: [
                      TextButton(
                        onPressed: model.bottle.clearBanner,
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                if (model.bottle.notice != null)
                  MaterialBanner(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .secondaryContainer,
                    content: Text(model.bottle.notice!),
                    actions: [
                      TextButton(
                        onPressed: model.bottle.dismissNotice,
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                if (model.bottle.busy)
                  const LinearProgressIndicator(minHeight: 3),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: IndexedStack(
                        index: _page,
                        children: [
                          HomePage(
                            model: model,
                            now: now,
                            onFind: () => showConnectSheet(context, model),
                            onSetup: () => setState(() => _page = 2),
                          ),
                          HistoryPage(model: model, now: now),
                          SettingsPage(model: model, now: now),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _page,
            onDestinationSelected: (value) {
              FocusManager.instance.primaryFocus?.unfocus();
              setState(() => _page = value);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.water_drop_outlined),
                selectedIcon: Icon(Icons.water_drop),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                selectedIcon: Icon(Icons.calendar_today),
                label: 'History',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune),
                selectedIcon: Icon(Icons.tune),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}
