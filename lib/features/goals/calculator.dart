import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'goal_enums.dart';

// The calorie-needs calculator: pure maths, no Flutter widgets, no database.
//
// Sources (see .notes/research/health-nutrition.md, R9–R13):
// - Basal metabolic rate: Mifflin-St Jeor (1990).
// - Total need = basal rate × activity factor (PAL, EFSA 2013).
// - 1 kg body weight ≈ 7700 kcal (a rough rule; the body adapts over time).
// - Macros: protein from body weight (below), fat 30 % of the energy (DGE),
//   carbohydrates the rest, fibre at least 30 g (DGE).
// - Protein: 0.8 g per kg (1.0 g from 65 years) is the DGE reference value
//   for everyone. To keep muscle, more helps: about 1.6 g per kg with
//   strength training (Morton et al. 2018, Br J Sports Med 52:376), more in
//   an energy deficit (2.3–3.1 g per kg of fat-free mass, Helms et al. 2014,
//   Int J Sport Nutr Exerc Metab 24:127; ISSN position stand, Jäger et al.
//   2017: 1.4–2.0 g per kg body weight),
//   and above 1.3 g per kg also without training when losing weight
//   (meta-analysis 2024, PubMed 39002131). The app uses round values in
//   these ranges, see [proteinPerKg].
// - Weight goal: a BMI from 18.5 counts as healthy (WHO). Slower losing
//   keeps more muscle (Garthe et al. 2011: 0.7 % instead of 1.4 % of the
//   body weight per week).
//
// All results are estimates for healthy adults. The app shows them with
// "ca." and a disclaimer.

/// Accepted input ranges. Everything outside is most likely a typo.
const minAge = 1;
const maxAge = 120;
const minHeightCm = 100.0;
const maxHeightCm = 250.0;
const minWeightKg = 30.0;
const maxWeightKg = 300.0;

/// Only adults receive automatic targets. The diary remains available.
const adultAge = 18;

/// From this age on, the protein default rises to 1.0 g per kg (DGE).
const seniorAge = 65;

/// Lowest BMI that counts as a healthy weight (WHO).
const healthyBmiMin = 18.5;

/// Above this BMI, extra kilos are mostly fat, so protein is calculated from
/// the weight at this BMI (DGE reference values are for normal weight).
const proteinReferenceBmi = 25.0;

/// Energy in one kilogram of body weight (approximation of 3500 kcal/lb).
const kcalPerKg = 7700.0;

/// The calculator never suggests less than this (an app convention; there is
/// no single official "never below" value).
const minimumGoalKcal = 1200.0;

/// Fibre goal in grams per day (DGE guideline value: at least 30 g).
const fibreGoalGrams = 30.0;

bool isValidAge(int age) => age >= minAge && age <= maxAge;

bool isValidHeightCm(double cm) => cm >= minHeightCm && cm <= maxHeightCm;

bool isValidWeightKg(double kg) => kg >= minWeightKg && kg <= maxWeightKg;

/// Younger than 18: the formula was made for adults, the app shows a hint.
bool isMinor(int age) => age < adultAge;

/// Basal metabolic rate in kcal per day (energy used at complete rest).
///
/// Mifflin-St Jeor: 10 × kg + 6.25 × cm − 5 × age, plus +5 for men and
/// −161 for women. For "keine Angabe" the app uses −78, the exact average of
/// both (an app choice, not from the paper).
double basalMetabolicRate({
  required Sex sex,
  required double weightKg,
  required double heightCm,
  required int age,
}) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
  return base +
      switch (sex) {
        Sex.male => 5,
        Sex.female => -161,
        Sex.unspecified => -78,
      };
}

/// Total energy need per day: basal rate × activity factor.
double totalEnergyNeed(double bmr, ActivityLevel activity) =>
    bmr * activity.pal;

/// The lowest goal the app suggests: 1200 kcal, or the basal rate if that is
/// higher (eating less than the body needs at rest is not suggested).
double floorKcal(double bmr) => math.max(minimumGoalKcal, bmr);

/// Daily grams for the three macro nutrients (plus the fibre goal).
@immutable
class MacroGoals {
  const MacroGoals({
    required this.protein,
    required this.fat,
    required this.carbs,
    this.fibre = fibreGoalGrams,
  });

  final double protein;
  final double fat;
  final double carbs;
  final double fibre;

  /// Share of the energy that comes from protein, in percent.
  double proteinPercentOf(double kcal) => protein * 4 / kcal * 100;

  /// Share of the energy that comes from carbohydrates, in percent.
  double carbsPercentOf(double kcal) => carbs * 4 / kcal * 100;
}

/// Protein in grams per kg of body weight for [muscle] and [goalType].
///
/// | Muscle goal                | losing weight | otherwise |
/// |----------------------------|---------------|-----------|
/// | standard ("Nicht wichtig") | 0.8           | 0.8       |
/// | keep (no training)         | 1.4           | 1.2       |
/// | train (strength training)  | 2.0           | 1.6       |
///
/// From 65 years it is at least 1.0 g (DGE).
double proteinPerKg({
  required MuscleGoal muscle,
  required GoalType goalType,
  required int age,
}) {
  final losing = goalType.kgPerWeek < 0;
  final perKg = switch (muscle) {
    MuscleGoal.standard => 0.8,
    MuscleGoal.keep => losing ? 1.4 : 1.2,
    MuscleGoal.train => losing ? 2.0 : 1.6,
  };
  return age >= seniorAge ? math.max(perKg, 1.0) : perKg;
}

/// Body mass index: kg / m².
double bodyMassIndex(double weightKg, double heightCm) {
  final m = heightCm / 100;
  return weightKg / (m * m);
}

/// The weight that gives [bmi] at [heightCm].
double weightAtBmi(double bmi, double heightCm) {
  final m = heightCm / 100;
  return bmi * m * m;
}

/// The weight protein is calculated from: the body weight, but at most the
/// weight at BMI 25 (see [proteinReferenceBmi]). Without a height, the body
/// weight.
double proteinReferenceWeight(double weightKg, double? heightCm) {
  if (heightCm == null) return weightKg;
  return math.min(weightKg, weightAtBmi(proteinReferenceBmi, heightCm));
}

/// Macro goals for a calculated goal of [kcal]: protein from body weight
/// (see [proteinPerKg] and [proteinReferenceWeight]), fat 30 % of the energy
/// and the rest as carbohydrates.
MacroGoals defaultMacros({
  required double kcal,
  required double weightKg,
  required int age,
  double? heightCm,
  MuscleGoal muscle = MuscleGoal.standard,
  GoalType goalType = GoalType.maintain,
}) {
  final protein =
      proteinPerKg(muscle: muscle, goalType: goalType, age: age) *
      proteinReferenceWeight(weightKg, heightCm);
  final fat = kcal * 0.30 / 9;
  return MacroGoals(
    protein: protein,
    fat: fat,
    carbs: _restAsCarbs(kcal, protein: protein, fat: fat),
  );
}

/// How long reaching [targetKg] from [weightKg] takes at the pace of
/// [goalType], in whole weeks (rounded up, at least 1). `null` when the goal
/// does not move towards the target (keeping the weight, or the wrong
/// direction) or the target is already reached.
int? weeksToTarget({
  required double weightKg,
  required double targetKg,
  required GoalType goalType,
}) {
  final change = targetKg - weightKg;
  final pace = goalType.kgPerWeek;
  if (change.abs() < 0.05 || pace == 0 || change.sign != pace.sign) {
    return null;
  }
  return math.max(1, (change / pace - 1e-9).ceil());
}

/// Macro goals for a goal typed in by hand. Without a body weight the app
/// uses 15 % of the energy for protein, 30 % for fat and the rest for
/// carbohydrates. Values the user entered ([protein], [fat], [carbs]) are
/// kept; only the missing ones are filled in.
MacroGoals manualMacros(
  double kcal, {
  double? protein,
  double? fat,
  double? carbs,
}) {
  final p = protein ?? kcal * 0.15 / 4;
  final f = fat ?? kcal * 0.30 / 9;
  return MacroGoals(
    protein: p,
    fat: f,
    carbs: carbs ?? _restAsCarbs(kcal, protein: p, fat: f),
  );
}

/// Carbohydrates fill the energy that protein (4 kcal/g) and fat (9 kcal/g)
/// leave. Never negative, even if the user typed very high values.
double _restAsCarbs(
  double kcal, {
  required double protein,
  required double fat,
}) => math.max(0, (kcal - protein * 4 - fat * 9) / 4);

/// What the calculator needs to know.
@immutable
class CalculatorInput {
  const CalculatorInput({
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    required this.goalType,
    this.muscle = MuscleGoal.standard,
  });

  final Sex sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;
  final GoalType goalType;
  final MuscleGoal muscle;

  /// All numbers are inside the accepted ranges.
  bool get isValid =>
      isValidAge(age) && isValidHeightCm(heightCm) && isValidWeightKg(weightKg);
}

/// The result of [calculateGoal]. All values are exact; the UI rounds them.
@immutable
class GoalResult {
  const GoalResult({
    required this.bmr,
    required this.totalNeed,
    required this.rawKcal,
    required this.floor,
    required this.macros,
    required this.isMinor,
  });

  /// Basal metabolic rate ("Grundumsatz").
  final double bmr;

  /// Total need per day ("Gesamtbedarf").
  final double totalNeed;

  /// Total need plus/minus the planned weight change, before the floor.
  final double rawKcal;

  /// The lowest goal the app suggests (see [floorKcal]).
  final double floor;

  final MacroGoals macros;

  /// The person is younger than 18 (see [isMinor]).
  final bool isMinor;

  /// The suggested daily goal: never below [floor].
  double get kcal => math.max(rawKcal, floor);

  /// The goal would have been lower than [floor] and was raised to it.
  bool get wasClamped => rawKcal < floor;
}

/// Calculates the daily goal for [input].
///
/// goal = total need + kg per week × 7700 / 7, but at least [floorKcal].
/// Throws an [ArgumentError] when an input is outside the accepted ranges.
GoalResult calculateGoal(CalculatorInput input) {
  if (!input.isValid) {
    throw ArgumentError.value(input, 'input', 'outside the accepted ranges');
  }
  final bmr = basalMetabolicRate(
    sex: input.sex,
    weightKg: input.weightKg,
    heightCm: input.heightCm,
    age: input.age,
  );
  final totalNeed = totalEnergyNeed(bmr, input.activity);
  final rawKcal = totalNeed + input.goalType.kgPerWeek * kcalPerKg / 7;
  final floor = floorKcal(bmr);
  return GoalResult(
    bmr: bmr,
    totalNeed: totalNeed,
    rawKcal: rawKcal,
    floor: floor,
    macros: defaultMacros(
      kcal: math.max(rawKcal, floor),
      weightKg: input.weightKg,
      age: input.age,
      heightCm: input.heightCm,
      muscle: input.muscle,
      goalType: input.goalType,
    ),
    isMinor: isMinor(input.age),
  );
}

/// Rounds to the nearest 10 for "ca." values (1784 → 1780), so the UI does
/// not pretend more precision than the formula has.
double roundToTen(double kcal) => (kcal / 10).round() * 10.0;

/// Shared eligibility for both setup and editing. A target only affects
/// this check when it implies a loss. Never infer adulthood from a preset.
bool supportsAutomaticGoal(CalculatorInput input, double? targetKg) {
  if (!input.isValid || isMinor(input.age)) return false;
  final loss = input.goalType.kgPerWeek < 0;
  if (loss && bodyMassIndex(input.weightKg, input.heightCm) < healthyBmiMin) {
    return false;
  }
  return targetKg == null ||
      targetKg >= input.weightKg ||
      bodyMassIndex(targetKg, input.heightCm) >= healthyBmiMin;
}

/// Only project a date when the calculated energy target supports this pace.
int? projectedWeeks(CalculatorInput input, double? targetKg) {
  if (targetKg == null ||
      !supportsAutomaticGoal(input, targetKg) ||
      calculateGoal(input).wasClamped) {
    return null;
  }
  return weeksToTarget(
    weightKg: input.weightKg,
    targetKg: targetKg,
    goalType: input.goalType,
  );
}
