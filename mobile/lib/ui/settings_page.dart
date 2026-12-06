import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../ble/bottle_controller.dart';
import '../logic/hydration.dart';
import '../protocol/bottle_protocol.dart';
import '../theme/hydrate_theme.dart';
import 'advanced_page.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.model, required this.now});
  final AppModel model;
  final DateTime now;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _grams = TextEditingController(text: '500');
  final _password = TextEditingController();
  String? _network;
  bool _secured = true;
  int _reference = 500;
  double? _intervalDraft;

  AppModel get model => widget.model;

  @override
  void dispose() {
    _grams.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final bottle = model.bottle;
    final connected = bottle.isConnected && !bottle.busy;
    final settings = bottle.snapshot?.settings ?? const <String, dynamic>{};
    final start = settings['start_min'] is int
        ? settings['start_min'] as int
        : model.prefs.startMin;
    final end = settings['end_min'] is int
        ? settings['end_min'] as int
        : model.prefs.endMin;
    final interval = settings['interval_min'] is int
        ? settings['interval_min'] as int
        : model.prefs.intervalMin;
    final color = settings['color'] is int ? settings['color'] as int : null;
    final beep = settings['beep_type'] is int ? settings['beep_type'] as int : 1;
    final muted = settings['dnd'] == true;
    final scale = bottle.snapshot?.text('scale_state') ?? 'offline';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          'Daily goal, quiet hours, and the bottle itself.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: HydrateColors.textMuted,
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle(
          'Daily goal',
          help:
              'This is how much water you want to finish today. Only this phone remembers it. The bottle still counts what you actually drink.',
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${model.prefs.goalMl} ml',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              const Text('A target for the ring on Home. Only this phone keeps it.'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final goal in [1800, 2200, 2600, 3000])
                    ChoiceChip(
                      label: Text('$goal ml'),
                      selected: model.prefs.goalMl == goal,
                      onSelected: (_) => model.prefs.setGoal(goal),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: () => model.prefs.setGoal(model.prefs.goalMl - 100),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    onPressed: () => model.prefs.setGoal(model.prefs.goalMl + 100),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('Reminders'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Remind me on this phone'),
                        Text(
                          'A notification during the hours below. The bottle’s own beep still needs this app nearby.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: HydrateColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const InfoHint(
                    title: 'Remind me on this phone',
                    message:
                        'This phone can nudge you even if you are not looking at the app. The bottle’s own beep still needs the app to be nearby.',
                  ),
                  Switch(
                    value: model.prefs.notifications,
                    onChanged: (value) => unawaited(model.setNotifications(value)),
                  ),
                ],
              ),
              const Divider(),
              Row(
                children: [
                  Expanded(child: Text('How often · every $interval min')),
                  const InfoHint(
                    title: 'How often',
                    message:
                        'How long the bottle waits before it reminds you again. A shorter gap means more reminders through the day.',
                  ),
                ],
              ),
              Slider(
                min: 15,
                max: 120,
                divisions: 7,
                value: (_intervalDraft ?? interval.clamp(15, 120)).toDouble(),
                label: '${(_intervalDraft ?? interval).round()} min',
                onChanged: connected
                    ? (value) => setState(() => _intervalDraft = value)
                    : null,
                onChangeEnd: connected
                    ? (value) => _run(() async {
                        setState(() => _intervalDraft = null);
                        await bottle.saveSettings({'interval_min': value.round()});
                      })
                    : null,
              ),
              if (!connected)
                const Text('Connect the bottle to change how often it checks.'),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Starts'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatClock(start)),
                    const InfoHint(
                      title: 'Starts',
                      message:
                          'The bottle stays quiet before this time. Pick when your day usually begins.',
                    ),
                  ],
                ),
                onTap: connected ? () => _pickTime(start, true) : null,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ends'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatClock(end)),
                    const InfoHint(
                      title: 'Ends',
                      message:
                          'After this time the bottle goes quiet. That is night mode, and reminders pause until morning.',
                    ),
                  ],
                ),
                onTap: connected ? () => _pickTime(end, false) : null,
              ),
              Text(
                start == end
                    ? 'The same start and end turns bottle reminders off.'
                    : 'Outside these hours the bottle stays quiet. That is night mode.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: HydrateColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle(
          'Bottle light',
          help:
              'This is the colour the bottle glows while it is resting. Off means there is no glow. The same colour is used when it is time for a sip.',
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('The glow while the bottle is resting.'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                children: [
                  for (final choice in ledChoices)
                    _Swatch(
                      name: choice.$1,
                      color: Color(0xFF000000 | choice.$2),
                      selected: color == choice.$2,
                      onTap: connected
                          ? () => _run(
                              () => bottle.saveSettings({
                                'color': choice.$2,
                                'reminder_color': choice.$2,
                              }),
                            )
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Text('Bottle sound')),
                  InfoHint(
                    title: 'Bottle sound',
                    message:
                        'How the bottle beeps when it is time for a sip. Off means no beep at all.',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final choice in beepChoices)
                    ChoiceChip(
                      label: Text(choice.$1),
                      selected: beep == choice.$2,
                      onSelected: connected
                          ? (_) => _run(
                              () => bottle.saveSettings({'beep_type': choice.$2}),
                            )
                          : null,
                    ),
                ],
              ),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mute the beep'),
                        Text('The light still comes on.'),
                      ],
                    ),
                  ),
                  const InfoHint(
                    title: 'Mute the beep',
                    message:
                        'Stops the sound without turning the light off. Useful in a meeting or when someone is asleep nearby.',
                  ),
                  Switch(
                    value: muted,
                    onChanged: connected
                        ? (value) => _run(() => bottle.saveSettings({'dnd': value}))
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle(
          'Set up the bottle scale',
          help:
              'The bottle weighs what is on the base. First tell it the base is empty, then save a weight you already know, such as a 500 gram packet.',
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_scaleWords(scale)),
              const SizedBox(height: 8),
              const Text(
                '1. Take the bottle and anything else off the base. The base should be empty and still.',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: connected ? _tare : null,
                      child: const Text('Set empty bottle'),
                    ),
                  ),
                  const InfoHint(
                    title: 'Set empty bottle',
                    message:
                        'Tell the scale that nothing is sitting on the base. Take the bottle off first, or the water count will be wrong.',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '2. Put a known weight on the empty base, then save it. A 500 g kitchen weight is a good choice.',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final grams in [100, 250, 500])
                    ChoiceChip(
                      label: Text('$grams g'),
                      selected: _reference == grams,
                      onSelected: (_) => setState(() {
                        _reference = grams;
                        _grams.text = '$grams';
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _grams,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Known weight in grams',
                  helperText: 'Between 1 and 10000.',
                  suffixIcon: InfoHint(
                    title: 'Known weight',
                    message:
                        'Put something you already know the weight of on the empty base, then save that number. The bottle uses it to measure water.',
                  ),
                ),
                onChanged: (value) => _reference = int.tryParse(value) ?? _reference,
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: connected ? _calibrate : null,
                child: const Text('Save this weight'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle(
          'Bottle clock',
          help:
              'Reminders need the right time. You can see the bottle’s clock here, set it from this phone, or let Wi-Fi fetch it from the internet.',
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ClockReadout(bottle: bottle, now: widget.now),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: connected ? _setFromPhone : null,
                      child: const Text('Set from this phone'),
                    ),
                  ),
                  const InfoHint(
                    title: 'Set from this phone',
                    message:
                        'Copies this phone’s time and time zone onto the bottle. The bottle will say the time came from the phone, not from the internet.',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: connected ? _pickTimeZone : null,
                      child: const Text('Change time zone'),
                    ),
                  ),
                  const InfoHint(
                    title: 'Time zone',
                    message:
                        'The bottle keeps a fixed difference from world time, such as India at UTC+5:30. It does not change by itself when clocks go forward or back.',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text('Get the time from Wi-Fi'),
                  ),
                  InfoHint(
                    title: 'Wi-Fi time',
                    message:
                        'The bottle can set its clock from a saved home network. It only uses 2.4 GHz Wi-Fi, the older band most routers still share.',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                wifiTimeWords(bottle.snapshot?.text('wifi_state', 'idle') ?? 'idle'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: HydrateColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: connected ? () => _run(bottle.syncWifi) : null,
                child: const Text('Update time from Wi-Fi'),
              ),
              const SizedBox(height: 12),
              for (final network in bottle.snapshot?.networks ?? const [])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(network['ssid']?.toString() ?? 'Network'),
                  subtitle: Text(network['secured'] == true ? 'Password saved' : 'Open network'),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: connected && network['ssid'] is String
                        ? () => _run(
                            () => bottle.removeWifi(network['ssid'] as String),
                          )
                        : null,
                  ),
                ),
              OutlinedButton(
                onPressed: connected ? () => _run(bottle.scanWifi) : null,
                child: Text(bottle.scanBusy ? 'Looking for networks…' : 'Search for networks'),
              ),
              for (final network in bottle.wifiNetworks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(network.ssid),
                  subtitle: Text(network.signalLabel),
                  selected: _network == network.ssid,
                  onTap: () => setState(() {
                    _network = network.ssid;
                    _secured = network.secured;
                    _password.clear();
                  }),
                ),
              if (_network != null) ...[
                if (_secured)
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Wi-Fi password'),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: connected
                      ? () => _run(() async {
                          await bottle.addWifi(_network!, _password.text);
                          _password.clear();
                        })
                      : null,
                  child: Text('Save $_network'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle(
          'Nearby phone',
          help:
              'The bottle looks for this phone before it beeps, so it stays quiet when you are away from home.',
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The bottle checks that a phone is nearby before it beeps. Pick this phone from a search.',
              ),
              const SizedBox(height: 8),
              Text(
                _phoneLabel(bottle.snapshot),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: connected ? () => _run(bottle.scanPhones) : null,
                child: Text(bottle.phoneScanBusy ? 'Searching…' : 'Search for phones'),
              ),
              for (final phone in bottle.phones)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(phone.label),
                  subtitle: const Text('Tap to use this phone'),
                  onTap: connected ? () => _choosePhone(phone) : null,
                ),
              if (bottle.snapshot?.data['phone_mac'] != null)
                TextButton(
                  onPressed: connected ? () => _run(bottle.clearPhone) : null,
                  child: const Text('Forget this phone'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('This bottle'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _info('Name', bottle.connected?.name ?? bottle.remembered?.name ?? 'No bottle yet'),
              _info('Connection', bottle.isConnected ? 'Connected' : bottle.connectionLabel),
              _info(
                'Software',
                bottle.snapshot == null ? '—' : bottle.snapshot!.text('firmware', '—'),
              ),
              const SizedBox(height: 8),
              if (bottle.isConnected)
                Row(
                  children: [
                    TextButton(
                      onPressed: () => _run(bottle.disconnect),
                      child: const Text(
                        'Disconnect',
                        style: TextStyle(color: HydrateColors.error),
                      ),
                    ),
                    const InfoHint(
                      title: 'Disconnect',
                      message:
                          'Stops talking to the bottle for now. This phone can connect again the next time you open the app.',
                    ),
                  ],
                ),
              if (bottle.remembered != null)
                Row(
                  children: [
                    TextButton(
                      onPressed: _forget,
                      child: const Text('Forget saved bottle'),
                    ),
                    const InfoHint(
                      title: 'Forget saved bottle',
                      message:
                          'This phone will stop reconnecting on its own until you choose the bottle again.',
                    ),
                  ],
                ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdvancedPage(model: model),
                  ),
                ),
                child: const Text('Advanced'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: HydrateColors.textMuted))),
          Flexible(
            child: Text(value, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }

  Future<void> _setFromPhone() {
    return _run(
      () => model.bottle.syncTime(
        timezoneMinutes: snapTimezone(DateTime.now().timeZoneOffset.inMinutes),
      ),
    );
  }

  Future<void> _pickTimeZone() async {
    final current = model.bottle.snapshot?.number('tz_min')?.toInt() ??
        snapTimezone(DateTime.now().timeZoneOffset.inMinutes);
    var selected = snapTimezone(current);
    final saved = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SizedBox(
                height: 420,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Time zone')),
                          TextButton(
                            onPressed: () => Navigator.pop(context, selected),
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          for (var offset = -720; offset <= 840; offset += 15)
                            ListTile(
                              selected: selected == offset,
                              title: Text(timezoneWords(offset)),
                              onTap: () => setSheetState(() => selected = offset),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (saved == null) return;
    await _run(() => model.bottle.saveSettings({'tz_min': saved}));
  }

  Future<void> _pickTime(int current, bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    await _run(
      () => model.bottle.saveSettings({
        start ? 'start_min' : 'end_min': minute,
      }),
    );
  }

  Future<void> _tare() async {
    final ok = await confirmAction(
      context,
      title: 'Is the base empty?',
      message:
          'Take the bottle off. Leave the base bare, level, and still. Setting it with the bottle on will make the water count wrong.',
      confirmLabel: 'Set empty bottle',
    );
    if (ok) await _run(model.bottle.tare);
  }

  Future<void> _calibrate() async {
    final grams = num.tryParse(_grams.text.trim());
    if (grams == null) {
      model.bottle.reportError('Enter the weight in grams, such as 500.');
      return;
    }
    final ok = await confirmAction(
      context,
      title: 'Is the known weight on the base?',
      message:
          'The bottle should be off the base. Only the known weight should be on it.',
      confirmLabel: 'Save this weight',
    );
    if (ok) await _run(() => model.bottle.calibrate(grams));
  }

  Future<void> _choosePhone(ClassicPhone phone) async {
    final ok = await confirmAction(
      context,
      title: 'Use ${phone.label}?',
      message: 'The bottle will look for this phone before it beeps.',
      confirmLabel: 'Use this phone',
    );
    if (ok) await _run(() => model.bottle.selectPhone(phone.address));
  }

  Future<void> _forget() async {
    final ok = await confirmAction(
      context,
      title: 'Forget this bottle?',
      message: 'This phone will stop reconnecting until you choose the bottle again.',
      confirmLabel: 'Forget',
    );
    if (ok) await _run(model.bottle.forget);
  }
}

class _ClockReadout extends StatelessWidget {
  const _ClockReadout({required this.bottle, required this.now});

  final BottleController bottle;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final clock = describeBottleClock(
      connected: bottle.isConnected,
      status: bottle.snapshot,
      now: now,
      reportedAt: bottle.lastStatusAt,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          clock.timeLabel,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (clock.dateLabel != null) Text(clock.dateLabel!),
        const SizedBox(height: 4),
        Text(
          clock.zoneLabel == null
              ? clock.sourceLabel
              : '${clock.sourceLabel} ${clock.zoneLabel}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: HydrateColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final off = color.toARGB32() & 0xFFFFFF == 0;
    return Tooltip(
      message: name,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: off ? HydrateColors.muted : color,
            border: Border.all(
              color: selected ? HydrateColors.text : HydrateColors.border,
              width: selected ? 3 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

String _scaleWords(String scale) => switch (scale) {
  'ready' => 'The scale is ready.',
  'need_tare' => 'Set the empty base first.',
  'need_cal' => 'The empty base is set. Add a known weight next.',
  'fault' => 'The scale needs a check. Restart the bottle and try again.',
  'no_data' => 'Waiting for the scale.',
  'measuring' => 'The scale is working. Wait a moment.',
  _ => 'Connect the bottle to set up the scale.',
};

String _phoneLabel(BottleStatus? status) {
  final name = status?.data['phone_name']?.toString();
  if (name != null && name.isNotEmpty && name != 'null') return name;
  if (status?.data['phone_mac'] != null) return 'A phone is saved';
  return 'No phone selected';
}
