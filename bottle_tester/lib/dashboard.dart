import 'package:material_ui/material_ui.dart';

import 'action_confirmation.dart';
import 'bottle_ble_controller.dart';
import 'progress.dart';
import 'style.dart';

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
                            ? 'Choose your bottle from the list below.'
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

class TodayPanel extends StatelessWidget {
  const TodayPanel({
    super.key,
    required this.controller,
    required this.progress,
  });
  final BottleBleController controller;
  final LocalProgress progress;
  @override
  Widget build(BuildContext context) {
    final s = controller.snapshot!;
    final amount = dailyTotal(s);
    final goal = progress.goalMl;
    final dated = bottleDay(s) != null;
    final fraction = goal != null && amount != null && dated
        ? amount / goal
        : null;
    final live = !controller.stale;
    final remaining = (goal ?? 0) - (amount ?? 0);
    final last = s.number('last_drink_ml');
    final detail = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          !live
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
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount == null ? '—' : '$amount ml',
            style: const TextStyle(
              fontSize: 45,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          !live
              ? 'Updates delayed'
              : !dated
              ? 'Sync the clock to track today'
              : fraction == null
              ? 'Estimated from the scale'
              : remaining > 0
              ? '$remaining ml to go'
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
                    if (fraction == null)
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
                                  '${(fraction * 100).floor().clamp(0, 100)}%',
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
                last != null && last > 0
                    ? 'Last sip  ${last.round()} ml'
                    : 'No sip recorded',
                style: const TextStyle(color: Colors.white),
              ),
              if (progress.available)
                TextButton.icon(
                  key: const Key('edit-goal'),
                  onPressed: () => editGoal(context, progress),
                  style: TextButton.styleFrom(
                    foregroundColor: mint,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(goal == null ? 'Set a goal' : 'Goal  $goal ml'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> editGoal(BuildContext context, LocalProgress progress) async {
  final v = await showDialog<int>(
    context: context,
    builder: (_) => _GoalEditor(progress.goalMl),
  );
  if (v != null && context.mounted) progress.setGoal(v == 0 ? null : v);
}

class _GoalEditor extends StatefulWidget {
  const _GoalEditor(this.current);
  final int? current;
  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  final form = GlobalKey<FormState>();
  late final field = TextEditingController(text: widget.current?.toString());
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
                    int.parse(text!) == 0) {
                  return 'Enter a positive whole number up to 99,999 ml.';
                }
                return null;
              },
              onFieldSubmitted: (_) => save(),
            ),
            if (widget.current != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 0),
                child: const Text('Remove goal'),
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

class WeekPanel extends StatelessWidget {
  const WeekPanel({
    super.key,
    required this.progress,
    required this.controller,
  });
  final LocalProgress progress;
  final BottleBleController controller;
  Future<void> _change(BuildContext context, bool start) async {
    final id = controller.connected?.id;
    if (start && id == null) return;
    final approved = await confirmAction(
      context,
      title: start ? 'Keep a week of readings?' : 'Delete saved history?',
      message: start
          ? 'This app will store this bottle’s identifier and the last total seen on each of seven days. Days without a connection stay blank. You can stop and delete history here. This won’t turn on automatic reconnect.'
          : 'This removes all saved daily totals and stops recording. Your goal, connection and bottle settings stay the same.',
      confirmLabel: start ? 'Enable history' : 'Delete history',
    );
    if (!approved || !context.mounted) return;
    if (start && id != controller.connected?.id) return;
    progress.track(start ? id : null);
    if (start) progress.observe(controller);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = progress.deviceId != null;
    final other =
        enabled &&
        controller.isConnected &&
        progress.deviceId != controller.connected?.id;
    final end = progress.lastDay;
    final theme = Theme.of(context);
    final loc = MaterialLocalizations.of(context);
    final days = List.generate(
      end == null ? 0 : 7,
      (i) => end!.subtract(Duration(days: 6 - i)),
    );
    final highest = days.fold<int>(
      1,
      (max, d) => (progress.total(d) ?? 0) > max ? progress.total(d)! : max,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Weekly history',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (enabled)
                  IconButton(
                    tooltip: 'Stop and delete history',
                    onPressed: () => _change(context, false),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
              ],
            ),
            if (!progress.available)
              const Text(
                'Local storage is unavailable. Goals and history need access to app storage.',
              )
            else if (!enabled) ...[
              const SizedBox(height: 6),
              const Text(
                'Save the last total seen each day for one bottle on this device.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: controller.isConnected
                      ? () => _change(context, true)
                      : null,
                  icon: const Icon(Icons.bar_chart_rounded),
                  label: const Text('Enable history'),
                ),
              ),
            ] else if (other)
              const Text(
                'History belongs to a different bottle. Reconnect it to see readings or delete that history to switch bottles.',
              )
            else if (end == null)
              const Text(
                'Waiting for a fresh reading and a valid bottle clock.',
              )
            else ...[
              Text(
                '${loc.formatShortDate(days.first)} – ${loc.formatShortDate(end)}',
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final n = progress.total(day);
                          return Semantics(
                            label:
                                '${loc.formatShortDate(day)}, ${n == null ? 'no reading' : '$n ml'}',
                            excludeSemantics: true,
                            child: Column(
                              children: [
                                FittedBox(
                                  child: Text(
                                    n?.toString() ?? '–',
                                    style: theme.textTheme.labelMedium,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                SizedBox(
                                  height: 62,
                                  width: 18,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      height: n == null
                                          ? 2
                                          : 3 + n / highest * 59,
                                      decoration: BoxDecoration(
                                        color: n == null
                                            ? theme.colorScheme.outlineVariant
                                            : day == end
                                            ? theme.colorScheme.primary
                                            : theme.colorScheme.tertiary,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  loc.narrowWeekdays[day.weekday % 7],
                                  style: theme.textTheme.labelMedium,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Last observed totals in ml. A dash means no reading.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
