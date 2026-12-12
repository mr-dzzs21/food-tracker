import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/pill_choices.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/diary_repository.dart';
import '../diary/streak.dart';
import '../goals/goals_repository.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import '../weight/weight_repository.dart';
import '../weight/weight_sheet.dart';
import 'period_stats.dart';
import 'stats_period.dart';
import 'stats_providers.dart';
import 'week_title.dart';
import 'widgets/stats_bars.dart';
import 'widgets/stats_cards.dart';
import 'widgets/weight_card.dart';

/// Tab "Statistik": a week, a month or the last three months.
///
/// From top to bottom: "Bist du auf Kurs?" (average against the goal and
/// the period before, real or estimated weight change), the kcal bars (tap
/// a day for its nutrients, a week to open it), the weight with its line and
/// "+ Gewicht eintragen", "Wie gesund isst du?" (six topics
/// with a tip), the macros per day, when the calories are eaten, the top 5
/// foods, the logging streak and the days with entries. ‹ › switch periods;
/// there are no future periods.
class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final period = ref.watch(selectedPeriodProvider);
    final data = ref.watch(periodStatsProvider(period));
    final goal = ref.watch(goalProvider);
    final top = [
      _PeriodHeader(period: period),
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
        child: PillChoices<StatsRange>(
          segmented: true,
          choices: [
            for (final range in StatsRange.values)
              PillChoice(statsRangeName(range, l10n), range),
          ],
          selected: period.range,
          onSelected: ref.read(selectedPeriodProvider.notifier).setRange,
        ),
      ),
    ];

    // Header and message in a scroll view, so nothing overflows at large
    // text sizes.
    Widget withMessage(Widget message) => CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: Column(children: top)),
        SliverFillRemaining(hasScrollBody: false, child: message),
      ],
    );

    return Scaffold(
      body: switch ((data, goal)) {
        (AsyncData(value: final data), AsyncData(value: final goal)) =>
          data.current.isEmpty
              ? withMessage(
                  StatusView(
                    icon: Icons.bar_chart_rounded,
                    title: l10n.statsEmptyTitle,
                    message: l10n.statsEmptyText,
                  ),
                )
              : _StatsContent(top: top, data: data, goal: goal),
        (AsyncError(), _) || (_, AsyncError()) => withMessage(
          StatusView(
            icon: Icons.error_outline_rounded,
            title: l10n.errorGeneric,
            actionLabel: l10n.actionRetry,
            onAction: () => ref
              ..invalidate(periodStatsProvider(period))
              ..invalidate(goalProvider),
          ),
        ),
        _ => withMessage(const Center(child: CircularProgressIndicator())),
      },
    );
  }
}

/// The title of the period with ‹ ›, like the date switcher on "Heute".
class _PeriodHeader extends ConsumerWidget {
  const _PeriodHeader({required this.period});

  final StatsPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final notifier = ref.read(selectedPeriodProvider.notifier);
    final isCurrent = period.contains(today);
    return PageHeader(
      large: true,
      overline: periodOverline(period, today: today, l10n: l10n),
      title: periodTitle(period, today: today, l10n: l10n),
      actions: [
        RoundIconButton(
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.statsPreviousPeriod,
          onPressed: notifier.previous,
        ),
        RoundIconButton(
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.statsNextPeriod,
          // The current period is the last one: the future has no entries.
          onPressed: isCurrent ? null : notifier.next,
        ),
      ],
    );
  }
}

class _StatsContent extends ConsumerWidget {
  const _StatsContent({
    required this.top,
    required this.data,
    required this.goal,
  });

  final List<Widget> top;
  final PeriodComparison data;
  final UserGoalRow? goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final stats = data.current;
    final today = ref.watch(todayProvider);
    final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
    final streak = loggingStreak(
      ref.watch(loggedDaysProvider).value ?? const {},
      today,
    );
    final weights =
        ref
            .watch(
              weightsBetweenProvider((
                first: stats.period.first,
                last: stats.period.last,
              )),
            )
            .value ??
        const <WeightEntry>[];
    final latestWeight = ref.watch(latestWeightsProvider).value?.firstOrNull;
    const gap = SizedBox(height: Spacing.m);

    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.xl),
      children: [
        // The cards glide in one after the other the first time.
        for (final (index, child) in <Widget>[
          ...top,
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.m,
              Spacing.l,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OnTrackCard(
                  stats: stats,
                  previous: data.previous,
                  goal: goal,
                  weights: weights,
                  onSetGoal: () => unawaited(context.push(Routes.statsGoal)),
                ),
                gap,
                _BarsCard(stats: stats, goalKcal: goal?.kcal, today: today),
                gap,
                WeightCard(
                  period: stats.period,
                  weights: weights,
                  latest: latestWeight,
                  target: ref.watch(targetWeightProvider).value,
                  onAdd: () => unawaited(showWeightSheet(context)),
                ),
                gap,
                HealthCard(stats: stats, goal: goal),
                gap,
                StatsCard(
                  title: l10n.statsAverageMacrosTitle,
                  child: Column(
                    children: [
                      for (final (nutrient, color) in [
                        (Nutrient.protein, colors.protein),
                        (Nutrient.carbs, colors.carbs),
                        (Nutrient.fat, colors.fat),
                      ])
                        MacroAverageRow(
                          name: nutrientName(nutrient, l10n),
                          value: averageWithUnit(stats, nutrient, l10n),
                          color: color,
                        ),
                    ],
                  ),
                ),
                gap,
                MealsCard(stats: stats, slots: slots),
                gap,
                TopFoodsCard(stats: stats),
                gap,
                // Both tiles get the height of the taller one (large text).
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: StatTile(
                          icon: Icons.local_fire_department_rounded,
                          title: l10n.statsStreakTitle,
                          value: l10n.statsStreakValue(streak),
                        ),
                      ),
                      const SizedBox(width: Spacing.m),
                      Expanded(
                        child: StatTile(
                          icon: Icons.calendar_today_rounded,
                          title: l10n.statsDaysLoggedTitle,
                          value: l10n.statsDaysLoggedOf(
                            '${stats.daysLogged}',
                            '${stats.period.daysUntil(today)}',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                gap,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                  child: Text(
                    l10n.statsAverageNote,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ].indexed)
          Entrance(page: 'stats', index: index, child: child),
      ],
    );
  }
}

/// The kcal bars with their title, the goal line note and the tap hint.
class _BarsCard extends ConsumerWidget {
  const _BarsCard({
    required this.stats,
    required this.goalKcal,
    required this.today,
  });

  final PeriodStats stats;
  final int? goalKcal;
  final String today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    final range = stats.period.range;
    final bars = stats.bars;
    final goal = goalKcal;
    final weeks = range == StatsRange.quarter;
    final highlight = bars.indexWhere(
      (bar) => weeks ? bar.key == mondayOf(today) : bar.key == today,
    );

    String label(int index, String key) => switch (range) {
      StatsRange.week => DateFormat.E(locale).format(parseDayKey(key)),
      // Every week a date, so a month stays readable.
      StatsRange.month => index % 7 == 0 ? '${parseDayKey(key).day}' : '',
      // Every third week number, counted from this week back.
      StatsRange.quarter =>
        (bars.length - 1 - index) % 3 == 0 ? '${isoWeekNumber(key)}' : '',
    };

    String semantics(StatsBar bar) {
      final kcal = bar.kcal;
      if (weeks) {
        final week = '${isoWeekNumber(bar.key)}';
        return kcal == null
            ? l10n.statsWeekBarEmpty(week)
            : l10n.statsWeekBar(week, formatKcal(kcal, locale));
      }
      final day = DateFormat.MMMEd(locale).format(parseDayKey(bar.key));
      return kcal == null
          ? l10n.statsDayNoEntries(day)
          : l10n.statsDayKcal(day, formatKcal(kcal, locale));
    }

    void onTap(int index) {
      final bar = bars[index];
      if (weeks) {
        ref.read(selectedPeriodProvider.notifier).showWeek(bar.key);
      } else if (bar.kcal != null) {
        unawaited(context.push(Routes.statsDay(bar.key)));
      }
    }

    return StatsCard(
      title: weeks ? l10n.statsChartTitleWeeks : l10n.statsChartTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsBars(
            values: [for (final bar in bars) bar.kcal],
            labels: [
              for (final (index, bar) in bars.indexed) label(index, bar.key),
            ],
            valueLabels: range == StatsRange.week
                ? [
                    for (final bar in bars)
                      bar.kcal == null ? '' : formatKcal(bar.kcal!, locale),
                  ]
                : null,
            semantics: [for (final bar in bars) semantics(bar)],
            goal: goal?.toDouble(),
            highlightIndex: highlight < 0 ? null : highlight,
            onTap: onTap,
          ),
          const SizedBox(height: Spacing.m),
          if (goal != null)
            Text(
              l10n.statsGoalLine(formatKcal(goal.toDouble(), locale)),
              style: theme.textTheme.bodySmall,
            ),
          Text(
            weeks ? l10n.statsTapWeekHint : l10n.statsTapDayHint,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
