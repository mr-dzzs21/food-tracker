import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/theme/dark_style.dart';
import '../../data/settings_repository.dart';
import '../goals/calculator.dart';
import '../goals/goal_enums.dart';
import '../goals/goals_repository.dart';

// The onboarding: one question per screen (see `OnboardingPage`). The
// answers become the same goal as on "Tagesziel"; nothing is saved before
// "Los geht's" at the end.

/// What the user wants with their weight (the first question).
enum WeightDirection { lose, maintain, gain }

/// Strength training per week: no, now and then (1×), regularly (2× or
/// more – what "Ja, mit Krafttraining" on "Tagesziel" means).
enum Training { none, sometimes, regularly }

/// The look picked in the onboarding: light, or one of the dark designs.
enum AppLook { light, glass, colorful, sky }

/// The screens, in order (see [stepsFor] for those left out).
enum OnboardingStep {
  welcome,
  direction,
  sex,
  age,
  height,
  weight,
  target,
  pace,
  training,
  activity,
  design,
  reminders,
  building,
  result,
}

/// The protein goal for [training], like the muscle question on
/// "Tagesziel": keeping muscle by default, more with regular training.
MuscleGoal muscleFor(Training training) => switch (training) {
  Training.none || Training.sometimes => MuscleGoal.keep,
  Training.regularly => MuscleGoal.train,
};

/// The answers so far. Numbers start at typical values, so the wheels
/// begin somewhere sensible.
@immutable
class OnboardingAnswers {
  const OnboardingAnswers({
    this.direction,
    this.sex,
    this.age = 30,
    this.heightCm = 170,
    this.weightKg = 70,
    this.targetKg,
    this.pace = GoalType.loseSlow,
    this.training = Training.none,
    this.activity = ActivityLevel.low,
    this.look,
  });

  /// Null until chosen.
  final WeightDirection? direction;

  /// Null until chosen; "keine Angabe" is [Sex.unspecified].
  final Sex? sex;
  final int age;
  final double heightCm;
  final double weightKg;

  /// The target weight; null = "Weiß ich noch nicht".
  final double? targetKg;

  /// The pace of losing (only asked then).
  final GoalType pace;
  final Training training;
  final ActivityLevel activity;

  /// Null = leave the look as it is.
  final AppLook? look;

  GoalType get goalType => switch (direction) {
    WeightDirection.lose => pace,
    WeightDirection.gain => GoalType.gainSlow,
    WeightDirection.maintain || null => GoalType.maintain,
  };

  CalculatorInput get input => CalculatorInput(
    sex: sex ?? Sex.unspecified,
    age: age,
    heightCm: heightCm,
    weightKg: weightKg,
    activity: activity,
    goalType: goalType,
    muscle: muscleFor(training),
  );

  GoalResult get result => calculateGoal(input);

  OnboardingAnswers copyWith({
    WeightDirection? direction,
    Sex? sex,
    int? age,
    double? heightCm,
    double? weightKg,
    double? targetKg,
    bool clearTarget = false,
    GoalType? pace,
    Training? training,
    ActivityLevel? activity,
    AppLook? look,
  }) => OnboardingAnswers(
    direction: direction ?? this.direction,
    sex: sex ?? this.sex,
    age: age ?? this.age,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    targetKg: clearTarget ? null : targetKg ?? this.targetKg,
    pace: pace ?? this.pace,
    training: training ?? this.training,
    activity: activity ?? this.activity,
    look: look ?? this.look,
  );
}

/// The screens for [answers]: no target weight or pace when keeping the
/// weight, no pace when gaining (there is only one).
List<OnboardingStep> stepsFor(OnboardingAnswers answers) => [
  for (final step in OnboardingStep.values)
    if (!(step == OnboardingStep.target &&
            answers.direction == WeightDirection.maintain) &&
        !(step == OnboardingStep.pace &&
            answers.direction != WeightDirection.lose))
      step,
];

/// Where the onboarding stands.
@immutable
class OnboardingState {
  const OnboardingState({required this.answers, required this.step});

  final OnboardingAnswers answers;
  final OnboardingStep step;

  List<OnboardingStep> get steps => stepsFor(answers);

  /// 0…1 along the steps.
  double get progress {
    final all = steps;
    return all.indexOf(step) / (all.length - 1);
  }

  /// Choice screens need an answer before "Weiter".
  bool get canGoNext => switch (step) {
    OnboardingStep.direction => answers.direction != null,
    OnboardingStep.sex => answers.sex != null,
    _ => true,
  };
}

/// The onboarding while it is open (a fresh one each time).
class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState(
    answers: OnboardingAnswers(),
    step: OnboardingStep.welcome,
  );

  void update(OnboardingAnswers Function(OnboardingAnswers) change) {
    final answers = change(state.answers);
    state = OnboardingState(answers: answers, step: state.step);
  }

  void next() {
    if (!state.canGoNext) return;
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    if (index < steps.length - 1) {
      state = OnboardingState(answers: state.answers, step: steps[index + 1]);
    }
  }

  void back() {
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    if (index > 0) {
      state = OnboardingState(answers: state.answers, step: steps[index - 1]);
    }
  }

  /// "Los geht's": saves the goal like "Tagesziel" does, the target weight
  /// and the look; the onboarding is done.
  Future<void> finish() async {
    // Settings that are still loading would overwrite what is set now.
    await (
      ref.read(targetWeightProvider.future),
      ref.read(themeModeProvider.future),
      ref.read(darkStyleProvider.future),
      ref.read(onboardingStatusProvider.future),
    ).wait;
    final answers = state.answers;
    final input = answers.input;
    final result = calculateGoal(input);
    await ref
        .read(goalsRepositoryProvider)
        .saveGoal(
          kcal: result.kcal.round(),
          protein: result.macros.protein,
          carbs: result.macros.carbs,
          fat: result.macros.fat,
          sex: input.sex,
          age: input.age,
          heightCm: input.heightCm,
          weightKg: input.weightKg,
          activity: input.activity,
          goalType: input.goalType,
          muscleGoal: input.muscle,
        );
    await ref
        .read(targetWeightProvider.notifier)
        .set(
          answers.direction == WeightDirection.maintain
              ? null
              : answers.targetKg,
        );
    switch (answers.look) {
      case null:
        break;
      case AppLook.light:
        await ref.read(themeModeProvider.notifier).set(ThemeMode.light);
      case final AppLook dark:
        await ref
            .read(darkStyleProvider.notifier)
            .set(DarkStyle.values.byName(dark.name));
        await ref.read(themeModeProvider.notifier).set(ThemeMode.dark);
    }
    await ref
        .read(onboardingStatusProvider.notifier)
        .set(OnboardingStatus.done);
  }

  /// "Überspringen": nothing is saved; it will not come again by itself.
  Future<void> skip() async {
    await ref.read(onboardingStatusProvider.future);
    await ref
        .read(onboardingStatusProvider.notifier)
        .set(OnboardingStatus.skipped);
  }
}

final onboardingControllerProvider =
    NotifierProvider.autoDispose<OnboardingController, OnboardingState>(
      OnboardingController.new,
    );

/// Whether the onboarding was done or skipped; null = not yet.
enum OnboardingStatus { done, skipped }

class OnboardingStatusSetting extends AsyncNotifier<OnboardingStatus?> {
  static const key = 'onboarding';

  @override
  Future<OnboardingStatus?> build() async => OnboardingStatus.values
      .asNameMap()[await ref.read(sharedPreferencesProvider).getString(key)];

  Future<void> set(OnboardingStatus status) async {
    state = AsyncData(status);
    await ref.read(sharedPreferencesProvider).setString(key, status.name);
  }
}

final onboardingStatusProvider =
    AsyncNotifierProvider<OnboardingStatusSetting, OnboardingStatus?>(
      OnboardingStatusSetting.new,
    );
