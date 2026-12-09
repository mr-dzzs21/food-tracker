import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../l10n/app_localizations.dart';
import '../goals/goals_repository.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import 'day_label.dart';
import 'day_nutrients.dart';
import 'diary_repository.dart';
import 'widgets/macro_bars.dart';

/// Every nutrient of a [day]: energy, protein, carbohydrates (of which
/// sugars), fat (of which saturates), fibre and salt – each with its total,
/// a bar towards the goal or the reference value, and the foods that gave
/// the most of it.
///
/// Like everywhere in the app the bars stay calm: above the value they are
/// simply full, no red. Totals with entries that lack the value say
/// "mind." and how many entries had none.
class DayNutrientsPage extends ConsumerWidget {
  const DayNutrientsPage({super.key, required this.day});

  /// `yyyy-MM-dd`.
  final String day;

  /// The order on the page; sugars and saturates are shown as part of the
  /// nutrient above them.
  static const order = [
    Nutrient.kcal,
    Nutrient.protein,
    Nutrient.carbs,
    Nutrient.sugars,
    Nutrient.fat,
    Nutrient.saturatedFat,
    Nutrient.fibre,
    Nutrient.salt,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final header = PageHeader(title: l10n.nutrientsTitle);
    final entries = ref.watch(dayEntriesProvider(day));
    final goal = ref.watch(goalProvider);
    if (!entries.hasValue || !goal.hasValue) {
      return Scaffold(
        appBar: header,
        body: entries.hasError
            ? StatusView(
                icon: Icons.error_outline_rounded,
                title: l10n.errorGeneric,
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final list = entries.requireValue;
    if (list.isEmpty) {
      return Scaffold(
        appBar: header,
        body: StatusView(
          icon: Icons.restaurant_rounded,
          title: l10n.nutrientsEmpty,
        ),
      );
    }
    final totals = DayTotals.of(list).all;
    final theme = Theme.of(context);
    final colors = context.appColors;
    final dayText = dayLabel(day, today: today, l10n: l10n);
    return Scaffold(
      appBar: header,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xs,
              0,
              Spacing.xs,
              Spacing.m,
            ),
            child: Text(
              dayText,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, nutrient) in order.indexed) ...[
                  if (index > 0)
                    Divider(height: 1, thickness: 1, color: colors.border),
                  _NutrientRow(
                    nutrient: nutrient,
                    totals: totals,
                    target: nutrientTarget(nutrient, goal.value),
                    sources: topSources(
                      list.map((item) => item.entry),
                      nutrient,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xs,
              Spacing.m,
              Spacing.xs,
              0,
            ),
            child: Text(
              l10n.nutrientsNote,
              style: theme.textTheme.bodySmall!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Zucker 48 g" or "Zucker mind. 48 g" for the row on "Heute".
String nutrientTotalWithName(
  NutrientTotals totals,
  Nutrient nutrient,
  AppLocalizations l10n,
) =>
    '${nutrientName(nutrient, l10n)} ${nutrientTotalText(totals, nutrient, l10n)}';

/// A day's total with its unit: "48 g", "mind. 48 g", "–".
String nutrientTotalText(
  NutrientTotals totals,
  Nutrient nutrient,
  AppLocalizations l10n,
) {
  final value = formatNutrientValue(nutrient, totals[nutrient].value, l10n);
  return switch (totals.stateOf(nutrient)) {
    TotalState.complete => value,
    TotalState.partial => l10n.totalAtLeast(value),
    TotalState.unknown => '–',
  };
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow({
    required this.nutrient,
    required this.totals,
    required this.target,
    required this.sources,
  });

  final Nutrient nutrient;
  final NutrientTotals totals;
  final NutrientTarget target;
  final List<NutrientSource> sources;

  bool get _isPart =>
      nutrient == Nutrient.sugars || nutrient == Nutrient.saturatedFat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final name = switch (nutrient) {
      Nutrient.sugars => l10n.nutrientsSugarsPart,
      Nutrient.saturatedFat => l10n.nutrientsSaturatedFatPart,
      _ => nutrientName(nutrient, l10n),
    };
    final total = nutrientTotalText(totals, nutrient, l10n);
    final targetValue = formatNutrientValue(nutrient, target.value, l10n);
    final targetText = switch (target.kind) {
      TargetKind.goal => l10n.nutrientsTargetGoal(targetValue),
      TargetKind.reference => l10n.nutrientsTargetReference(targetValue),
      TargetKind.recommendation => l10n.nutrientsTargetRecommendation(
        targetValue,
      ),
    };
    final missing = totals[nutrient].missingCount;
    final known = totals.stateOf(nutrient) != TotalState.unknown;
    final color = switch (nutrient) {
      Nutrient.kcal => colors.brand,
      Nutrient.protein => colors.protein,
      Nutrient.carbs || Nutrient.sugars => colors.carbs,
      Nutrient.fat || Nutrient.saturatedFat => colors.fat,
      Nutrient.fibre => colors.ringEnd,
      Nutrient.salt => colors.inkMuted,
    };
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);
    final sourcesText = sources.isEmpty
        ? null
        : l10n.nutrientsTopSources(
            [
              for (final source in sources)
                // Number and unit stay on one line ("9,8 g", not "9,8" / "g").
                '${source.name} ${formatNutrientValue(nutrient, source.value, l10n).replaceAll(' ', '\u00A0')}',
            ].join(' · '),
          );

    return Semantics(
      container: true,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: _isPart ? Spacing.l : 0,
          top: Spacing.m,
          bottom: Spacing.m,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Side by side; with large text the value moves below the name.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: Spacing.s,
              children: [
                Text(
                  name,
                  style: _isPart
                      ? theme.textTheme.bodyMedium
                      : theme.textTheme.titleSmall,
                ),
                Text(
                  total,
                  style: theme.textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.s),
            TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: known ? totals[nutrient].value / target.value : 0,
              ),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : progressAnimationDuration,
              curve: Curves.easeOutCubic,
              builder: (context, fraction, _) => SizedBox(
                height: 6,
                child: CustomPaint(
                  painter: MacroBarPainter(
                    fraction: fraction,
                    color: color,
                    trackColor: colors.track,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Spacing.xs),
            Text(targetText, style: muted),
            if (sourcesText != null) Text(sourcesText, style: muted),
            if (missing > 0) Text(l10n.nutrientsMissing(missing), style: muted),
          ],
        ),
      ),
    );
  }
}
