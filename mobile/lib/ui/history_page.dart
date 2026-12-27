import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_model.dart';
import '../logic/hydration.dart';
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
    final shownToday =
        model.bottle.snapshot?.number('today_ml')?.round() ?? todayTotal;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            Text('History', style: Theme.of(context).textTheme.headlineMedium),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Today · $shownToday ml',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Drinks the bottle has counted on this phone.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        WeekChart(days: days),
        const SizedBox(height: 16),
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
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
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
      ],
    );
  }
}

/// Use recorded sips only. A sync may report more water than this phone
/// witnessed and must never create synthetic records to fill the gap.
class WeekChart extends StatelessWidget {
  const WeekChart({super.key, required this.days});
  final List<DayTotal> days;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final goal = days.last.goalMl;
    final maxMl = days.fold<int>(goal, (m, d) => d.ml > m ? d.ml : m);
    final hits = days.where((day) => day.goalMet).length;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 4,
            spacing: 8,
            children: [
              Text('Last 7 days', style: theme.textTheme.titleMedium),
              Text(
                '$hits of 7 at goal',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in days)
                Expanded(
                  child: Semantics(
                    label:
                        '${formatDayHeading(day.day, days.last.day)}, ${day.ml} millilitres',
                    child: Tooltip(
                      message:
                          '${formatDayHeading(day.day, days.last.day)} · ${day.ml} ml',
                      child: ExcludeSemantics(
                        child: Column(
                          children: [
                            SizedBox(
                              height: 66,
                              child: Stack(
                                alignment: Alignment.bottomCenter,
                                children: [
                                  Container(
                                    width: 21,
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHighest
                                          .withValues(alpha: .6),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  if (day.ml > 0)
                                    Container(
                                      height: (66 * day.ml / maxMl)
                                          .clamp(4, 66)
                                          .toDouble(),
                                      width: 21,
                                      decoration: BoxDecoration(
                                        color: day.goalMet
                                            ? colors.primary
                                            : colors.primary.withValues(
                                                alpha: .48,
                                              ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              weekdayLetter(day.day),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: day == days.last
                                    ? FontWeight.w900
                                    : FontWeight.w500,
                                color: day == days.last
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Logged on this phone',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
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
          Icon(
            Icons.water_drop_outlined,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(formatTimeOfDay(drink.at)),
                Text(
                  'From the bottle',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '+${drink.ml} ml',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    );
  }
}
