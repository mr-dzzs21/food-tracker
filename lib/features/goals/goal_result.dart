part of 'goal_page.dart';

/// The live result of the calculator, or a hint while fields are missing.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.input});

  final GoalResult? result;
  final CalculatorInput? input;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final result = this.result;
    final input = this.input;

    String grams(double value) => l10n.unitGrams(formatGrams(value, locale));
    String approx(double kcal) =>
        l10n.goalApprox(formatKcal(roundToTen(kcal), locale));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.goalResultTitle,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: Spacing.m),
          if (result == null || input == null)
            Text(l10n.goalResultMissing, style: theme.textTheme.bodySmall)
          else ...[
            _ValueRow(l10n.goalResultBmr, approx(result.bmr)),
            _ValueRow(l10n.goalResultTotal, approx(result.totalNeed)),
            const SizedBox(height: Spacing.s),
            // The number that matters, in a soft green box.
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.tonal,
                borderRadius: BorderRadius.circular(Radii.input),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.l,
                  vertical: Spacing.m,
                ),
                child: _ValueRow(
                  l10n.goalResultGoal,
                  l10n.unitKcal(formatKcal(result.kcal, locale)),
                  emphasised: true,
                ),
              ),
            ),
            if (result.wasClamped) ...[
              const SizedBox(height: Spacing.s),
              Text(
                l10n.goalFloorNote(formatKcal(result.floor, locale)),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: Spacing.m),
            // Protein and fibre are minimums (DGE), shown as "mind.".
            _ValueRow(
              nutrientName(Nutrient.protein, l10n),
              l10n.totalAtLeast(grams(result.macros.protein)),
              dot: colors.protein,
              note: _proteinNote(input, l10n),
            ),
            _ValueRow(
              nutrientName(Nutrient.carbs, l10n),
              grams(result.macros.carbs),
              dot: colors.carbs,
              note: l10n.goalCarbsWhy,
            ),
            _ValueRow(
              nutrientName(Nutrient.fat, l10n),
              grams(result.macros.fat),
              dot: colors.fat,
              note: l10n.goalFatWhy,
            ),
            _ValueRow(
              nutrientName(Nutrient.fibre, l10n),
              l10n.totalAtLeast(grams(result.macros.fibre)),
            ),
            if (_muscleTip(input, l10n) case final tip?) ...[
              const SizedBox(height: Spacing.m),
              Text(tip, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: Spacing.m),
            Text(l10n.goalEstimateNote, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  /// "2 g pro kg Körpergewicht", or the normal weight it was calculated
  /// from (above BMI 25).
  static String _proteinNote(CalculatorInput input, AppLocalizations l10n) {
    final locale = l10n.localeName;
    final perKg = formatKg(
      proteinPerKg(
        muscle: input.muscle,
        goalType: input.goalType,
        age: input.age,
      ),
      locale,
    );
    final reference = proteinReferenceWeight(input.weightKg, input.heightCm);
    if (reference < input.weightKg) {
      return l10n.goalProteinWhyCapped(
        perKg,
        l10n.weightKg(formatKg(reference, locale)),
      );
    }
    return l10n.goalProteinWhy(perKg);
  }

  /// One tip that keeps even more muscle, or none.
  static String? _muscleTip(CalculatorInput input, AppLocalizations l10n) =>
      switch (input.muscle) {
        MuscleGoal.keep => l10n.goalMuscleTipKeep,
        MuscleGoal.train when input.goalType == GoalType.lose =>
          l10n.goalMuscleTipSlow,
        _ => null,
      };
}

/// "Grundumsatz ........ ca. 1.780 kcal". Both sides may wrap, so large
/// text does not overflow.
class _ValueRow extends StatelessWidget {
  const _ValueRow(
    this.label,
    this.value, {
    this.emphasised = false,
    this.dot,
    this.note,
  });

  final String label;
  final String value;
  final bool emphasised;

  /// A small line under the label: where the value comes from.
  final String? note;

  /// The macro colour (same as in the statistics), or none.
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.appColors;
    final style = emphasised
        ? textTheme.titleMedium!.copyWith(color: colors.onTonal)
        : textTheme.bodyMedium!;
    final valueStyle = emphasised
        ? textTheme.headlineSmall!.copyWith(
            color: colors.onTonal,
            fontFeatures: tabularFigures,
          )
        : style.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: tabularFigures,
          );
    final dot = this.dot;
    final note = this.note;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: Row(
        crossAxisAlignment: emphasised
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          if (dot != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _Dot(color: dot),
            ),
            const SizedBox(width: Spacing.s),
          ],
          Expanded(
            child: note == null
                ? Text(label, style: style)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: style),
                      Text(note, style: textTheme.bodySmall),
                    ],
                  ),
          ),
          const SizedBox(width: Spacing.m),
          Flexible(
            child: Text(value, style: valueStyle, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
