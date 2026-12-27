import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../logic/hydration.dart';
import '../theme/hydrate_theme.dart';
import 'widgets.dart';
import '../ble/bottle_controller.dart';
import 'history_page.dart';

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

  Future<void> _mute(BuildContext context, bool muted) async {
    final bottle = model.bottle;
    final device = bottle.connected;
    final approved = await confirmAction(
      context,
      title: muted ? 'Resume bottle sound?' : 'Mute the bottle?',
      message: 'This changes only the buzzer. The light and your phone reminders keep their current settings.',
      confirmLabel: muted ? 'Resume' : 'Mute',
    );
    if (!approved ||
        !context.mounted ||
        device == null ||
        !identical(device, bottle.connected) ||
        bottle.busy ||
        bottle.stale ||
        bottle.snapshot?.settings['dnd'] != muted) {
      return;
    }
    try {
      await bottle.saveSettings({'dnd': !muted});
    } on BottleCommandException {
      // The controller reports a failed write or readback through the banner.
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottle = model.bottle;
    final status = model.homeStatus(now);
    final snapshot = bottle.snapshot;
    final muted = snapshot?.settings['dnd'];
    final scale = snapshot?.text('scale_state');
    final needsSetup = const {'need_tare', 'need_cal', 'fault'}.contains(scale);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final latest = model.log.history.records.firstOrNull;
    final last = latest?.ml ?? snapshot?.number('last_drink_ml')?.round();
    final live = status.connected && !bottle.stale;
    final reading = describeScale(
      connected: bottle.isConnected,
      stale: bottle.stale,
      status: snapshot,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CustomPaint(size: Size(25, 30), painter: DropMark()),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Smart Bottle',
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.7,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: live ? scheme.secondaryContainer : scheme.surface,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    live ? Icons.bluetooth_connected : Icons.bluetooth,
                    size: 16,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      bottle.stale ? 'Delayed' : status.connection,
                      style: text.labelLarge?.copyWith(color: scheme.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (!status.connected)
          WelcomePanel(
            connecting: bottle.connecting,
            scanning: bottle.scanning,
            action: bottle.connecting
                ? bottle.disconnect
                : bottle.scanning
                ? bottle.stopScan
                : onFind,
          ),
        if (status.connected || latest != null || bottle.remembered != null)
          _Today(model: model, now: now),
        if (status.connected) ...[
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.secondaryContainer,
                      child: Icon(
                        live
                            ? Icons.notifications_none_rounded
                            : Icons.sync_problem,
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            live ? status.headline : 'Updates delayed',
                            style: text.titleMedium,
                          ),
                          if (!live || status.detail != null)
                            Text(
                              live
                                  ? status.detail!
                                  : 'Waiting for a fresh reading.',
                            ),
                        ],
                      ),
                    ),
                    if (muted is bool)
                      IconButton(
                        tooltip: muted
                            ? 'Resume bottle sound'
                            : 'Mute bottle sound',
                        onPressed: live && !bottle.busy
                            ? () => _mute(context, muted)
                            : null,
                        icon: Icon(
                          muted
                              ? Icons.volume_off_outlined
                              : Icons.volume_up_outlined,
                        ),
                      ),
                  ],
                ),
                const Divider(height: 30),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Reading(
                        icon: Icons.scale_outlined,
                        title: 'On the scale',
                        value: reading.value,
                        caption: reading.caption,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _Reading(
                        icon: Icons.water_drop_outlined,
                        title: 'Last sip',
                        value: last == null || last <= 0 ? '—' : '$last ml',
                        caption: latest == null
                            ? 'From your bottle'
                            : '${formatDayHeading(latest.at, now)} · ${formatTimeOfDay(latest.at)}',
                      ),
                    ),
                  ],
                ),
                if (needsSetup || snapshot?.flag('clock_valid') == false) ...[
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: onSetup,
                    child: const Text('Set up the bottle'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (latest != null || status.connected)
          WeekChart(
            days: model.log.history.lastDays(now, 7, model.prefs.goalMl),
          ),
        const SizedBox(height: 14),
        Text(
          'Sips are logged automatically when your bottle syncs with this phone.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.icon,
    required this.title,
    required this.value,
    required this.caption,
  });
  final IconData icon;
  final String title, value, caption;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Flexible(child: Text(title, style: theme.textTheme.labelLarge)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          caption,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Today extends StatelessWidget {
  const _Today({required this.model, required this.now});
  final AppModel model;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final progress = model.progress(now);
    final goal = progress.goalMl;
    final fraction = progress.fraction;
    final live = model.bottle.isConnected;
    final delayed = model.bottle.stale;
    final dated = model.bottle.snapshot?.flag('clock_valid') ?? true;
    final remaining = progress.remainingMl;
    final detail = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          !live
              ? 'LOGGED TODAY'
              : delayed
              ? 'LAST READING'
              : dated
              ? 'WATER TODAY'
              : 'BOTTLE TOTAL',
          style: const TextStyle(
            color: mint,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatGrouped(progress.todayMl.round()),
                style: const TextStyle(
                  fontSize: 47,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.8,
                  height: 1.15,
                ),
              ),
              const Text(
                ' ml',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          !dated
              ? 'Set the bottle clock'
              : remaining > 0
              ? '${formatGrouped(remaining)} ml to go'
              : 'Daily goal reached',
          style: const TextStyle(fontSize: 15, color: Color(0xffd0efee)),
        ),
      ],
    );
    return DockPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final wide =
                  box.maxWidth >= 258 &&
                  MediaQuery.textScalerOf(context).scale(14) < 21;
              return Row(
                children: [
                  Expanded(child: detail),
                  if (wide) ...[
                    const SizedBox(width: 8),
                    if (!dated)
                      const CustomPaint(size: Size(93, 117), painter: DockArt())
                    else
                      SizedBox.square(
                        dimension: 98,
                        child: TweenAnimationBuilder<double>(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 550),
                          curve: Curves.easeOutCubic,
                          tween: Tween(
                            begin: 0,
                            end: fraction.clamp(0, 1).toDouble(),
                          ),
                          builder: (context, value, _) => Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: value,
                                strokeWidth: 9,
                                strokeCap: StrokeCap.round,
                                backgroundColor: const Color(0x403bddc3),
                                color: mint,
                                semanticsLabel: 'Daily goal',
                              ),
                              Center(
                                child: Text(
                                  '${progress.percent}%',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
          const Divider(color: Color(0x40ffffff), height: 27),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                'Goal  ${formatGrouped(goal)} ml',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                key: const Key('edit-goal'),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Edit goal'),
                style: TextButton.styleFrom(foregroundColor: mint),
                onPressed: () async {
                  final result = await showDialog<int>(
                    context: context,
                    builder: (_) => _GoalEditor(goal),
                  );
                  if (result != null && context.mounted) {
                    await model.prefs.setGoal(result);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalEditor extends StatefulWidget {
  const _GoalEditor(this.current);
  final int current;
  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  final form = GlobalKey<FormState>();
  late final field = TextEditingController(text: widget.current.toString());
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void save() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, int.parse(field.text));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Daily goal'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose your own target. It stays in this app and does not change bottle reminders.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('goal-ml'),
              controller: field,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Daily amount',
                suffixText: 'ml',
                errorMaxLines: 3,
              ),
              validator: (text) {
                if (!RegExp(r'^[0-9]{1,5}$').hasMatch(text ?? '') ||
                    clampGoal(int.parse(text!)) != int.parse(text)) {
                  return 'Enter a whole number from 500 to 5,000 ml.';
                }
                return null;
              },
              onFieldSubmitted: (_) => save(),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save goal')),
    ],
  );
}

class DockPanel extends StatelessWidget {
  const DockPanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [sea, Color(0xff07545a), Color(0xff006461)],
      ),
      borderRadius: BorderRadius.circular(26),
    ),
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(22),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white, height: 1.35),
      child: child,
    ),
  );
}

class WelcomePanel extends StatelessWidget {
  const WelcomePanel({
    super.key,
    required this.connecting,
    required this.scanning,
    required this.action,
  });
  final bool connecting, scanning;
  final VoidCallback action;
  @override
  Widget build(BuildContext context) => DockPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final withArt =
                box.maxWidth >= 275 &&
                MediaQuery.textScalerOf(context).scale(14) < 19;
            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        connecting
                            ? 'Connecting…'
                            : scanning
                            ? 'Looking nearby…'
                            : 'Meet your bottle',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 1.08,
                          letterSpacing: -.8,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        connecting
                            ? 'Keep the base powered and nearby.'
                            : scanning
                            ? 'Choose a nearby bottle to connect.'
                            : 'Power on the base and turn on Bluetooth. Keep your phone close.',
                        style: const TextStyle(
                          color: Color(0xffd0efee),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                if (withArt)
                  const CustomPaint(size: Size(114, 143), painter: DockArt()),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: mint,
            foregroundColor: sea,
          ),
          onPressed: action,
          icon: Icon(
            connecting || scanning
                ? Icons.close_rounded
                : Icons.bluetooth_searching_rounded,
          ),
          label: Text(
            connecting
                ? 'Cancel connection'
                : scanning
                ? 'Stop scanning'
                : 'Find my bottle',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
