import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/recipes/recipe.dart';
import 'package:food_tracker/features/recipes/recipe_targets.dart';

import '../../helpers/pump_app.dart';

/// The four meals of a new installation (snacks start at 15:00 but are
/// listed last).
const breakfast = MealSlot(
  id: 1,
  builtIn: 'breakfast',
  position: 0,
  isHidden: false,
  startMinute: 4 * 60,
);
const lunch = MealSlot(
  id: 2,
  builtIn: 'lunch',
  position: 1,
  isHidden: false,
  startMinute: 11 * 60,
);
const dinner = MealSlot(
  id: 3,
  builtIn: 'dinner',
  position: 2,
  isHidden: false,
  startMinute: 17 * 60 + 30,
);
const snacks = MealSlot(
  id: 4,
  builtIn: 'snacks',
  position: 3,
  isHidden: false,
  startMinute: 15 * 60,
);
const meals = [breakfast, lunch, dinner, snacks];

UserGoalRow goal({
  int kcal = 1800,
  double? protein = 120,
  GoalType? type = GoalType.lose,
}) => UserGoalRow(
  id: 1,
  kcal: kcal,
  protein: protein,
  goalType: type,
  updatedAt: testNow,
);

/// An entry of [kcal] and [protein] (100 g of a food with these values).
DayEntry entry(MealSlot slot, {double kcal = 0, double protein = 0}) => (
  entry: DiaryEntry(
    id: slot.id * 100,
    day: '2026-11-14',
    mealSlotId: slot.id,
    name: 'Essen',
    amount: 100,
    isLiquid: false,
    kcal: kcal,
    protein: protein,
    createdAt: testNow,
  ),
  slot: slot,
);

void main() {
  group('recipeTargetsFor', () {
    test('without a goal: the reference intakes, shared among the meals '
        'still to come (a snack counts half)', () {
      // Lunch, snacks and dinner are open: 1 / (1 + 0.5 + 1) = 40 %.
      expect(
        recipeTargetsFor(goal: null, entries: [], slots: meals, meal: lunch),
        const RecipeTargets(
          kcalLeft: 2000,
          proteinLeft: 50,
          kcal: 800,
          protein: 20,
          usesReference: true,
        ),
      );
      // Snacks come before dinner by time: dinner gets everything (at most
      // 1,200 kcal for one portion).
      expect(
        recipeTargetsFor(goal: null, entries: [], slots: meals, meal: dinner),
        const RecipeTargets(
          kcalLeft: 2000,
          proteinLeft: 50,
          kcal: 1200,
          protein: 50,
          usesReference: true,
        ),
      );
    });

    test('with a goal and entries: what is left; meals with entries no '
        'longer get a share', () {
      final targets = recipeTargetsFor(
        goal: goal(),
        entries: [
          entry(breakfast, kcal: 500, protein: 30),
          entry(snacks, kcal: 200, protein: 10),
        ],
        slots: meals,
        meal: lunch,
      );
      // 1,100 kcal and 80 g left; lunch and dinner open: half each.
      expect(
        targets,
        const RecipeTargets(
          kcalLeft: 1100,
          proteinLeft: 80,
          kcal: 550,
          protein: 40,
          usesReference: false,
        ),
      );
    });

    test('the chosen meal counts also when it already has entries', () {
      final targets = recipeTargetsFor(
        goal: goal(),
        entries: [entry(lunch, kcal: 300, protein: 20)],
        slots: meals,
        meal: lunch,
      );
      // 1,500 kcal left for lunch, snacks and dinner.
      expect(targets.kcal, 600);
      expect(targets.protein, 40);
    });

    test('a hidden meal gets no share', () {
      final targets = recipeTargetsFor(
        goal: goal(),
        entries: [],
        slots: [breakfast, lunch, dinner, snacks.copyWith(isHidden: true)],
        meal: lunch,
      );
      expect(targets.kcal, 900);
    });

    test('over the goal: still a proper meal, no protein target once it is '
        'covered', () {
      final targets = recipeTargetsFor(
        goal: goal(kcal: 1500, protein: 60),
        entries: [entry(breakfast, kcal: 1700, protein: 90)],
        slots: meals,
        meal: dinner,
      );
      expect(targets.kcalLeft, -200);
      expect(targets.proteinLeft, -30);
      expect(targets.kcal, minMealRecipeKcal);
      expect(targets.protein, 0);

      final snack = recipeTargetsFor(
        goal: goal(kcal: 1500),
        entries: [entry(breakfast, kcal: 1700)],
        slots: meals,
        meal: snacks,
      );
      expect(snack.kcal, minSnackRecipeKcal);
    });

    test('a goal without a protein goal uses the reference protein', () {
      final targets = recipeTargetsFor(
        goal: goal(protein: null),
        entries: [],
        slots: meals,
        meal: dinner,
      );
      expect(targets.proteinLeft, 50);
      expect(targets.usesReference, isFalse);
    });
  });

  test('recipeMealOf: built-in meals by kind, own meals by time', () {
    expect(recipeMealOf(breakfast), RecipeMeal.breakfast);
    expect(recipeMealOf(snacks), RecipeMeal.snack);
    MealSlot own(int? start) => MealSlot(
      id: 9,
      customName: 'Eigene',
      position: 4,
      isHidden: false,
      startMinute: start,
    );
    expect(recipeMealOf(own(7 * 60)), RecipeMeal.breakfast);
    expect(recipeMealOf(own(12 * 60)), RecipeMeal.lunch);
    expect(recipeMealOf(own(16 * 60)), RecipeMeal.snack);
    expect(recipeMealOf(own(20 * 60)), RecipeMeal.dinner);
    expect(recipeMealOf(own(null)), RecipeMeal.lunch);
  });

  test('recipeGoalOf: losing slowly is losing; no goal keeps the weight', () {
    expect(recipeGoalOf(goal(type: GoalType.loseSlow)), RecipeGoal.lose);
    expect(recipeGoalOf(goal(type: GoalType.gainSlow)), RecipeGoal.gain);
    expect(recipeGoalOf(goal(type: null)), RecipeGoal.maintain);
    expect(recipeGoalOf(null), RecipeGoal.maintain);
  });

  test('defaultRecipeMeal: the meal of the time, or the next open one', () {
    // 12:00 → lunch.
    expect(defaultRecipeMeal(meals, [], 12 * 60), lunch);
    // Lunch is logged → the next meal by time: snacks (15:00).
    expect(
      defaultRecipeMeal(meals, [entry(lunch, kcal: 600)], 12 * 60),
      snacks,
    );
    // Lunch and snacks logged → dinner.
    expect(
      defaultRecipeMeal(meals, [
        entry(lunch, kcal: 600),
        entry(snacks, kcal: 100),
      ], 12 * 60),
      dinner,
    );
    // In the evening with dinner logged nothing comes after it: dinner.
    expect(
      defaultRecipeMeal(meals, [entry(dinner, kcal: 600)], 19 * 60),
      dinner,
    );
  });
}
