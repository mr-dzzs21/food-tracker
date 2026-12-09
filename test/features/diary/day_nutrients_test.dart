import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/day_nutrients.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/products/nutrients.dart';

import '../../helpers/pump_app.dart';

const lunch = MealSlot(id: 2, builtIn: 'lunch', position: 1, isHidden: false);

/// An entry of [amount] g of a food with [sugars] g sugar per 100 g.
DayEntry entry(String name, {double amount = 100, double? sugars}) => (
  entry: DiaryEntry(
    id: name.hashCode,
    day: '2026-11-14',
    mealSlotId: lunch.id,
    name: name,
    amount: amount,
    isLiquid: false,
    kcal: 100,
    sugars: sugars,
    createdAt: testNow,
  ),
  slot: lunch,
);

UserGoalRow goal({double? protein, double? carbs, double? fat}) => UserGoalRow(
  id: 1,
  kcal: 1800,
  protein: protein,
  carbs: carbs,
  fat: fat,
  updatedAt: testNow,
);

void main() {
  group('topSources', () {
    test('the foods with the most, largest first; the same food twice is '
        'added up', () {
      final sources = topSources(
        [
          entry('Müsli', amount: 80, sugars: 10), // 8 g
          entry('Cola', amount: 330, sugars: 10.6), // 35 g
          entry('Apfel', amount: 150, sugars: 2), // 3 g
          entry('Müsli', amount: 40, sugars: 10), // + 4 g → 12 g
        ].map((item) => item.entry),
        Nutrient.sugars,
      );
      expect(sources.map((s) => s.name), ['Cola', 'Müsli']);
      expect(sources.first.value, closeTo(34.98, 0.001));
      expect(sources.last.value, closeTo(12, 0.001));
    });

    test('foods without the value or with none of it are left out', () {
      final sources = topSources(
        [
          entry('Wasser', amount: 500, sugars: 0),
          entry('Brötchen'),
          entry('Honig', amount: 20, sugars: 80),
        ].map((item) => item.entry),
        Nutrient.sugars,
        limit: 3,
      );
      expect(sources.map((s) => s.name), ['Honig']);
      expect(topSources(const [], Nutrient.sugars), isEmpty);
    });
  });

  group('nutrientTarget', () {
    test('without a goal: EU reference intakes, fibre as recommendation', () {
      NutrientTarget target(Nutrient nutrient) =>
          nutrientTarget(nutrient, null);
      expect(target(Nutrient.kcal), (
        value: 2000.0,
        kind: TargetKind.reference,
      ));
      expect(target(Nutrient.protein), (
        value: 50.0,
        kind: TargetKind.reference,
      ));
      expect(target(Nutrient.carbs), (
        value: 260.0,
        kind: TargetKind.reference,
      ));
      expect(target(Nutrient.sugars), (
        value: 90.0,
        kind: TargetKind.reference,
      ));
      expect(target(Nutrient.fat), (value: 70.0, kind: TargetKind.reference));
      expect(target(Nutrient.saturatedFat), (
        value: 20.0,
        kind: TargetKind.reference,
      ));
      expect(target(Nutrient.fibre), (
        value: 30.0,
        kind: TargetKind.recommendation,
      ));
      expect(target(Nutrient.salt), (value: 6.0, kind: TargetKind.reference));
    });

    test('with a goal: its kcal and macros; the rest stays a reference', () {
      final withGoal = goal(protein: 120, fat: 60);
      expect(nutrientTarget(Nutrient.kcal, withGoal), (
        value: 1800.0,
        kind: TargetKind.goal,
      ));
      expect(nutrientTarget(Nutrient.protein, withGoal), (
        value: 120.0,
        kind: TargetKind.goal,
      ));
      // No carb goal: the reference intake.
      expect(nutrientTarget(Nutrient.carbs, withGoal), (
        value: 260.0,
        kind: TargetKind.reference,
      ));
      expect(nutrientTarget(Nutrient.sugars, withGoal), (
        value: 90.0,
        kind: TargetKind.reference,
      ));
    });
  });
}
