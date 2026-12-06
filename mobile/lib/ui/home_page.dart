import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../logic/hydration.dart';
import '../theme/hydrate_theme.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.model,
    required this.now,
    required this.onFind,
    required this.onSetup,
  });

  final AppModel model;
  final DateTime now;
  final VoidCallback onFind;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final status = model.homeStatus(now);
    final progress = model.progress(now);
    final snapshot = model.bottle.snapshot;
    final last = _lastDrink(model, snapshot?.number('last_drink_ml'));
    final scale = snapshot?.text('scale_state');
    final needsSetup = scale == 'need_tare' || scale == 'need_cal' || scale == 'fault';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Smart Bottle',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const SizedBox(width: 8),
            _ConnectionPill(label: status.connection, connected: status.connected),
          ],
        ),
        const SizedBox(height: 18),
        SoftCard(
          child: Column(
            children: [
              IntakeRing(progress: progress),
              const SizedBox(height: 8),
              Text(
                status.headline,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: HydrateColors.secondary,
                ),
              ),
              if (status.detail != null) ...[
                const SizedBox(height: 6),
                Text(
                  status.detail!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: HydrateColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _WeightCard(
          reading: describeScale(
            connected: model.bottle.isConnected,
            stale: model.bottle.stale,
            status: snapshot,
          ),
        ),
        const SizedBox(height: 16),
        if (!status.connected)
          FilledButton.icon(
            onPressed: model.bottle.connecting || model.bottle.scanning ? null : onFind,
            icon: const Icon(Icons.bluetooth_searching),
            label: Text(model.bottle.scanning ? 'Looking…' : 'Find my bottle'),
          )
        else if (needsSetup)
          FilledButton.icon(
            onPressed: onSetup,
            icon: const Icon(Icons.straighten),
            label: const Text('Set up the bottle'),
          ),
        const SizedBox(height: 16),
        SoftCard(
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE0F2FE),
                child: Icon(Icons.water_drop, color: HydrateColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(last.title, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      last.subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: HydrateColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (last.when != null)
                Text(
                  last.when!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HydrateColors.textFaint,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Sips are counted automatically from the bottle. You do not need to log them.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: HydrateColors.textFaint,
          ),
        ),
      ],
    );
  }
}

class _LastDrink {
  const _LastDrink(this.title, this.subtitle, this.when);
  final String title;
  final String subtitle;
  final String? when;
}

_LastDrink _lastDrink(AppModel model, num? bottleMl) {
  final records = model.log.history.records;
  if (records.isNotEmpty) {
    final latest = records.first;
    return _LastDrink(
      'Last sip · ${latest.ml} ml',
      'Counted by the bottle',
      formatTimeOfDay(latest.at),
    );
  }
  if (bottleMl != null && bottleMl > 0) {
    return _LastDrink(
      'Last sip · ${bottleMl.round()} ml',
      'Counted by the bottle',
      null,
    );
  }
  return const _LastDrink(
    'No sips yet today',
    'They will show up here after you drink.',
    null,
  );
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.reading});
  final ScaleReading reading;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFFE0F2FE),
            child: Icon(Icons.scale_outlined, color: HydrateColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'On the scale',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: HydrateColors.textMuted,
                  ),
                ),
                Text(
                  reading.value,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  reading.caption,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HydrateColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({required this.label, required this.connected});
  final String label;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final color = connected ? HydrateColors.success : HydrateColors.textFaint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: HydrateColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: HydrateColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: connected ? HydrateColors.secondary : HydrateColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
