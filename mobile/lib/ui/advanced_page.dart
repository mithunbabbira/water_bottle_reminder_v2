import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../logic/hydration.dart';
import 'widgets.dart';

class AdvancedPage extends StatelessWidget {
  const AdvancedPage({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advanced')),
      body: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final bottle = model.bottle;
          final status = bottle.snapshot;
          final weight = status?.number('weight_g');
          final raw = status?.number('raw');
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Text(
                'Extra detail for setup and support. Everyday use stays on Home and Settings.',
              ),
              const SizedBox(height: 16),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row('Scale', status?.text('scale_state') ?? '—'),
                    _row(
                      'Weight',
                      weight == null ? '—' : '${weight.toStringAsFixed(1)} g',
                    ),
                    _row('Raw reading', raw?.toString() ?? '—'),
                    _row('Mode', status?.text('state') ?? '—'),
                    _row('Clock source', status?.text('time_source') ?? '—'),
                    _row('Wi-Fi', status?.text('wifi_state') ?? '—'),
                    _row(
                      'Signal',
                      bottle.connectedRssi == null
                          ? '—'
                          : '${signalWords(bottle.connectedRssi!)} (${bottle.connectedRssi} dBm)',
                    ),
                    _row('Presence', status?.text('presence_state') ?? '—'),
                    _row(
                      'Updates',
                      bottle.stale
                          ? 'Delayed'
                          : bottle.isConnected
                          ? 'Live'
                          : '—',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'The bottle checks for the selected phone over Bluetooth before a reminder. Phone notifications have a separate schedule and permission.',
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: bottle.isConnected && !bottle.busy
                    ? () => unawaited(bottle.refreshNvs())
                    : null,
                child: Text(
                  bottle.nvsLoading ? 'Reading…' : 'Read saved setup',
                ),
              ),
              const SizedBox(height: 12),
              if (bottle.nvsEntries.isNotEmpty)
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in bottle.nvsEntries.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            '${entry.key}: ${entry.displayValue} · ${entry.classification}',
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
