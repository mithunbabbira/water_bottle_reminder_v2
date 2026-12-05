import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_model.dart';
import '../logic/hydration.dart';
import '../theme/hydrate_theme.dart';
import 'widgets.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.model, required this.now});

  final AppModel model;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = model.log.history.lastDays(now, 7, model.prefs.goalMl);
    final groups = model.log.history.groupedByDay();
    final todayTotal = days.isEmpty ? 0 : days.last.ml;
    final shownToday = model.bottle.snapshot?.number('today_ml')?.round() ?? todayTotal;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hydration history',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Today · $shownToday ml',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: HydrateColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Drinks the bottle has counted on this phone.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: HydrateColors.textMuted,
          ),
        ),
        const SizedBox(height: 18),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Last 7 days',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final day in days)
                    _DayDot(day: day, today: now),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (groups.isEmpty)
          const SoftCard(
            child: Text(
              'No drinks saved yet. They appear here after the bottle notices a sip while this app is connected.',
            ),
          )
        else
          for (final entry in groups.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftCard(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatDayHeading(entry.key, now),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${entry.value.fold<int>(0, (sum, item) => sum + item.ml)} ml',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: HydrateColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final drink in entry.value) _DrinkRow(drink: drink),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: model.log.history.records.isEmpty
              ? null
              : () => SharePlus.instance.share(
                  ShareParams(
                    title: 'Hydration log',
                    subject: 'Hydration log',
                    text: model.log.history.toCsv(now),
                  ),
                ),
          icon: const Icon(Icons.ios_share),
          label: const Text('Export 30-day CSV'),
        ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.day, required this.today});
  final DayTotal day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final isToday =
        day.day.year == today.year &&
        day.day.month == today.month &&
        day.day.day == today.day;
    final color = day.goalMet
        ? HydrateColors.success
        : day.ml > 0
        ? HydrateColors.accent
        : HydrateColors.muted;
    return Column(
      children: [
        Container(
          width: 28,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            border: isToday ? Border.all(color: HydrateColors.primary, width: 2) : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          weekdayLetter(day.day),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: HydrateColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _DrinkRow extends StatelessWidget {
  const _DrinkRow({required this.drink});
  final DrinkRecord drink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.water_drop_outlined, color: HydrateColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatTimeOfDay(drink.at)),
                Text(
                  'From the bottle',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HydrateColors.textFaint,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '+${drink.ml} ml',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: HydrateColors.secondary,
            ),
          ),
        ],
      ),
    );
  }
}
