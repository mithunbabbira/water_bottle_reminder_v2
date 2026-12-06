import 'package:material_ui/material_ui.dart';

import '../logic/hydration.dart';
import '../theme/hydrate_theme.dart';

class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HydrateColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: HydrateColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.help});
  final String text;
  final String? help;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (help != null) InfoHint(title: text, message: help!),
        ],
      ),
    );
  }
}

/// Small (i) button. The explanation is one or two plain sentences.
class InfoHint extends StatelessWidget {
  const InfoHint({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'About $title',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: const Icon(Icons.info_outline, size: 20, color: HydrateColors.textFaint),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class IntakeRing extends StatelessWidget {
  const IntakeRing({super.key, required this.progress});

  final DayProgress progress;

  @override
  Widget build(BuildContext context) {
    final amount = progress.todayMl.isNaN ? '—' : _grouped(progress.todayMl.round());
    return Semantics(
      label:
          'Today ${progress.todayMl.round()} millilitres of ${progress.goalMl}. ${progress.percent} percent.',
      child: SizedBox(
        width: 230,
        height: 230,
        child: CustomPaint(
          painter: _RingPainter(progress.fraction),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "TODAY'S WATER",
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: HydrateColors.textFaint,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  amount,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontSize: 40),
                ),
                Text(
                  'ml',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: HydrateColors.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Goal ${_grouped(progress.goalMl)} ml · ${progress.percent}%',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HydrateColors.textMuted,
                  ),
                ),
                Text(
                  '${_grouped(progress.remainingMl)} ml to go',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HydrateColors.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 12;
    final track = Paint()
      ..color = HydrateColors.muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final value = Paint()
      ..color = HydrateColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);
    final sweep = 6.28318530718 * fraction.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.57079632679,
      sweep,
      false,
      value,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => oldDelegate.fraction != fraction;
}

String _grouped(int value) {
  final text = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
    buffer.write(text[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}
