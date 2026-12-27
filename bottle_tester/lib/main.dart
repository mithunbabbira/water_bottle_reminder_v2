import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'action_confirmation.dart';
import 'dashboard.dart';
import 'progress.dart';
import 'style.dart';
import 'scale_check.dart';
import 'bottle_ble_controller.dart';
import 'bottle_protocol.dart';
import 'settings_editor.dart';
import 'phone_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferences? store;
  try {
    store = await SharedPreferences.getInstance();
  } catch (_) {
    // The BLE workflow remains available even if local storage fails.
  }
  runApp(BottleTesterApp(store: store));
}

class BottleTesterApp extends StatelessWidget {
  const BottleTesterApp({super.key, this.controller, this.store});
  final BottleBleController? controller;
  final SharedPreferences? store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bottle',
    debugShowCheckedModeBanner: false,
    theme: bottleTheme(Brightness.light),
    darkTheme: bottleTheme(Brightness.dark),
    home: BottlePage(controller: controller, store: store),
  );
}

class BottlePage extends StatefulWidget {
  const BottlePage({super.key, this.controller, this.store});
  final SharedPreferences? store;
  final BottleBleController? controller;
  @override
  State<BottlePage> createState() => _BottlePageState();
}

class _BottlePageState extends State<BottlePage> with WidgetsBindingObserver {
  late final BottleBleController c;
  late final LocalProgress progress;
  final _deviceKey = GlobalKey();
  final sections = List.generate(4, (_) => GlobalKey());
  final _schedule = GlobalKey<SettingsEditorState>();
  final _editing = GlobalKey<SettingsEditorState>();
  void _record() => progress.observe(c);
  int _page = 0;

  Future<void> _go(int page, {int? section, bool device = false}) async {
    final editor = (_page == 1 ? _schedule : _editing).currentState;
    if (page != _page && editor != null && editor.hasDraft) {
      if (!await confirmAction(
            context,
            title: 'Leave without saving?',
            message: 'Your unsaved reminder edits will be discarded.',
            confirmLabel: 'Discard edits',
          ) ||
          !mounted) {
        return;
      }
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() => _page = page);
    if (section != null || device) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = device
            ? _deviceKey.currentContext
            : sections[section!].currentContext;
        if (mounted && target != null) {
          Scrollable.ensureVisible(
            target,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  static const _labels = ['Home', 'Setup', 'Settings', 'Advanced'];
  static const _icons = [
    Icons.water_drop_outlined,
    Icons.checklist_rounded,
    Icons.tune,
    Icons.monitor_heart_outlined,
  ];

  @override
  void initState() {
    super.initState();
    c = widget.controller ?? BottleBleController();
    progress = LocalProgress(widget.store);
    c.addListener(_record);
    _record();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller == null) unawaited(c.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && c.isConnected && !c.busy) {
      unawaited(_run(c.refreshStatus));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_record);
    progress.dispose();
    if (widget.controller == null) c.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      /* Controller owns visible errors. */
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([c, progress]),
    builder: (context, _) {
      final wide = MediaQuery.sizeOf(context).width >= 840;
      return Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              CustomPaint(size: Size.square(30), painter: DropMark()),
              SizedBox(width: 7),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'bottle',
                    style: TextStyle(
                      fontSize: 25,
                      letterSpacing: -1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: () => _go(0, device: true),
                style: TextButton.styleFrom(
                  foregroundColor: c.isConnected && !c.stale
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                icon: Icon(
                  c.isConnected
                      ? Icons.bluetooth_connected_rounded
                      : Icons.bluetooth_rounded,
                  size: 19,
                ),
                label: Text(
                  c.connecting
                      ? 'Connecting…'
                      : !c.isConnected
                      ? 'Offline'
                      : c.stale
                      ? 'Delayed'
                      : 'Connected',
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: _page,
                  labelType: NavigationRailLabelType.all,
                  scrollable: true,
                  onDestinationSelected: _go,
                  destinations: [
                    for (var i = 0; i < _labels.length; i++)
                      NavigationRailDestination(
                        icon: Icon(_icons[i]),
                        label: Text(_labels[i]),
                      ),
                  ],
                ),
              Expanded(
                child: Column(
                  children: [
                    if (c.bannerError != null)
                      _banner(c.bannerError!, error: true),
                    if (c.busy) const LinearProgressIndicator(minHeight: 3),
                    if (_page == 2 && c.snapshot != null)
                      Expanded(
                        child: SettingsEditor(key: _editing, controller: c),
                      )
                    else
                      Expanded(
                        child: SingleChildScrollView(
                          key: ValueKey('page-$_page'),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.all(wide ? 28 : 16),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 780),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_page != 0) ...[
                                    Text(
                                      _labels[_page],
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineLarge,
                                    ),
                                    const SizedBox(height: 15),
                                  ],
                                  if (progress.problem != null)
                                    TextButton(
                                      onPressed: progress.retry,
                                      child: Text('${progress.problem} Retry'),
                                    ),
                                  if (c.notice != null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 16,
                                      ),
                                      child: _banner(c.notice!),
                                    ),
                                  if (!c.isConnected && _page != 0)
                                    _connectionCard(),
                                  if (_page == 0) ..._home(),
                                  if (_page == 1) ..._setup(),
                                  if (_page == 2) ...[
                                    if (c.snapshot == null)
                                      const InfoCard(
                                        title: 'Waiting for your bottle',
                                        child: Text(
                                          'Connect to load actual device settings. Nothing is assumed or saved while offline.',
                                        ),
                                      ),
                                  ],
                                  if (_page == 3) ..._advanced(),
                                  const SizedBox(height: 28),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide || MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : NavigationBar(
                selectedIndex: _page,
                onDestinationSelected: _go,
                destinations: [
                  for (var i = 0; i < _labels.length; i++)
                    NavigationDestination(
                      icon: Icon(_icons[i]),
                      label: _labels[i],
                    ),
                ],
              ),
      );
    },
  );

  Widget _banner(String message, {bool error = false}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(
      color: error
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(error ? Icons.error_outline : Icons.info_outline, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .21,
            ),
            child: SingleChildScrollView(
              primary: false,
              child: Text(
                message,
                style: TextStyle(
                  color: error
                      ? Theme.of(context).colorScheme.onErrorContainer
                      : Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
        ),
        if (error)
          IconButton(
            tooltip: 'Dismiss error',
            onPressed: c.clearBanner,
            icon: const Icon(Icons.close, size: 18),
          ),
      ],
    ),
  );

  Widget _connectionCard() => KeyedSubtree(
    key: _deviceKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!c.isConnected)
          WelcomePanel(
            connecting: c.connecting,
            scanning: c.scanning,
            action: () {
              if (c.connecting) {
                _run(c.disconnect);
              } else if (c.scanning) {
                _run(c.stopScan);
              } else {
                _run(c.startScan);
              }
            },
          ),
        if (c.scanning) const LinearProgressIndicator(),
        if (c.isConnected || c.devices.isNotEmpty || c.remembered != null)
          InfoCard(
            title: c.isConnected
                ? c.connected!.name
                : c.devices.isNotEmpty
                ? 'Nearby bottles'
                : 'Saved bottle',
            icon: Icons.bluetooth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (c.isConnected)
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: c.busy ? null : () => _run(c.refreshStatus),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh'),
                      ),
                      TextButton(
                        onPressed: () => _run(c.disconnect),
                        child: const Text('Disconnect'),
                      ),
                    ],
                  ),
                if (!c.isConnected)
                  for (final device in c.devices)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(device.name),
                      subtitle: Text('${device.id}\n${device.rssi} dBm'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: 'Connect to ${device.name}',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: c.connecting
                            ? null
                            : () async {
                                final approved = await confirmAction(
                                  context,
                                  title: 'Connect to ${device.name}?',
                                  message: 'Connect for configuration only. The app BLE link is not phone presence and never selects a Classic phone. Only connect to a bottle you intend to configure.',
                                  confirmLabel: 'Connect',
                                );
                                if (approved) {
                                  await _run(() => c.connect(device));
                                }
                              },
                      ),
                    ),
                if (c.isConnected)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Remember this bottle'),
                    subtitle: const Text(
                      'Reconnect to this bottle at launch and retry once if the link drops.',
                    ),
                    value: c.rememberConnection,
                    onChanged: (v) => _run(() => c.setRememberConnection(v)),
                  ),
                if (!c.isConnected && c.remembered != null)
                  TextButton(
                    onPressed: c.connecting
                        ? null
                        : () => _run(() => c.connect(c.remembered!)),
                    child: const Text('Retry saved bottle'),
                  ),
                if (!c.isConnected && c.remembered != null)
                  TextButton(
                    onPressed: () => _run(() => c.setRememberConnection(false)),
                    child: const Text('Forget saved bottle'),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _metric(String title, String text, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 23),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 3),
          Text(
            text,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.6),
          ),
        ],
      ),
    ),
  );

  List<Widget> _home() {
    final s = c.snapshot;
    final scale = s?.text('scale_state');
    final weight = s?.number('weight_g');
    final openSection = s == null
        ? null
        : bottleDay(s) == null
        ? 0
        : scale != 'ready'
        ? 1
        : !isClassicAddress(s.data['phone_mac'])
        ? 3
        : null;
    return [
      if (!c.isConnected) _connectionCard(),
      if (s != null) ...[
        TodayPanel(controller: c, progress: progress),
        if (c.stale)
          InfoCard(
            title: 'Updates delayed',
            icon: Icons.sync_problem,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('The last reading may be out of date.'),
                TextButton(
                  onPressed: c.busy ? null : () => _run(c.refreshStatus),
                  child: const Text('Refresh status'),
                ),
              ],
            ),
          )
        else ...[
          if (openSection != null)
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                title: Text(switch (openSection) {
                  0 => 'Sync your clock',
                  1 => _scaleLabel(scale!),
                  _ => 'Select a phone for alerts',
                }),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => _go(1, section: openSection),
              ),
            ),
          LayoutBuilder(
            builder: (context, box) {
              final pair =
                  box.maxWidth >= 314 &&
                  MediaQuery.textScalerOf(context).scale(14) < 20;
              final width = pair ? (box.maxWidth - 12) / 2 : box.maxWidth;
              final tiles = [
                _metric(
                  'Next check',
                  _nextCheckLabel(c, s),
                  Icons.schedule_rounded,
                ),
                _metric(
                  'Live scale',
                  scale != 'ready' || weight == null
                      ? '—'
                      : '${weight.toStringAsFixed(1)} g',
                  Icons.scale_outlined,
                ),
              ];
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final t in tiles) SizedBox(width: width, child: t),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          if (progress.deviceId != null)
            WeekPanel(progress: progress, controller: c),
          InfoCard(
            title: _stateLabel(s.text('state')),
            icon: Icons.sensors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Scale: ${_scaleLabel(scale!)}  ·  Clock: ${s.flag('clock_valid') ? 'ready' : 'needs sync'}',
                ),
                if (s.settings['dnd'] == true)
                  const Text('Sound muted · lights can still flash'),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => _go(1, section: 1),
                      child: const Text('Check scale accuracy'),
                    ),
                    if (s.settings['dnd'] is bool)
                      TextButton.icon(
                        icon: Icon(
                          s.settings['dnd'] == true
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                        ),
                        label: Text(
                          s.settings['dnd'] == true ? 'Unmute' : 'Mute',
                        ),
                        onPressed: c.busy
                            ? null
                            : () async {
                                final peer = c.connected;
                                final mute = s.settings['dnd'] == false;
                                final confirmed = await confirmAction(
                                  context,
                                  title: mute
                                      ? 'Mute reminder sounds?'
                                      : 'Allow reminder sounds?',
                                  message: mute
                                      ? 'The bottle will stay muted until you turn sound back on. Reminder lights still work.'
                                      : 'The bottle will use the alert sound selected in Settings. If that sound is Off, it will remain silent.',
                                  confirmLabel: mute ? 'Mute sound' : 'Unmute',
                                );
                                if (confirmed &&
                                    mounted &&
                                    identical(peer, c.connected) &&
                                    !c.stale &&
                                    !c.busy) {
                                  await _run(
                                    () => c.saveSettings({'dnd': mute}),
                                  );
                                }
                              },
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (progress.deviceId == null)
            WeekPanel(progress: progress, controller: c),
        ],
      ],
      if ((s == null || c.stale) && progress.deviceId != null)
        WeekPanel(progress: progress, controller: c),
      if (s == null) ...[
        InfoCard(
          title: 'First connection',
          icon: Icons.checklist_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Waiting for app connection',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final step in [
                'Choose your bottle from nearby devices.',
                'Sync the clock. Tare the empty base, then calibrate with a known weight.',
                'Select your phone for reminders.',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.radio_button_unchecked,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(step)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      InfoCard(
        title: 'Phone presence',
        icon: Icons.phonelink_ring_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(presenceLabel(c)),
            const SizedBox(height: 10),
            const Text(
              'Presence is always on. The bottle checks the selected phone before each alert.',
            ),
            TextButton(
              onPressed: () => _go(1, section: 3),
              child: const Text('Review setup'),
            ),
          ],
        ),
      ),
      if (c.isConnected) _connectionCard(),
    ];
  }

  List<Widget> _setup() {
    final s = c.snapshot;
    final ready = [
      s != null && bottleDay(s) != null,
      s?.text('scale_state') == 'ready',
      s?.settings['start_min'] is int &&
          s?.settings['end_min'] is int &&
          s?.settings['interval_min'] is int &&
          s?.settings['start_min'] != s?.settings['end_min'],
      isClassicAddress(s?.data['phone_mac']),
    ];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: LayoutBuilder(
          builder: (context, box) {
            final large = MediaQuery.textScalerOf(context).scale(14) > 20;
            final columns = large && box.maxWidth < 370
                ? 1
                : box.maxWidth >= 540 && !large
                ? 4
                : 2;
            return Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(
                    width: (box.maxWidth - 8 * (columns - 1)) / columns,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: ready[i] && !c.stale
                            ? Theme.of(context).colorScheme.secondaryContainer
                            : Theme.of(context).colorScheme.surface,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.centerLeft,
                        side: BorderSide.none,
                      ),
                      icon: Icon(
                        ready[i] && !c.stale
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        size: 19,
                        semanticLabel: c.stale
                            ? 'Status delayed'
                            : ready[i]
                            ? 'Configured'
                            : 'Needs setup',
                      ),
                      label: Text(['Clock', 'Scale', 'Schedule', 'Phone'][i]),
                      onPressed: () => _go(1, section: i),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      InfoCard(
        key: sections[0],
        title: '1  Set your local time',
        icon: Icons.schedule,
        child: TimeSetup(controller: c),
      ),
      InfoCard(
        key: sections[1],
        title: '2  Check and calibrate the scale',
        icon: Icons.scale_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Scale: ${_scaleLabel(s?.text('scale_state') ?? 'offline')}'),
            if (s?.text('scale_state') == 'ready') ScaleCheck(controller: c),
            const SizedBox(height: 8),
            const Text(
              'First remove the bottle and everything on the base. Tare only the empty base. Then place a known reference weight to calibrate—not an unknown bottle weight.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton(
                  onPressed: !c.isConnected || c.busy
                      ? null
                      : () async {
                          if (await confirmAction(
                            context,
                            title: 'Is the base completely empty?',
                            message: 'Remove the bottle and all objects. Keep the base level and still. Taring with a bottle on it will make water measurements incorrect.',
                            confirmLabel: 'Tare empty base',
                          )) {
                            await _run(c.tare);
                          }
                        },
                  child: const Text('Tare empty base'),
                ),
                FilledButton.tonal(
                  onPressed: !c.isConnected || c.busy
                      ? null
                      : () => showDialog<void>(
                          context: context,
                          builder: (_) => CalibrationDialog(controller: c),
                        ),
                  child: const Text('Calibrate with known weight'),
                ),
              ],
            ),
          ],
        ),
      ),
      InfoCard(
        key: sections[2],
        title: '3  Schedule reminders',
        icon: Icons.notifications_active_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Choose when the bottle should remind you. Equal start and end times disable reminders.',
            ),
            const SizedBox(height: 16),
            if (s != null)
              SettingsEditor(key: _schedule, controller: c, scheduleOnly: true)
            else
              const Text('Connect to load your active window.'),
          ],
        ),
      ),
      InfoCard(
        key: sections[3],
        title: '4  Select your Classic phone',
        icon: Icons.phonelink_ring_outlined,
        child: PhoneSetup(controller: c),
      ),
    ];
  }

  List<Widget> _advanced() => [
    InfoCard(
      title: 'Device & link',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Firmware: ${c.snapshot?.text('firmware') ?? '—'} · Protocol: ${c.snapshot?.text('protocol') ?? '—'}',
          ),
          Text(
            'Connection: ${c.connectionLabel} · MTU: ${c.isConnected ? c.mtu : '—'} · writes ≤20 bytes',
          ),
          Text(
            'Raw scale: ${c.snapshot?.text('raw', '—') ?? '—'} · baseline: ${c.snapshot?.text('baseline_g', '—') ?? '—'} g',
          ),
          Text(
            'Selected Classic: ${c.snapshot?.text('phone_mac', 'none') ?? '—'}',
          ),
          Text(
            'App BLE peer (diagnostic): ${c.snapshot?.text('app_peer_mac', 'none') ?? '—'}',
          ),
          const SizedBox(height: 8),
          const Text(
            'The app BLE peer is diagnostic only, separate from the selected Classic identity. Saving an identity is not proof of reachability.',
          ),
          TextButton(
            onPressed: !c.isConnected || c.busy
                ? null
                : () async {
                    if (await confirmAction(
                      context,
                      title: 'Clear selected Classic phone?',
                      message: 'Remove the saved Classic target and invalidate its presence. Alerts stay suppressed until you explicitly select another phone. The diagnostic BLE peer, networks and calibration are kept.',
                      confirmLabel: 'Clear Classic phone',
                    )) {
                      await _run(c.clearPhone);
                    }
                  },
            child: const Text('Clear selected Classic phone'),
          ),
        ],
      ),
    ),
    InfoCard(
      title: 'Flash storage (NVS)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Stored = persisted in flash. Firmware default = usable without an override. Scale tare/calibration need setup; classic_mac is required for alerts and classic_name is optional. BLE peer, Wi-Fi, baseline and legacy keys are diagnostic/optional, never presence. Secrets are never shown.',
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: !c.isConnected || c.busy
                  ? null
                  : () => _run(c.refreshNvs),
              child: Text(c.nvsLoading ? 'Reading…' : 'Read all NVS keys'),
            ),
          ),
          if (c.nvsError != null)
            Text(
              c.nvsError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (c.nvsComplete && c.nvsRequiredMissing.isNotEmpty)
            Text(
              'Scale setup needed: ${c.nvsRequiredMissing.join(', ')}. Use Setup to tare / calibrate.',
            ),
          if (c.nvsComplete && c.nvsUnreported.isNotEmpty)
            Text(
              '${c.nvsUnreported.length} known keys not reported by this firmware (not automatically faults).',
            ),
          const SizedBox(height: 12),
          for (final entry in c.nvsEntries.values) _nvsTile(entry),
          if (c.nvsComplete)
            for (final key in c.nvsUnreported)
              _nvsTile(NvsEntry(key, null, false), unreported: true),
        ],
      ),
    ),
    InfoCard(
      title: 'Live status snapshot',
      child: c.snapshot == null
          ? const Text('Connect to see live status.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in c.snapshot!.data.entries)
                  if (entry.key != 'settings' && entry.key != 'networks')
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${entry.key}: ${c.safeText(entry.value.toString())}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
              ],
            ),
    ),
    InfoCard(
      title: 'Command & event log',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Newest first · bounded history · passwords and identity keys hidden. ACK means accepted, not necessarily internet success.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: c.clearLog,
              child: const Text('Clear logs'),
            ),
          ),
          if (c.log.isEmpty) const Text('No commands yet.'),
          for (final line in c.log)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                line,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
        ],
      ),
    ),
  ];

  Widget _nvsTile(NvsEntry entry, {bool unreported = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          entry.key,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
            fontSize: 12,
          ),
        ),
        Text(
          '${c.safeText(entry.displayValue)} · ${unreported ? 'Not reported' : entry.classification}',
          style: TextStyle(
            color: !unreported && entry.requiredMissing
                ? Theme.of(context).colorScheme.error
                : null,
          ),
        ),
      ],
    ),
  );
}

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });
  final String title;
  final Widget child;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    ),
  );
}

class CalibrationDialog extends StatefulWidget {
  const CalibrationDialog({super.key, required this.controller});
  final BottleBleController controller;
  @override
  State<CalibrationDialog> createState() => _CalibrationDialogState();
}

class _CalibrationDialogState extends State<CalibrationDialog> {
  final _grams = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _confirmed = false;
  bool _saving = false;
  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Calibrate safely'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tare the empty base first. Place a known reference weight, keep it still, and enter its actual mass.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _grams,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Reference weight (g)',
              ),
              validator: (value) {
                final n = double.tryParse((value ?? '').replaceAll(',', '.'));
                return n == null || !n.isFinite || n <= 0
                    ? 'Enter a positive weight.'
                    : null;
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _confirmed = v == true),
              title: const Text('Known weight is placed on the tared base'),
            ),
            if (_saving) const LinearProgressIndicator(),
            if (!_saving && widget.controller.bannerError != null)
              Text(
                widget.controller.bannerError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: !_confirmed || _saving
            ? null
            : () async {
                if (!_form.currentState!.validate()) return;
                setState(() => _saving = true);
                try {
                  await widget.controller.calibrate(
                    double.parse(_grams.text.replaceAll(',', '.')),
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (_) {
                  if (mounted) setState(() => _saving = false);
                }
              },
        child: Text(_saving ? 'Waiting for bottle…' : 'Calibrate'),
      ),
    ],
  );
}

String _sourceLabel(String source) => switch (source) {
  'ntp' => 'internet (NTP)',
  'app' => 'app clock fallback',
  'rtc' => 'device clock',
  _ => 'not synced',
};
String _scaleLabel(String state) => switch (state) {
  'ready' => 'Ready',
  'need_tare' => 'Tare the empty base',
  'need_cal' => 'Calibrate with a known weight',
  'fault' => 'Sensor fault — check base / wiring',
  'no_data' => 'Waiting for sensor',
  'measuring' => 'Measurement in progress',
  _ => state,
};
String _stateLabel(String state) => switch (state) {
  'warming' => 'Getting ready',
  'idle' => 'Ready for your next sip',
  'missing' => 'Bottle away from base',
  'settling' => 'Letting the bottle settle',
  'reminder' => 'Time for a sip',
  'missing_alert' => 'Please return the bottle',
  'paused' => 'Reminders paused',
  'scale_error' => 'Scale needs attention',
  _ => state,
};

/// Prefer the countdown whenever the bottle reports one. Presence freshness is
/// checked automatically when an alert is due; it should not hide the schedule.
String _nextCheckLabel(BottleBleController c, BottleStatus? s) {
  if (s == null) return 'Waiting for app connection';
  final seconds = s.number('next_check_sec');
  final countdown = seconds == null
      ? null
      : 'In ${(seconds / 60).ceil().clamp(0, 9999)} min';
  if (!s.flag('clock_valid')) return 'Sync clock';
  if (!isClassicAddress(s.data['phone_mac'])) {
    return countdown == null
        ? 'Select a Classic phone in Setup'
        : '$countdown · no phone';
  }
  if (!s.flag('active')) {
    return countdown == null
        ? 'Outside the active window'
        : '$countdown · outside the active window';
  }
  if (countdown == null) return 'Waiting for device';
  if (c.presenceState == 'not_configured') {
    return '$countdown · no phone';
  }
  return countdown;
}

class TimeSetup extends StatefulWidget {
  const TimeSetup({super.key, required this.controller});
  final BottleBleController controller;
  @override
  State<TimeSetup> createState() => _TimeSetupState();
}

class _TimeSetupState extends State<TimeSetup> {
  final _timezone = TextEditingController();
  bool _dirty = false;
  @override
  void dispose() {
    _timezone.dispose();
    super.dispose();
  }

  int? _tz() {
    final n = int.tryParse(_timezone.text);
    if (n == null || n < -720 || n > 840 || n % 15 != 0) {
      widget.controller.reportError(
        'Timezone must be −720 to 840 minutes in 15-minute increments.',
      );
      return null;
    }
    return n;
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.snapshot;
    if (!_dirty) _timezone.text = (s?.data['tz_min'] ?? '').toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s == null
              ? 'Connect to read the device clock.'
              : 'Clock ${s.flag('clock_valid') ? 'ready' : 'not set'} · ${_sourceLabel(s.text('time_source'))}',
        ),
        const SizedBox(height: 12),
        const Text(
          'Use your phone clock for a quick sync or save 2.4 GHz Wi-Fi for automatic internet time. Update the fixed offset when daylight saving changes.',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          key: ValueKey('timezone-${_timezone.text}'),
          initialValue: int.tryParse(_timezone.text),
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: const InputDecoration(
            labelText: 'Time zone (fixed UTC offset)',
            helperText:
                'Use the app timezone below, or choose your local offset.',
            helperMaxLines: 2,
          ),
          items: [
            for (var offset = -720; offset <= 840; offset += 15)
              DropdownMenuItem(
                value: offset,
                child: Text(
                  _timezoneLabel(offset),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: !c.isConnected || c.busy
              ? null
              : (value) => setState(() {
                  if (value != null) _timezone.text = value.toString();
                  _dirty = true;
                }),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton(
              onPressed: !c.isConnected || c.busy
                  ? null
                  : () => setState(() {
                      _timezone.text = DateTime.now().timeZoneOffset.inMinutes
                          .toString();
                      _dirty = true;
                    }),
              child: const Text('Use app timezone'),
            ),
            OutlinedButton(
              onPressed: !c.isConnected || c.busy
                  ? null
                  : () async {
                      final tz = _tz();
                      if (tz == null) return;
                      await _run(() => c.saveSettings({'tz_min': tz}));
                    },
              child: const Text('Save timezone'),
            ),
            FilledButton(
              onPressed: !c.isConnected || c.busy
                  ? null
                  : () async {
                      final tz = _tz();
                      if (tz == null) return;
                      await _run(() => c.syncTime(timezoneMinutes: tz));
                    },
              child: const Text('Sync from app clock'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        WifiSetup(controller: c),
      ],
    );
  }
}

String _timezoneLabel(int offset) {
  final absolute = offset.abs();
  final hours = (absolute ~/ 60).toString().padLeft(2, '0');
  final minutes = (absolute % 60).toString().padLeft(2, '0');
  const places = <int, String>{
    -600: 'Hawaii',
    -180: 'Argentina',
    0: 'UTC / Iceland',
    120: 'South Africa',
    180: 'Kenya / Saudi Arabia',
    240: 'UAE',
    330: 'India / Sri Lanka',
    345: 'Nepal',
    420: 'Thailand / Vietnam',
    480: 'Singapore / China',
    540: 'Japan / Korea',
    570: 'Darwin',
  };
  final place = places[offset];
  return 'UTC${offset < 0 ? '−' : '+'}$hours:$minutes${place == null ? '' : ' — $place'}';
}

class WifiSetup extends StatefulWidget {
  const WifiSetup({super.key, required this.controller});
  final BottleBleController controller;
  @override
  State<WifiSetup> createState() => _WifiSetupState();
}

class _WifiSetupState extends State<WifiSetup> {
  final _ssid = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  bool _manual = false;
  bool? _selectedSecured;

  void _selectNetwork(WifiNetwork network) {
    if (_ssid.text != network.ssid || _selectedSecured != network.secured) {
      _password.clear();
    }
    setState(() {
      _selectedSecured = network.secured;
      _ssid.text = network.ssid;
      _manual = false;
    });
  }

  Future<void> _search() async {
    try {
      await widget.controller.scanWifi();
    } catch (_) {
      // The controller exposes an actionable scan error next to Retry.
    }
  }

  @override
  void dispose() {
    _ssid.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.snapshot;
    final enabled = c.isConnected && !c.busy && !c.wifiTimeBusy && !_saving;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Internet time over Wi-Fi',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Wi-Fi: ${s?.text('wifi_state') ?? 'offline'}${(s?.text('wifi_ssid', '') ?? '').isEmpty ? '' : ' · ${s!.text('wifi_ssid')}'}',
          ),
          if (s != null && s.text('wifi_error', '').isNotEmpty)
            Text(
              'Wi-Fi error: ${c.safeText(s.text('wifi_error'))}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          const Text(
            'Up to four saved networks. Spaces are preserved in names and passwords. Saving starts an asynchronous connection; accepted does not mean synced. Wi-Fi turns off after its bounded sync attempt.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Search from the bottle’s location. Only 2.4 GHz networks are supported; 5 GHz-only networks cannot be used. Searching and selecting never save or connect.',
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('wifi-search'),
              onPressed: enabled ? _search : null,
              icon: c.scanBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(
                c.scanBusy
                    ? 'Searching…'
                    : c.scanError != null || c.scanComplete
                    ? 'Search again'
                    : 'Search networks',
              ),
            ),
          ),
          if (!c.isConnected)
            const Text('Connect to your bottle before searching.'),
          if (c.wifiTimeBusy)
            const Text(
              'Internet time sync is running. Wait for it to finish before searching or saving another network.',
            ),
          if (c.scanBusy)
            const Text(
              'The bottle is looking for nearby networks. This can take up to 25 seconds.',
            ),
          if (c.scanError != null) ...[
            Text(
              c.scanError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const Text(
              'Move the bottle closer to the router and search again. Check that 2.4 GHz is enabled; a hidden network can be entered manually below.',
            ),
          ],
          if (c.scanComplete && !c.scanBusy) ...[
            if (c.wifiNetworks.isEmpty)
              const Text(
                'No visible networks found. Move the bottle closer to your router and search again. Enable 2.4 GHz (not 5 GHz-only), or enter a hidden network manually below.',
              ),
            for (final network in c.wifiNetworks)
              ListTile(
                key: ValueKey('wifi-result-${network.ssid}'),
                contentPadding: EdgeInsets.zero,
                enabled: enabled,
                selected: _ssid.text == network.ssid,
                leading: Icon(network.secured ? Icons.wifi_lock : Icons.wifi),
                title: Text(network.ssid),
                subtitle: Text(
                  '${network.signalLabel} · ${network.rssi} dBm\n${network.secured ? 'Password required' : 'Open network'}',
                ),
                trailing: _ssid.text == network.ssid
                    ? const Icon(Icons.check_circle_outline)
                    : null,
                onTap: enabled ? () => _selectNetwork(network) : null,
              ),
            if (c.scanTruncated)
              const Text(
                'Showing the 15 strongest network names. Move the bottle closer to your router and retry if yours is missing.',
              ),
            if (c.scanHiddenCount > 0)
              const Text(
                'Hidden networks were also detected. Use hidden/manual entry if needed.',
              ),
          ],
          TextButton.icon(
            key: const Key('wifi-manual-toggle'),
            onPressed: enabled
                ? () => setState(() => _manual = !_manual)
                : null,
            icon: Icon(_manual ? Icons.expand_less : Icons.expand_more),
            label: const Text('Hidden / manual network'),
          ),
          if (_manual)
            TextFormField(
              key: const Key('wifi-ssid'),
              controller: _ssid,
              enabled: enabled,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Network name (SSID)',
              ),
              onChanged: (_) => setState(() {
                _password.clear();
                _selectedSecured = null;
              }),
              validator: (v) => BottleProtocol.validateWifi(v ?? '', ''),
            )
          else
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Selected network'),
              child: Text(
                _ssid.text.isEmpty ? 'Choose a network above' : _ssid.text,
              ),
            ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('wifi-password'),
            controller: _password,
            enabled: enabled && _ssid.text.isNotEmpty,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Wi-Fi password',
              helperText: 'Leave empty only for an open network',
              helperMaxLines: 2,
            ),
            validator: (v) {
              if (_selectedSecured == true && (v ?? '').isEmpty) {
                return 'Enter this network’s Wi-Fi password.';
              }
              return BottleProtocol.validateWifi(_ssid.text, v ?? '');
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.tonalIcon(
                onPressed: !enabled || _ssid.text.isEmpty
                    ? null
                    : () async {
                        if (!_form.currentState!.validate()) return;
                        setState(() => _saving = true);
                        try {
                          await c.addWifi(_ssid.text, _password.text);
                          if (mounted) _password.clear();
                        } catch (_) {
                          /* Do not claim success; retain draft to retry. */
                        } finally {
                          if (mounted) setState(() => _saving = false);
                        }
                      },
                icon: const Icon(Icons.wifi),
                label: Text(_saving ? 'Waiting for bottle…' : 'Save and sync'),
              ),
              OutlinedButton(
                onPressed: !enabled
                    ? null
                    : () async {
                        try {
                          await c.syncWifi();
                        } catch (_) {}
                      },
                child: const Text('Sync internet time now'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Saved networks (${s?.networks.length ?? 0}/4)',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (s?.networks.isEmpty ?? true)
            const Text(
              'No networks reported. App clock sync works without Wi-Fi.',
            ),
          for (final network in s?.networks ?? <Map<String, dynamic>>[])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                network['secured'] == true ? Icons.wifi_lock : Icons.wifi,
              ),
              title: Text(network['ssid']?.toString() ?? 'Unknown network'),
              subtitle: Text(
                network['secured'] == true
                    ? 'Password saved (never read back)'
                    : 'Open network',
              ),
              trailing: IconButton(
                tooltip: 'Remove network',
                onPressed: !enabled
                    ? null
                    : () async {
                        final ssid = network['ssid'].toString();
                        if (await confirmAction(
                          context,
                          title: 'Remove network?',
                          message:
                              'Remove “$ssid” from the bottle? You will need its password to add it again.',
                          confirmLabel: 'Remove',
                        )) {
                          try {
                            await c.removeWifi(ssid);
                          } catch (_) {}
                        }
                      },
                icon: const Icon(Icons.delete_outline),
              ),
            ),
        ],
      ),
    );
  }
}
