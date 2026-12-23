import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../goals/reference_intake.dart';
import '../../products/nutrient_format.dart';
import '../../products/nutrients.dart';
import '../total_text.dart';

/// Protein, carbohydrates and fat of the day: three small cards side by side
/// (below each other when the space is narrow or the text very large), each
/// with the name, "45/120 g" and a rounded bar in the macro's colour.
///
/// The bars fill relative to the macro goal; without one (no goal, or a goal
/// without that macro) relative to the EU reference intake
/// ([ReferenceIntake]). Above the target the bar is simply full – same
/// colour, no warning. The bars grow to new values (no animation with
/// reduced motion).
class MacroBars extends StatelessWidget {
  const MacroBars({super.key, required this.totals, required this.goal});

  final NutrientTotals totals;
  final UserGoalRow? goal;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final goal = this.goal;
    final scaler = MediaQuery.textScalerOf(context);
    final l10n = AppLocalizations.of(context);
    final label = Theme.of(context).textTheme.labelMedium!;
    // Keep all three bars aligned when a translated title is too wide.
    var widest = 0.0;
    for (final nutrient in [Nutrient.protein, Nutrient.carbs, Nutrient.fat]) {
      final painter = TextPainter(
        text: TextSpan(text: nutrientName(nutrient, l10n), style: label),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 2 * Spacing.s) / 3;
        final padding = width - 2 * Spacing.m >= widest + 1
            ? Spacing.m
            : Spacing.xs;
        final stacked =
            width - 2 * padding < widest + 1 || scaler.scale(1) > 1.3;
        final cards = [
          for (final (nutrient, goalGrams, reference, color, tone) in [
            (
              Nutrient.protein,
              goal?.protein,
              ReferenceIntake.protein,
              colors.protein,
              CardTone.protein,
            ),
            (
              Nutrient.carbs,
              goal?.carbs,
              ReferenceIntake.carbs,
              colors.carbs,
              CardTone.carbs,
            ),
            (
              Nutrient.fat,
              goal?.fat,
              ReferenceIntake.fat,
              colors.fat,
              CardTone.fat,
            ),
          ])
            DecoratedBox(
              decoration: context.appSurfaces.cardDecoration(
                tone,
                radius: Radii.l + 4,
                shadow: colors.cardShadow,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: stacked ? Spacing.m : padding,
                  vertical: stacked ? Spacing.s : Spacing.m,
                ),
                child: _MacroBar(
                  compact: stacked,
                  nutrient: nutrient,
                  totals: totals,
                  goalGrams: (goalGrams != null && goalGrams > 0)
                      ? goalGrams
                      : null,
                  referenceGrams: reference,
                  color: color,
                ),
              ),
            ),
        ];
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, card) in cards.indexed) ...[
                if (index > 0) const SizedBox(height: Spacing.s),
                card,
              ],
            ],
          );
        }
        // Equal heights, also when a name wraps.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, card) in cards.indexed) ...[
                if (index > 0) const SizedBox(width: Spacing.s),
                Expanded(child: card),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.compact,
    required this.nutrient,
    required this.totals,
    required this.goalGrams,
    required this.referenceGrams,
    required this.color,
  });

  final bool compact;
  final Nutrient nutrient;
  final NutrientTotals totals;

  /// The user's goal for this macro, `null` when none is set.
  final double? goalGrams;

  /// Used when there is no goal.
  final double referenceGrams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final eatenText = totalText(totals, nutrient, l10n);
    final goal = goalGrams;
    final target = goal ?? referenceGrams;
    final targetText = formatGrams(target, l10n.localeName);
    final name = nutrientName(nutrient, l10n);
    final labelStyle = theme.textTheme.labelMedium!;

    final title = Text(
      name,
      style: labelStyle.copyWith(color: colors.inkMuted),
    );
    final value = Text(
      l10n.todayMacroCompact(eatenText, targetText),
      style: theme.textTheme.titleSmall!.copyWith(fontFeatures: tabularFigures),
    );
    return Semantics(
      label: l10n.nutrientWithValue(
        name,
        goal != null
            ? l10n.todayMacroOfGoal(eatenText, targetText)
            : l10n.todayMacroOfReference(eatenText, targetText),
      ),
      // Own node, so screen readers stop here separately.
      container: true,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Spacing.s,
              children: [title, value],
            )
          else ...[
            title,
            const SizedBox(height: 2),
            value,
          ],
          const SizedBox(height: Spacing.s),
          TweenAnimationBuilder<double>(
            // Grows from empty when it appears, later from the old value.
            tween: Tween(begin: 0, end: totals[nutrient].value / target),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : springAnimationDuration,
            curve: appSpringCurve,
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
        ],
      ),
    );
  }
}

/// A rounded horizontal bar, filled to [fraction] (capped at full).
class MacroBarPainter extends CustomPainter {
  const MacroBarPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
  });

  final double fraction;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = trackColor,
    );
    final width = size.width * fraction.clamp(0.0, 1.0);
    if (width <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, width, size.height), radius),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(MacroBarPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
