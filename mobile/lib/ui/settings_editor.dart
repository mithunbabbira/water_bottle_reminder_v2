import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../ble/bottle_controller.dart';
import '../protocol/bottle_protocol.dart';
import 'widgets.dart';

class SettingsEditor extends StatefulWidget {
  const SettingsEditor({super.key, required this.controller});
  final BottleController controller;

  @override
  State<SettingsEditor> createState() => SettingsEditorState();
}

class SettingsEditorState extends State<SettingsEditor> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Set<String> _dirty = {};
  Map<String, dynamic> _source = {};
  bool? _dnd;
  int? _beep;
  bool _saving = false;
  late final String? _bottleId = widget.controller.connected?.id;
  bool get _sameBottle =>
      _bottleId != null && _bottleId == widget.controller.connected?.id;
  bool get _enabled =>
      _sameBottle &&
      !widget.controller.stale &&
      !widget.controller.busy &&
      !_saving;

  Future<void> _pickTime(String key) async {
    final value = _parse(key);
    final time = await showTimePicker(
      context: context,
      initialTime: value == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: value ~/ 60, minute: value % 60),
      helpText: key == 'start_min' ? 'Start reminders' : 'End reminders',
    );
    if (!mounted || time == null) return;
    _fields[key]!.text =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    _changed(key);
  }

  static const _labels = {
    'start_min': 'Active from',
    'end_min': 'Active until',
    'interval_min': 'Reminder interval',
    'missing_sec': 'Bottle away',
    'beep_delay_sec': 'Beep delay (seconds)',
    'drink_grams': 'Minimum sip',
    'settle_ms': 'Settling time',
    'reminder_color': 'Sip reminder color (#RRGGBB)',
    'missing_color': 'Missing bottle color (#RRGGBB)',
  };
  static const _helpers = {
    'start_min': '24-hour local time',
    'end_min': 'May cross midnight',
    'interval_min': '1–240 minutes',
    'missing_sec': '10–3600 seconds away before alert',
    'beep_delay_sec': '0–30 seconds after the light',
    'drink_grams': '5–500 grams. Small sips accumulate.',
    'settle_ms': '500–5000 ms for a stable measurement',
    'reminder_color': '000000 turns the reminder light off',
    'missing_color': 'Independent of the sip reminder light',
  };
  static const _palette = <(String, int)>[
    ('Aqua', 0x00c8ff),
    ('Violet', 0x8000ff),
    ('Amber', 0xffb400),
    ('Green', 0x28dc50),
    ('Rose', 0xff2850),
    ('Off', 0),
  ];

  @override
  void initState() {
    super.initState();
    for (final key in _labels.keys) {
      _fields[key] = TextEditingController();
    }
    _load();
    widget.controller.addListener(_refresh);
  }

  void _refresh() {
    if (!mounted) return;
    final incoming = widget.controller.snapshot?.settings ?? {};
    setState(() {
      if (_sameBottle &&
          _dirty.isEmpty &&
          !_saving &&
          !mapEquals(_source, incoming)) {
        _load();
      }
    });
  }

  void _load() {
    _source = widget.controller.snapshot?.settings ?? {};
    for (final entry in _fields.entries) {
      final value = _source[entry.key];
      entry.value.text = value == null
          ? ''
          : entry.key.endsWith('_color') && value is int
          ? value.toRadixString(16).padLeft(6, '0').toUpperCase()
          : (entry.key == 'start_min' || entry.key == 'end_min') && value is int
          ? '${(value ~/ 60).toString().padLeft(2, '0')}:${(value % 60).toString().padLeft(2, '0')}'
          : value.toString();
    }
    _dnd = _source['dnd'] is bool ? _source['dnd'] as bool : null;
    _beep =
        _source['beep_type'] is int &&
            (_source['beep_type'] as int) >= 0 &&
            (_source['beep_type'] as int) <= 3
        ? _source['beep_type'] as int
        : null;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  int? _parse(String key) {
    final text = _fields[key]!.text;
    if (key == 'start_min' || key == 'end_min') {
      final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(text);
      if (match == null) return null;
      final hours = int.parse(match[1]!);
      final minutes = int.parse(match[2]!);
      return hours <= 23 && minutes <= 59 ? hours * 60 + minutes : null;
    }
    if (key.endsWith('_color')) {
      final value = text.startsWith('#') ? text.substring(1) : text;
      return RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)
          ? int.parse(value, radix: 16)
          : null;
    }
    return int.tryParse(text);
  }

  String? _validate(String key) {
    if (!_dirty.contains(key)) return null;
    final value = _parse(key);
    if (value == null) {
      return key.endsWith('_color')
          ? 'Enter six hex digits.'
          : key == 'start_min' || key == 'end_min'
          ? 'Use HH:mm (00:00–23:59).'
          : 'Enter a whole number.';
    }
    return BottleProtocol.validateSettings({key: value});
  }

  void _changed(String key) => setState(() {
    final value = key == 'dnd'
        ? _dnd
        : key == 'beep_type'
        ? _beep
        : _parse(key);
    if (value != null && value == widget.controller.snapshot?.settings[key]) {
      _dirty.remove(key);
      if (_dirty.isEmpty &&
          !mapEquals(_source, widget.controller.snapshot?.settings)) {
        _load();
      }
    } else {
      _dirty.add(key);
    }
  });

  Future<void> _save() async {
    if (!_enabled || _dirty.isEmpty) return;
    FocusScope.of(context).unfocus();
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context, alignment: .25);
      return;
    }
    final fields = <String, dynamic>{};
    for (final key in _dirty) {
      fields[key] = key == 'dnd'
          ? _dnd
          : key == 'beep_type'
          ? _beep
          : _parse(key);
    }
    setState(() => _saving = true);
    try {
      await widget.controller.saveSettings(fields);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Saved and verified on your bottle.')),
        );
      setState(() {
        _dirty.clear();
        _load();
      });
    } catch (_) {
      /* Keep unsaved drafts and the controller's visible error. */
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    final keys = _labels.keys.toList();
    final start = _parse('start_min');
    final end = _parse('end_min');
    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        FilledButton(
          onPressed: enabled && _dirty.isNotEmpty ? _save : null,
          child: Text(_saving ? 'Saving…' : 'Save settings'),
        ),
        if (_dirty.isNotEmpty)
          TextButton(
            onPressed: !enabled
                ? null
                : () => setState(() {
                    _dirty.clear();
                    _load();
                  }),
            child: const Text('Discard edits'),
          ),
      ],
    );
    final content = Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _saving
                ? 'Saving and verifying on the bottle…'
                : _dirty.isEmpty
                ? 'Device values loaded · edit, then save'
                : 'Unsaved changes · not yet applied to bottle',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          Text('Schedule', style: Theme.of(context).textTheme.titleMedium),
          if (start != null && end != null && start >= end)
            Text(
              start == end
                  ? 'Same times disable reminders.'
                  : 'Reminders continue after midnight.',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final double width = constraints.maxWidth;
              final split =
                  width >= 308 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 16;
              return Wrap(
                spacing: 18,
                runSpacing: 20,
                children: [
                  for (final key in keys)
                    SizedBox(
                      width: split && (key == 'start_min' || key == 'end_min')
                          ? (width - 18) / 2
                          : width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (key == 'missing_sec' ||
                              key == 'drink_grams' ||
                              key == 'reminder_color')
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                switch (key) {
                                  'missing_sec' => 'Alert timing',
                                  'drink_grams' => 'Weighing',
                                  _ => 'Light colours',
                                },
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          TextFormField(
                            key: ValueKey('setting-$key'),
                            controller: _fields[key],
                            enabled: enabled,
                            keyboardType:
                                key.endsWith('_color') ||
                                    key == 'start_min' ||
                                    key == 'end_min'
                                ? TextInputType.text
                                : TextInputType.number,
                            decoration: InputDecoration(
                              labelText: _labels[key],
                              suffixIcon: key == 'start_min' || key == 'end_min'
                                  ? IconButton(
                                      tooltip: key == 'start_min'
                                          ? 'Pick start time'
                                          : 'Pick end time',
                                      onPressed: enabled
                                          ? () => _pickTime(key)
                                          : null,
                                      icon: const Icon(Icons.schedule_rounded),
                                    )
                                  : null,
                              helperText: _source[key] == null
                                  ? 'Not reported by device; no value assumed'
                                  : _helpers[key],
                              helperMaxLines: 3,
                              errorMaxLines: 3,
                            ),
                            onChanged: (_) => _changed(key),
                            validator: (_) => _validate(key),
                          ),
                          if (key == 'interval_min')
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final minutes in [15, 30, 45, 60])
                                  ChoiceChip(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    labelPadding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                    label: Text('$minutes min'),
                                    showCheckmark: false,
                                    selected: _parse(key) == minutes,
                                    onSelected: !enabled
                                        ? null
                                        : (_) {
                                            _fields[key]!.text = minutes
                                                .toString();
                                            _changed(key);
                                          },
                                  ),
                              ],
                            ),
                          if (key.endsWith('_color')) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final color in _palette)
                                  Tooltip(
                                    message: color.$1,
                                    child: ActionChip(
                                      avatar: CircleAvatar(
                                        backgroundColor: Color(
                                          0xff000000 | color.$2,
                                        ),
                                        radius: 7,
                                      ),
                                      label: Text(color.$1),
                                      onPressed: !enabled
                                          ? null
                                          : () {
                                              _fields[key]!.text = color.$2
                                                  .toRadixString(16)
                                                  .padLeft(6, '0')
                                                  .toUpperCase();
                                              _changed(key);
                                            },
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          ...[
            const SizedBox(height: 24),
            DropdownButtonFormField<int>(
              key: ValueKey('beep-$_beep'),
              initialValue: _beep,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Alert sound'),
              hint: const Text('Not reported by device'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Off')),
                DropdownMenuItem(value: 1, child: Text('Single beep')),
                DropdownMenuItem(value: 2, child: Text('Double beep')),
                DropdownMenuItem(value: 3, child: Text('Long beep')),
              ],
              onChanged: !enabled
                  ? null
                  : (value) {
                      _beep = value;
                      _changed('beep_type');
                    },
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mute sound (Do not disturb)'),
              subtitle: Text(
                _dnd == null
                    ? 'Not reported by device'
                    : 'Keeps reminder lights on, but silences the buzzer',
              ),
              value: _dnd == true,
              onChanged: !enabled || _dnd == null
                  ? null
                  : (value) {
                      _dnd = value;
                      _changed('dnd');
                    },
            ),
            const SizedBox(height: 8),
            const Text(
              'Use Settings to change the time zone or select a phone.',
            ),
          ],
        ],
      ),
    );
    return PopScope<void>(
      canPop: _dirty.isEmpty && !_saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _saving || _dirty.isEmpty) return;
        final leave = await confirmAction(
          context,
          title: 'Discard unsaved changes?',
          message: 'Your bottle will keep its last saved settings.',
          confirmLabel: 'Discard',
        );
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Bottle controls')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 700),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!_sameBottle || widget.controller.stale)
                            const Text(
                              'Waiting for the same bottle to reconnect. Edits are kept here.',
                            ),
                          if (widget.controller.bannerError != null)
                            Text(
                              widget.controller.bannerError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: content,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_dirty.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .21,
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      child: actions,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
