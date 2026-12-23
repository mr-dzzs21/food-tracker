import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/pill_choices.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../diary/diary_repository.dart';
import '../../diary/meal_style.dart';
import '../../diary/total_text.dart';
import '../../diary/widgets/macro_bars.dart';
import '../../goals/reference_intake.dart';
import '../../products/nutrient_format.dart';
import '../../products/nutrients.dart';
import '../health_check.dart';
import '../period_stats.dart';
import '../stats_period.dart';
import 'weight_card.dart';

/// kcal per kg of body weight, for the rough weight estimate.
const kcalPerKg = 7700;

/// A card with a title in the style of the "Statistik" tab.
class StatsCard extends StatelessWidget {
  const StatsCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: Spacing.m),
          child,
        ],
      ),
    );
  }
}

/// "Ø 48 g", "Ø mind. 48 g" or "–": the average of [nutrient] with unit.
String averageWithUnit(
  PeriodStats stats,
  Nutrient nutrient,
  AppLocalizations l10n,
) {
  final average = stats.average(nutrient);
  final state = stats.averageState(nutrient);
  if (average == null || state == TotalState.unknown) return '–';
  final value = formatNutrientValue(nutrient, average, l10n);
  return l10n.statsAverageValue(
    state == TotalState.partial ? l10n.totalAtLeast(value) : value,
  );
}

/// "Bist du auf Kurs?": the average per day against the goal, the change
/// to the period before, the estimated weight change, the days near the
/// goal and the days with enough protein.
class OnTrackCard extends StatelessWidget {
  const OnTrackCard({
    super.key,
    required this.stats,
    required this.previous,
    required this.goal,
    required this.onSetGoal,
    this.weights = const [],
  });

  final PeriodStats stats;
  final PeriodStats previous;
  final UserGoalRow? goal;
  final VoidCallback onSetGoal;

  /// The weights entered in the period, oldest first. With two or more the
  /// card shows the real change instead of the estimate.
  final List<WeightEntry> weights;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final average = stats.average(Nutrient.kcal)!;
    final goalKcal = goal?.kcal;
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);

    final lines = <(IconData, String)>[];
    if (goalKcal != null) {
      final diff = average - goalKcal;
      lines.add((
        Icons.flag_rounded,
        diff.abs() <= goalKcal * 0.02
            ? l10n.statsAtGoal
            : diff < 0
            ? l10n.statsBelowGoal(formatKcal(-diff, locale))
            : l10n.statsAboveGoal(formatKcal(diff, locale)),
      ));
    }
    if (previous.average(Nutrient.kcal) case final before?) {
      final diff = average - before;
      lines.add((
        diff.abs() < 20
            ? Icons.trending_flat_rounded
            : diff < 0
            ? Icons.trending_down_rounded
            : Icons.trending_up_rounded,
        l10n.statsVsPrevious(
          diff.abs() < 20 ? 'same' : (diff < 0 ? 'less' : 'more'),
          formatKcal(diff.abs(), locale),
          stats.period.range.name,
        ),
      ));
    }
    final realWeight = weights.length >= 2;
    if (realWeight) {
      lines.add((
        Icons.monitor_weight_outlined,
        l10n.statsWeightReal(
          signedKg(weights.last.kg - weights.first.kg, locale),
          formatKg(weights.last.kg, locale),
        ),
      ));
    }
    if (goalKcal != null) {
      final kg = stats.kcalBalance(goalKcal) / kcalPerKg;
      if (!realWeight) {
        lines.add((
          Icons.monitor_weight_outlined,
          kg.abs() < 0.05
              ? l10n.statsWeightSame
              : kg < 0
              ? l10n.statsWeightLess(formatGrams(-kg, locale))
              : l10n.statsWeightMore(formatGrams(kg, locale)),
        ));
      }
      lines.add((
        Icons.track_changes_rounded,
        l10n.statsDaysNearGoal(
          '${stats.daysNearGoal(goalKcal)}',
          '${stats.daysLogged}',
        ),
      ));
    }
    final ownProtein = goal?.protein;
    final protein = ownProtein != null && ownProtein > 0
        ? ownProtein
        : ReferenceIntake.protein;
    lines.add((
      Icons.egg_alt_outlined,
      l10n.statsProteinDays(
        '${stats.daysWithProtein(protein)}',
        '${stats.daysLogged}',
        formatGrams(protein, locale),
      ),
    ));

    return StatsCard(
      title: l10n.statsOnTrackTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.statsAveragePerDay(
              boundedNumberText(
                Nutrient.kcal,
                average,
                stats.averageState(Nutrient.kcal),
                l10n,
              ),
            ),
            style: theme.textTheme.headlineSmall!.copyWith(
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: Spacing.s),
          for (final (icon, text) in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 20, color: colors.brand),
                  const SizedBox(width: Spacing.s),
                  Expanded(
                    child: Text(text, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          if (goalKcal == null) ...[
            const SizedBox(height: Spacing.s),
            Text(
              l10n.statsNoGoal(
                formatKcal(ReferenceIntake.kcal.toDouble(), locale),
              ),
              style: muted,
            ),
            const SizedBox(height: Spacing.m),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                label: l10n.statsSetGoal,
                icon: Icons.flag_rounded,
                onPressed: onSetGoal,
              ),
            ),
          ] else if (!realWeight) ...[
            const SizedBox(height: Spacing.s),
            Text(l10n.statsEstimateNote, style: muted),
          ],
        ],
      ),
    );
  }
}

/// "Wie gesund isst du?": how many topics are fine, one tip for the
/// clearest topic that is not, and each topic with its average, a bar and
/// an icon + word ("gut", "etwas viel", …) – never colour alone.
class HealthCard extends StatelessWidget {
  const HealthCard({super.key, required this.stats, required this.goal});

  final PeriodStats stats;
  final UserGoalRow? goal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final checks = healthChecks(stats, proteinGoal: goal?.protein);
    final known = checks.where((c) => c.level != HealthLevel.unknown).length;
    final good = checks.where((c) => c.level.isGood).length;
    final tip = healthTipFor(checks);
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);

    return StatsCard(
      title: l10n.statsHealthTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.statsHealthSummary('$good', '$known'),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: Spacing.s),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.tonal,
              borderRadius: BorderRadius.circular(Radii.m),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    tip == null
                        ? Icons.celebration_rounded
                        : Icons.lightbulb_outline_rounded,
                    size: 20,
                    color: colors.onTonal,
                  ),
                  const SizedBox(width: Spacing.s),
                  Expanded(
                    child: Text(
                      tip == null
                          ? l10n.statsHealthAllGood
                          : _tipText(tip, stats, l10n),
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: colors.onTonal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final check in checks) ...[
            const SizedBox(height: Spacing.m),
            _HealthRow(check: check, stats: stats, hasProteinGoal: _hasGoal),
          ],
          const SizedBox(height: Spacing.m),
          Text(l10n.statsHealthNote, style: muted),
        ],
      ),
    );
  }

  bool get _hasGoal => (goal?.protein ?? 0) > 0;
}

/// The tip for [check], with the food that gave the most where it helps.
String _tipText(HealthCheck check, PeriodStats stats, AppLocalizations l10n) {
  final advice = switch (check.topic) {
    HealthTopic.sugars => l10n.statsTipSugars,
    HealthTopic.salt => l10n.statsTipSalt,
    HealthTopic.saturatedFat => l10n.statsTipSaturatedFat,
    HealthTopic.fibre => l10n.statsTipFibre,
    HealthTopic.protein => l10n.statsTipProtein,
    HealthTopic.meals => l10n.statsTipMeals,
  };
  final nutrient = switch (check.topic) {
    HealthTopic.sugars => Nutrient.sugars,
    HealthTopic.salt => Nutrient.salt,
    HealthTopic.saturatedFat => Nutrient.saturatedFat,
    _ => null,
  };
  if (nutrient == null) return advice;
  final top = stats.mostOf(nutrient, limit: 1);
  if (top.isEmpty) return advice;
  return '$advice\n'
      '${l10n.statsTipTopSource(nutrientName(nutrient, l10n), top.single.name)}';
}

class _HealthRow extends StatelessWidget {
  const _HealthRow({
    required this.check,
    required this.stats,
    required this.hasProteinGoal,
  });

  final HealthCheck check;
  final PeriodStats stats;
  final bool hasProteinGoal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final (name, value, target) = switch (check.topic) {
      HealthTopic.meals => (
        l10n.statsHealthTopicMeals,
        check.average == null
            ? '–'
            : l10n.statsMealsPerDay(formatGrams(check.average!, locale)),
        l10n.statsMealsTarget(formatGrams(check.target, locale)),
      ),
      _ => _nutrientTexts(l10n),
    };
    final (levelText, levelIcon, levelColor) = switch (check.level) {
      HealthLevel.good => (
        l10n.statsHealthGood,
        Icons.check_circle_rounded,
        colors.ratingLow,
      ),
      HealthLevel.aBitHigh => (
        l10n.statsHealthABitHigh,
        Icons.arrow_upward_rounded,
        colors.ratingMedium,
      ),
      HealthLevel.high => (
        l10n.statsHealthHigh,
        Icons.keyboard_double_arrow_up_rounded,
        colors.ratingHigh,
      ),
      HealthLevel.aBitLow => (
        l10n.statsHealthABitLow,
        Icons.arrow_downward_rounded,
        colors.ratingMedium,
      ),
      HealthLevel.low => (
        l10n.statsHealthLow,
        Icons.keyboard_double_arrow_down_rounded,
        colors.ratingHigh,
      ),
      HealthLevel.unknown => (
        l10n.statsHealthUnknown,
        Icons.help_outline_rounded,
        colors.inkMuted,
      ),
    };
    final average = check.average;
    final fraction = average == null ? 0.0 : average / check.target;

    return Semantics(
      container: true,
      label: '$name: $value, $levelText. $target',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Spacing.s,
            children: [
              Text(name, style: theme.textTheme.titleSmall),
              Text(
                value,
                style: theme.textTheme.titleSmall!.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          SizedBox(
            height: 6,
            child: CustomPaint(
              painter: MacroBarPainter(
                fraction: fraction,
                color: levelColor,
                trackColor: colors.track,
              ),
            ),
          ),
          const SizedBox(height: Spacing.xs),
          Wrap(
            spacing: Spacing.m,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(levelIcon, size: 16, color: levelColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      levelText,
                      style: theme.textTheme.labelMedium!.copyWith(
                        color: levelColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                target,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  (String, String, String) _nutrientTexts(AppLocalizations l10n) {
    final (name, nutrient) = switch (check.topic) {
      HealthTopic.sugars => (l10n.statsHealthTopicSugars, Nutrient.sugars),
      HealthTopic.salt => (l10n.statsHealthTopicSalt, Nutrient.salt),
      HealthTopic.saturatedFat => (
        l10n.statsHealthTopicSaturatedFat,
        Nutrient.saturatedFat,
      ),
      HealthTopic.fibre => (l10n.statsHealthTopicFibre, Nutrient.fibre),
      HealthTopic.protein ||
      HealthTopic.meals => (l10n.statsHealthTopicProtein, Nutrient.protein),
    };
    final targetValue = formatNutrientValue(nutrient, check.target, l10n);
    final target = switch (check.topic) {
      HealthTopic.fibre => l10n.nutrientsTargetRecommendation(targetValue),
      HealthTopic.protein when hasProteinGoal => l10n.nutrientsTargetGoal(
        targetValue,
      ),
      _ => l10n.nutrientsTargetReference(targetValue),
    };
    return (name, averageWithUnit(stats, nutrient, l10n), target);
  }
}

/// "Wann du deine Kalorien isst": one bar split by meal, and each meal with
/// its share and its average per day.
class MealsCard extends StatelessWidget {
  const MealsCard({super.key, required this.stats, required this.slots});

  final PeriodStats stats;

  /// All meals (also hidden ones) in their order.
  final List<MealSlot> slots;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final byMeal = stats.kcalByMeal;
    final total = byMeal.values.fold<double>(0, (sum, kcal) => sum + kcal);
    if (total <= 0) return const SizedBox.shrink();
    final known = {for (final slot in slots) slot.id: slot};
    // In the order of the meals; meals that no longer exist at the end.
    final ids = [
      for (final slot in slots)
        if (byMeal.containsKey(slot.id)) slot.id,
      for (final id in byMeal.keys)
        if (!known.containsKey(id)) id,
    ];
    final parts = [
      for (final id in ids)
        (
          name: known[id] == null
              ? l10n.mealUnnamed
              : mealSlotName(known[id]!, l10n),
          color: known[id] == null
              ? colors.inkMuted
              : mealPaletteOf(known[id]!, colors).icon,
          kcal: byMeal[id]!,
        ),
    ];

    return StatsCard(
      title: l10n.statsMealsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox(
                height: 14,
                child: Row(
                  // Full height: a ColoredBox without a child is as small as
                  // it may be.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, part) in parts.indexed)
                      Expanded(
                        flex: (part.kcal / total * 1000).round().clamp(1, 1000),
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: index == parts.length - 1 ? 0 : 2,
                          ),
                          child: ColoredBox(color: part.color),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Spacing.m),
          for (final part in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: part.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Spacing.s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(part.name, style: theme.textTheme.bodyLarge),
                        Text(
                          l10n.statsAverageValue(
                            l10n.unitKcal(
                              formatKcal(part.kcal / stats.daysLogged, locale),
                            ),
                          ),
                          style: theme.textTheme.bodySmall!.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Spacing.s),
                  Text(
                    l10n.statsPercent('${(part.kcal / total * 100).round()}'),
                    style: theme.textTheme.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabularFigures,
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

/// "Deine Top 5": the foods logged most often, or the ones with the most
/// kcal.
class TopFoodsCard extends StatefulWidget {
  const TopFoodsCard({super.key, required this.stats});

  final PeriodStats stats;

  @override
  State<TopFoodsCard> createState() => _TopFoodsCardState();
}

class _TopFoodsCardState extends State<TopFoodsCard> {
  var _byKcal = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final rows = _byKcal
        ? [
            for (final food in widget.stats.mostOf(Nutrient.kcal))
              (food.name, l10n.unitKcal(formatKcal(food.value, locale))),
          ]
        : [
            for (final food in widget.stats.mostFrequent())
              (food.name, l10n.statsTimes('${food.count}')),
          ];

    return StatsCard(
      title: l10n.statsTopFoodsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PillChoices<bool>(
            segmented: true,
            choices: [
              PillChoice(l10n.statsTopFrequent, false),
              PillChoice(l10n.statsTopKcal, true),
            ],
            selected: _byKcal,
            onSelected: (value) => setState(() => _byKcal = value),
          ),
          const SizedBox(height: Spacing.s),
          for (final (index, (name, value)) in rows.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${index + 1}.',
                      style: theme.textTheme.bodyLarge!.copyWith(
                        color: colors.inkMuted,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const SizedBox(width: Spacing.s),
                  Text(
                    value,
                    style: theme.textTheme.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabularFigures,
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

/// A card with a small title and a big value ("Serie", "12 Tage").
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.title,
    required this.value,
    this.icon,
  });

  final String title;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return Semantics(
      label: AppLocalizations.of(context).nutrientWithValue(title, value),
      container: true,
      excludeSemantics: true,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon case final icon?) ...[
                  Icon(icon, size: 18, color: colors.brand),
                  const SizedBox(width: Spacing.xs),
                ],
                Flexible(child: Text(title, style: theme.textTheme.bodySmall)),
              ],
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              value,
              style: theme.textTheme.headlineSmall!.copyWith(
                fontFeatures: tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One macro with its colour dot: "● Eiweiß ........ Ø 85 g".
class MacroAverageRow extends StatelessWidget {
  const MacroAverageRow({
    super.key,
    required this.name,
    required this.value,
    required this.color,
  });

  final String name;
  final String value;
  final Color color;

  /// Same size as the text, so the dot never looks lost at large text.
  static const double _dotSize = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      label: l10n.statsAverageMacroSemantics(name, value),
      container: true,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
        child: Row(
          children: [
            Container(
              width: _dotSize,
              height: _dotSize,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: Spacing.s),
            Expanded(child: Text(name, style: theme.textTheme.bodyLarge)),
            const SizedBox(width: Spacing.s),
            Text(
              value,
              style: theme.textTheme.bodyLarge!.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The range names, for [StatsRange] choices.
String statsRangeName(StatsRange range, AppLocalizations l10n) =>
    switch (range) {
      StatsRange.week => l10n.statsRangeWeek,
      StatsRange.month => l10n.statsRangeMonth,
      StatsRange.quarter => l10n.statsRangeQuarter,
    };
