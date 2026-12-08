import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../goals/reference_intake.dart';
import '../../products/nutrients.dart';
import '../total_text.dart';

/// The kcal number in the middle of the day ring on "Heute".
///
/// - With a goal: how many kcal are left ("1.240 kcal übrig").
/// - Without a goal: how many kcal were eaten ("kcal gegessen"); the bar
///   below fills relative to the EU reference intake ([ReferenceIntake.kcal]).
/// - Above the goal: "320 kcal über deinem Ziel" – neutral, no red, no
///   "failed".
///
/// When some entries have no kcal value, the numbers are only a bound:
/// eaten "mind. …", left "höchstens …".
///
/// The number counts from the old to the new value (from 0 when it appears),
/// unless the system asks for reduced motion. Screen readers get one
/// sentence with the final numbers.
class KcalCenter extends StatelessWidget {
  const KcalCenter({super.key, required this.totals, required this.goalKcal});

  final NutrientTotals totals;

  /// Daily goal, `null` when none is set.
  final int? goalKcal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final eaten = totals[Nutrient.kcal].value;
    final eatenText = totalText(totals, Nutrient.kcal, l10n);
    final goal = goalKcal;
    final complete = totals.stateOf(Nutrient.kcal) == TotalState.complete;

    final String semantics;
    if (goal == null) {
      semantics = l10n.todayRingSemanticsEaten(
        eatenText,
        formatKcal(ReferenceIntake.kcal.toDouble(), locale),
      );
    } else if (eaten <= goal) {
      final left = formatKcal(goal - eaten, locale);
      semantics = l10n.todayRingSemanticsLeft(
        complete ? left : l10n.totalAtMost(left),
        formatKcal(goal.toDouble(), locale),
        eatenText,
      );
    } else {
      final over = formatKcal(eaten - goal, locale);
      semantics = l10n.todayRingSemanticsOver(
        complete ? over : l10n.totalAtLeast(over),
        formatKcal(goal.toDouble(), locale),
        eatenText,
      );
    }

    return Semantics(
      label: semantics,
      // Own node, so screen readers stop here separately.
      container: true,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: eaten),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : progressAnimationDuration,
        curve: Curves.easeOutCubic,
        builder: (context, shown, _) =>
            _CenterText(totals: totals, eaten: shown, goalKcal: goal),
      ),
    );
  }
}

class _CenterText extends StatelessWidget {
  const _CenterText({
    required this.totals,
    required this.eaten,
    required this.goalKcal,
  });

  final NutrientTotals totals;
  final double eaten;
  final int? goalKcal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final state = totals.stateOf(Nutrient.kcal);
    final complete = state == TotalState.complete;
    final goal = goalKcal;

    final String number;
    final String label;
    if (goal == null) {
      number = boundedNumberText(Nutrient.kcal, eaten, state, l10n);
      label = l10n.todayRingEaten;
    } else if (eaten <= goal) {
      final left = formatKcal(goal - eaten, locale);
      // Unknown values can only make the real "left" smaller.
      number = complete ? left : l10n.totalAtMost(left);
      label = l10n.todayRingLeft;
    } else {
      final over = formatKcal(eaten - goal, locale);
      number = complete ? over : l10n.totalAtLeast(over);
      label = l10n.todayRingOver;
    }
    // "mind. 500" is longer than a bare number: a bit smaller.
    final big = complete ? 42.0 : 32.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          number,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium!.copyWith(
            fontSize: big,
            letterSpacing: -big * 0.035,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted),
        ),
      ],
    );
  }
}

/// The kcal bar under the day ring: one piece per meal (in the order of the
/// day, in shades of green), filled relative to the goal – or to the EU
/// reference intake without one. Above the goal the bar is simply full.
///
/// Below it "1.165 gegessen" and "Ziel 2.000" (or "Richtwert 2.000").
/// Screen readers skip it: [KcalCenter] says the same.
class KcalBar extends StatelessWidget {
  const KcalBar({
    super.key,
    required this.totals,
    required this.mealKcal,
    required this.goalKcal,
  });

  final NutrientTotals totals;

  /// The kcal of each meal, in the order of the day.
  final List<double> mealKcal;

  /// Daily goal, `null` when none is set.
  final int? goalKcal;

  static const double height = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final goal = goalKcal;
    final target = (goal ?? ReferenceIntake.kcal).toDouble();
    final eaten = totals[Nutrient.kcal].value;
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);
    final strong = muted.copyWith(
      color: colors.ink,
      fontWeight: FontWeight.w800,
      fontFeatures: tabularFigures,
    );

    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            // Grows from empty when it appears, later from the old value.
            tween: Tween(begin: 0, end: target <= 0 ? 1 : eaten / target),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : progressAnimationDuration,
            curve: Curves.easeOutCubic,
            builder: (context, fraction, _) => SizedBox(
              height: height,
              child: CustomPaint(
                painter: KcalBarPainter(
                  fraction: fraction,
                  pieces: mealKcal,
                  startColor: colors.ringStart,
                  endColor: colors.ringEnd,
                  trackColor: colors.track,
                ),
              ),
            ),
          ),
          const SizedBox(height: Spacing.s),
          // Wrap: with large text the goal moves below the eaten kcal.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Spacing.s,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: totalText(totals, Nutrient.kcal, l10n),
                      style: strong,
                    ),
                    TextSpan(text: ' ${l10n.todayBarEaten}'),
                  ],
                ),
                style: muted,
              ),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: goal == null
                          ? '${l10n.todayBarReference} '
                          : '${l10n.todayBarGoal} ',
                    ),
                    TextSpan(text: formatKcal(target, locale), style: strong),
                  ],
                ),
                style: muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Draws [KcalBar]: the track, then the meals side by side with a small gap,
/// together [fraction] of the width (capped at full).
///
/// Public so tests can check how full it is (never red above the goal).
class KcalBarPainter extends CustomPainter {
  const KcalBarPainter({
    required this.fraction,
    required this.pieces,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
  });

  /// 0.0 = empty, 1.0 (or more) = full.
  final double fraction;

  /// The kcal of each meal; only their shares matter.
  final List<double> pieces;
  final Color startColor;
  final Color endColor;
  final Color trackColor;

  static const double gap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, radius))
      ..drawRect(Offset.zero & size, Paint()..color = trackColor);

    final filled = size.width * fraction.clamp(0.0, 1.0);
    final shares = [
      for (final kcal in pieces)
        if (kcal > 0) kcal,
    ];
    final sum = shares.fold<double>(0, (a, b) => a + b);
    if (filled > 0 && sum > 0) {
      var x = 0.0;
      for (final (index, kcal) in shares.indexed) {
        final t = shares.length == 1 ? 0.5 : index / (shares.length - 1);
        final width = filled * kcal / sum;
        final last = index == shares.length - 1;
        canvas.drawRect(
          Rect.fromLTWH(
            x,
            0,
            last ? width : math.max(0.0, width - gap),
            size.height,
          ),
          Paint()..color = Color.lerp(startColor, endColor, t)!,
        );
        x += width;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(KcalBarPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      !listEquals(oldDelegate.pieces, pieces) ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.trackColor != trackColor;
}
