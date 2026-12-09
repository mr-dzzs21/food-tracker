import 'package:flutter/foundation.dart';

import '../../data/database.dart';
import '../diary/diary_repository.dart';
import '../goals/goal_enums.dart';
import '../goals/reference_intake.dart';
import '../products/nutrients.dart';
import 'recipe.dart';

/// What is still open today, and what one recipe for one meal should have.
@immutable
class RecipeTargets {
  const RecipeTargets({
    required this.kcalLeft,
    required this.proteinLeft,
    required this.kcal,
    required this.protein,
    required this.usesReference,
  });

  /// Day goal minus what was eaten today; negative when over the goal.
  final int kcalLeft;

  /// Protein goal minus what was eaten today, in g; may be negative.
  final int proteinLeft;

  /// Target for the recipe (see [recipeTargetsFor]).
  final int kcal;

  /// Protein target for the recipe in g; 0 = none (the day's protein is
  /// already covered).
  final int protein;

  /// No own goal: the reference intakes (2,000 kcal, 50 g protein) are used,
  /// and the page says "Richtwert".
  final bool usesReference;

  @override
  bool operator ==(Object other) =>
      other is RecipeTargets &&
      other.kcalLeft == kcalLeft &&
      other.proteinLeft == proteinLeft &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.usesReference == usesReference;

  @override
  int get hashCode =>
      Object.hash(kcalLeft, proteinLeft, kcal, protein, usesReference);

  @override
  String toString() =>
      'RecipeTargets(left: $kcalLeft kcal / $proteinLeft g, '
      'recipe: $kcal kcal / $protein g, reference: $usesReference)';
}

/// Smallest target of a recipe for a snack and for a main meal: even when
/// the day's kcal are used up, a recipe stays a real meal (never a crash
/// diet).
const minSnackRecipeKcal = 150;
const minMealRecipeKcal = 300;

/// Largest target of one recipe (one portion).
const maxRecipeKcal = 1200;

/// Largest protein target of one recipe, in g.
const maxRecipeProtein = 80;

/// The targets of a recipe for [meal] on a day with [entries].
///
/// What is left of the day ([goal], or the reference intakes without a
/// goal) is shared among the meals still to come: [meal] itself and every
/// later visible meal (see [isLaterMeal]) that has no entry yet. A snack
/// counts half as much as a main meal. So at noon with lunch, snacks and
/// dinner open, a lunch recipe gets 40 % of what is left; a dinner recipe
/// in the evening gets all of it.
///
/// The kcal target is rounded to 10 and kept between [minMealRecipeKcal]
/// ([minSnackRecipeKcal] for a snack) and [maxRecipeKcal]; the protein
/// target between 0 and [maxRecipeProtein].
RecipeTargets recipeTargetsFor({
  required UserGoalRow? goal,
  required List<DayEntry> entries,
  required List<MealSlot> slots,
  required MealSlot meal,
}) {
  final goalKcal = goal?.kcal.toDouble() ?? ReferenceIntake.kcal.toDouble();
  final goalProtein = goal?.protein ?? ReferenceIntake.protein;
  final totals = DayTotals.of(entries).all;
  final kcalLeft = goalKcal - totals[Nutrient.kcal].value;
  final proteinLeft = goalProtein - totals[Nutrient.protein].value;

  final withEntries = {for (final item in entries) item.slot.id};
  final open = [
    for (final slot in slots)
      if (slot.id == meal.id ||
          (!slot.isHidden &&
              isLaterMeal(slot, meal) &&
              !withEntries.contains(slot.id)))
        slot,
  ];
  final share =
      _weight(meal) / open.fold<double>(0, (sum, s) => sum + _weight(s));

  final snack = isSnackSlot(meal);
  final minKcal = snack ? minSnackRecipeKcal : minMealRecipeKcal;
  final kcal = ((kcalLeft * share / 10).round() * 10).clamp(
    minKcal,
    maxRecipeKcal,
  );
  final protein = (proteinLeft * share).round().clamp(0, maxRecipeProtein);
  return RecipeTargets(
    kcalLeft: kcalLeft.round(),
    proteinLeft: proteinLeft.round(),
    kcal: kcal,
    protein: protein,
    usesReference: goal == null,
  );
}

double _weight(MealSlot slot) => isSnackSlot(slot) ? 0.5 : 1;

/// Whether [slot] comes after [meal] in the day: by start time when both
/// have one (the built-in snacks start at 15:00, between lunch and dinner,
/// although they are listed last), otherwise by position.
bool isLaterMeal(MealSlot slot, MealSlot meal) {
  final start = slot.startMinute;
  final mealStart = meal.startMinute;
  if (start != null && mealStart != null) {
    return start > mealStart ||
        (start == mealStart && slot.position > meal.position);
  }
  return slot.position > meal.position;
}

/// The built-in "Snacks" meal.
bool isSnackSlot(MealSlot slot) => slot.builtIn == 'snacks';

/// The kind of meal sent to the AI: the built-in meals by their kind, own
/// meals by their start time (before 10:30 breakfast, before 15:00 lunch,
/// before 17:30 a snack, later dinner; without a time lunch).
RecipeMeal recipeMealOf(MealSlot slot) {
  switch (slot.builtIn) {
    case 'breakfast':
      return RecipeMeal.breakfast;
    case 'lunch':
      return RecipeMeal.lunch;
    case 'dinner':
      return RecipeMeal.dinner;
    case 'snacks':
      return RecipeMeal.snack;
  }
  final start = slot.startMinute;
  if (start == null) return RecipeMeal.lunch;
  if (start < 10 * 60 + 30) return RecipeMeal.breakfast;
  if (start < 15 * 60) return RecipeMeal.lunch;
  if (start < 17 * 60 + 30) return RecipeMeal.snack;
  return RecipeMeal.dinner;
}

/// The goal sent to the AI: losing (also slowly), gaining or keeping the
/// weight (also without a goal).
RecipeGoal recipeGoalOf(UserGoalRow? goal) => switch (goal?.goalType) {
  GoalType.lose || GoalType.loseSlow => RecipeGoal.lose,
  GoalType.gainSlow => RecipeGoal.gain,
  GoalType.maintain || null => RecipeGoal.maintain,
};

/// The meal a recipe is for when the tab opens: the meal of the time of
/// day ([preselectMealSlot]); when it already has entries, the next visible
/// meal without entries ([isLaterMeal]), if there is one.
MealSlot? defaultRecipeMeal(
  List<MealSlot> slots,
  List<DayEntry> entries,
  int minuteOfDay,
) {
  final now = preselectMealSlot(slots, minuteOfDay);
  if (now == null) return null;
  final withEntries = {for (final item in entries) item.slot.id};
  if (!withEntries.contains(now.id)) return now;
  MealSlot? next;
  for (final slot in slots) {
    if (slot.isHidden ||
        withEntries.contains(slot.id) ||
        !isLaterMeal(slot, now)) {
      continue;
    }
    if (next == null || isLaterMeal(next, slot)) next = slot;
  }
  return next ?? now;
}
