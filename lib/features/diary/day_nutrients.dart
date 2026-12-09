import '../../data/database.dart';
import '../goals/reference_intake.dart';
import '../products/nutrients.dart';
import 'diary_repository.dart';

/// One food's share of a nutrient on a day.
typedef NutrientSource = ({String name, double value});

/// The foods that gave the most of [nutrient] in [entries], largest first,
/// at most [limit]: "Woher kam der Zucker?". Entries with the same name are
/// added up (Müsli in the morning and in the evening is one food); entries
/// without the value or with none of it are left out.
List<NutrientSource> topSources(
  List<DayEntry> entries,
  Nutrient nutrient, {
  int limit = 2,
}) {
  final byName = <String, double>{};
  for (final item in entries) {
    final value = item.entry.nutrients[nutrient];
    if (value == null || value <= 0) continue;
    byName.update(item.entry.name, (sum) => sum + value, ifAbsent: () => value);
  }
  final sources = [
    for (final MapEntry(:key, :value) in byName.entries)
      (name: key, value: value),
  ]..sort((a, b) => b.value.compareTo(a.value));
  return sources.take(limit).toList();
}

/// What a day's total is compared with.
enum TargetKind {
  /// The user's own goal (kcal, protein, carbs or fat).
  goal,

  /// An EU reference intake for adults ([ReferenceIntake]).
  reference,

  /// A recommended minimum (fibre, DGE).
  recommendation,
}

typedef NutrientTarget = ({double value, TargetKind kind});

/// The value the bar of [nutrient] fills towards: the user's goal where one
/// is set (kcal and the three macros, as on "Heute"), otherwise the
/// reference intake; for fibre the recommended minimum.
NutrientTarget nutrientTarget(Nutrient nutrient, UserGoalRow? goal) {
  NutrientTarget fromGoal(double? own, double reference) =>
      own != null && own > 0
      ? (value: own, kind: TargetKind.goal)
      : (value: reference, kind: TargetKind.reference);
  return switch (nutrient) {
    Nutrient.kcal => fromGoal(
      goal?.kcal.toDouble(),
      ReferenceIntake.kcal.toDouble(),
    ),
    Nutrient.protein => fromGoal(goal?.protein, ReferenceIntake.protein),
    Nutrient.carbs => fromGoal(goal?.carbs, ReferenceIntake.carbs),
    Nutrient.fat => fromGoal(goal?.fat, ReferenceIntake.fat),
    Nutrient.sugars => (
      value: ReferenceIntake.sugars,
      kind: TargetKind.reference,
    ),
    Nutrient.saturatedFat => (
      value: ReferenceIntake.saturatedFat,
      kind: TargetKind.reference,
    ),
    Nutrient.salt => (value: ReferenceIntake.salt, kind: TargetKind.reference),
    Nutrient.fibre => (
      value: ReferenceIntake.fibreRecommendation,
      kind: TargetKind.recommendation,
    ),
  };
}
