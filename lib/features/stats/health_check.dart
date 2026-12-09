import 'package:flutter/foundation.dart';

import '../goals/reference_intake.dart';
import '../products/nutrients.dart';
import 'period_stats.dart';

/// What the "Wie gesund isst du?" card looks at.
enum HealthTopic { sugars, salt, saturatedFat, fibre, protein, meals }

/// How one topic looks in a period. No school grade, no single score: each
/// topic says plainly whether it is fine, a bit high/low or clearly so.
enum HealthLevel {
  good,
  aBitHigh,
  high,
  aBitLow,
  low,

  /// Not enough values to say (for example no entry knew its sugar).
  unknown;

  bool get isGood => this == good;

  /// "high"/"low" before "a bit": the tip goes to the clearest topic first.
  int get severity => switch (this) {
    high || low => 2,
    aBitHigh || aBitLow => 1,
    good || unknown => 0,
  };
}

/// One topic of the check with its average per day and the value it is
/// compared with.
@immutable
class HealthCheck {
  const HealthCheck({
    required this.topic,
    required this.level,
    required this.average,
    required this.target,
  });

  final HealthTopic topic;
  final HealthLevel level;

  /// Average per day with entries (meals: meals per day); `null` unknown.
  final double? average;

  /// The limit (sugars, salt, saturates) or the minimum (fibre, protein,
  /// meals).
  final double target;

  /// Whether more is better (fibre, protein, meals) or less.
  bool get isMinimum => switch (topic) {
    HealthTopic.fibre || HealthTopic.protein || HealthTopic.meals => true,
    _ => false,
  };

  @override
  bool operator ==(Object other) =>
      other is HealthCheck &&
      other.topic == topic &&
      other.level == level &&
      other.average == average &&
      other.target == target;

  @override
  int get hashCode => Object.hash(topic, level, average, target);

  @override
  String toString() => 'HealthCheck($topic, $level, $average / $target)';
}

/// Up to this share above a limit (or below a minimum) is "a bit".
const healthSlack = 0.25;

/// Three meals a day (breakfast, lunch, dinner) count as regular.
const regularMealsPerDay = 3.0;

/// The six topics of the check for [stats] – averages per day with entries,
/// compared with the EU reference intakes for adults (sugars 90 g,
/// saturates 20 g, salt 6 g), the DGE recommendation for fibre (30 g), the
/// protein goal (or the reference 50 g) and three meals a day.
///
/// A rough orientation for adults, no medical assessment.
List<HealthCheck> healthChecks(PeriodStats stats, {double? proteinGoal}) {
  HealthCheck limit(HealthTopic topic, Nutrient nutrient, double max) {
    final average = _known(stats, nutrient);
    return HealthCheck(
      topic: topic,
      level: average == null
          ? HealthLevel.unknown
          : average <= max
          ? HealthLevel.good
          : average <= max * (1 + healthSlack)
          ? HealthLevel.aBitHigh
          : HealthLevel.high,
      average: average,
      target: max,
    );
  }

  HealthCheck minimum(HealthTopic topic, double? average, double min) =>
      HealthCheck(
        topic: topic,
        level: average == null
            ? HealthLevel.unknown
            : average >= min
            ? HealthLevel.good
            : average >= min * (1 - healthSlack)
            ? HealthLevel.aBitLow
            : HealthLevel.low,
        average: average,
        target: min,
      );

  final protein = proteinGoal != null && proteinGoal > 0
      ? proteinGoal
      : ReferenceIntake.protein;
  return [
    limit(HealthTopic.sugars, Nutrient.sugars, ReferenceIntake.sugars),
    limit(HealthTopic.salt, Nutrient.salt, ReferenceIntake.salt),
    limit(
      HealthTopic.saturatedFat,
      Nutrient.saturatedFat,
      ReferenceIntake.saturatedFat,
    ),
    minimum(
      HealthTopic.fibre,
      _known(stats, Nutrient.fibre),
      ReferenceIntake.fibreRecommendation,
    ),
    minimum(HealthTopic.protein, _known(stats, Nutrient.protein), protein),
    minimum(
      HealthTopic.meals,
      stats.isEmpty ? null : stats.mealsPerDay,
      regularMealsPerDay,
    ),
  ];
}

/// The average, or `null` when no entry knew the value.
double? _known(PeriodStats stats, Nutrient nutrient) =>
    stats.averageState(nutrient) == TotalState.unknown
    ? null
    : stats.average(nutrient);

/// The topic the tip is about: the clearest one that is not fine, in the
/// order of the card; `null` when everything known is fine.
HealthCheck? healthTipFor(List<HealthCheck> checks) {
  HealthCheck? worst;
  for (final check in checks) {
    if (check.level.severity > (worst?.level.severity ?? 0)) worst = check;
  }
  return worst;
}
