import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'bottle_ble_controller.dart';
import 'bottle_protocol.dart';

/// Passive check only. Duplicate status pushes and controller notifications
/// must not count as independent samples.
class ScaleCheck extends StatefulWidget {
  const ScaleCheck({super.key, required this.controller});
  final BottleBleController controller;
  @override
  State<ScaleCheck> createState() => _ScaleCheckState();
}

class _ScaleCheckState extends State<ScaleCheck> {
  final _field = TextEditingController();
  final _readings = <double>[];
  double? _reference;
  String? _error;
  BottleStatus? _seen;
  DateTime? _last;
  int? _uptime;
  static const _count = 5;
  bool get running => _reference != null && _readings.length < _count;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_read);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_read);
    _field.dispose();
    super.dispose();
  }

  void _read() {
    if (!running) return;
    final c = widget.controller;
    final s = c.snapshot;
    final value = s?.number('weight_g');
    final stamp = c.lastStatusAt;
    if (s == null ||
        c.stale ||
        stamp == null ||
        value == null ||
        !value.isFinite ||
        s.text('scale_state') != 'ready' ||
        (_last != null && stamp.difference(_last!).inSeconds > 6)) {
      setState(() {
        _reference = null;
        _error = 'Readings interrupted. Wait for a live scale and retry.';
      });
      return;
    }
    if (identical(_seen, s)) return;
    _seen = s;
    final uptime = s.number('uptime_sec')?.toInt();
    if (uptime != null && uptime == _uptime) return;
    if ((uptime == null || _uptime == null) &&
        _last != null &&
        stamp.difference(_last!) < const Duration(seconds: 1)) {
      return;
    }
    _last = stamp;
    _uptime = uptime;
    setState(() => _readings.add(value.toDouble()));
  }

  void _start() {
    final n = double.tryParse(_field.text.trim().replaceAll(',', '.'));
    if (n == null || !n.isFinite || n <= 0) {
      setState(() => _error = 'Enter a positive reference weight.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _readings.clear();
      _reference = n;
      _seen = widget.controller.snapshot;
      _uptime = _seen?.number('uptime_sec')?.toInt();
      _last = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final live = c.snapshot?.number('weight_g');
    final complete = _reference != null && !running;
    final mean = complete ? _readings.reduce((a, b) => a + b) / _count : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text(
          c.stale || live == null
              ? 'Waiting for live weight'
              : '${live.toStringAsFixed(1)} g',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Place a known mass on the tray and let it settle. Compare five readings without changing calibration.',
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('check-mass'),
          controller: _field,
          enabled: !running,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Test mass',
            suffixText: 'g',
            errorText: _error,
            errorMaxLines: 3,
          ),
          onChanged: (_) => setState(() {
            _reference = null;
            _error = null;
          }),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: running
              ? () => setState(() => _reference = null)
              : c.busy || c.stale || live == null
              ? null
              : _start,
          child: Text(
            running
                ? 'Cancel check (${_readings.length}/$_count)'
                : complete
                ? 'Check again'
                : 'Check accuracy',
          ),
        ),
        if (running) LinearProgressIndicator(value: _readings.length / _count),
        if (complete)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Mean ${mean.toStringAsFixed(1)} g\nError ${(mean - _reference!).toStringAsFixed(1)} g  ·  Spread ${(_readings.reduce(max) - _readings.reduce(min)).toStringAsFixed(1)} g\nRepeat near the edge to check for flex or contact.',
              ),
            ),
          ),
        const Divider(height: 32),
        Text('Calibration', style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
