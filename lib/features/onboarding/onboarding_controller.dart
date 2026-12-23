import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/clock.dart';
import '../../core/theme/dark_style.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../fasting/fasting_repository.dart';
import '../goals/calculator.dart';
import '../goals/goal_enums.dart';
import '../goals/goals_repository.dart';
import '../weight/weight_repository.dart';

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
    this.ageGiven = false,
    this.heightGiven = false,
    this.weightKnown = false,
    this.weightGiven = false,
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

  /// Whether the weight question was answered (not skipped): then the
  /// weight is also saved as today's weight.
  final bool weightGiven;
  final bool ageGiven;
  final bool heightGiven;
  final bool weightKnown;
  bool get complete => ageGiven && heightGiven && (weightKnown || weightGiven);
  bool get canCalculate => complete && supportsAutomaticGoal(input, targetKg);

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
    bool clearDirection = false,
    Sex? sex,
    bool clearSex = false,
    int? age,
    double? heightCm,
    double? weightKg,
    double? targetKg,
    bool clearTarget = false,
    GoalType? pace,
    Training? training,
    ActivityLevel? activity,
    AppLook? look,
    bool clearLook = false,
    bool? ageGiven,
    bool? heightGiven,
    bool? weightKnown,
    bool? weightGiven,
  }) => OnboardingAnswers(
    direction: clearDirection ? null : direction ?? this.direction,
    sex: clearSex ? null : sex ?? this.sex,
    age: age ?? this.age,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    targetKg: clearTarget ? null : targetKg ?? this.targetKg,
    pace: pace ?? this.pace,
    training: training ?? this.training,
    activity: activity ?? this.activity,
    look: clearLook ? null : look ?? this.look,
    ageGiven: ageGiven ?? this.ageGiven,
    heightGiven: heightGiven ?? this.heightGiven,
    weightKnown: weightKnown ?? this.weightKnown,
    weightGiven: weightGiven ?? this.weightGiven,
  );
}

/// The screens for [answers]: no target weight or pace when keeping the
/// weight (or the goal was skipped), no pace when gaining (there is only
/// one).
List<OnboardingStep> stepsFor(OnboardingAnswers answers) => [
  for (final step in OnboardingStep.values)
    if (!(step == OnboardingStep.target &&
            (answers.direction ?? WeightDirection.maintain) ==
                WeightDirection.maintain) &&
        !(step == OnboardingStep.pace &&
            answers.direction != WeightDirection.lose))
      step,
];

/// Where the onboarding stands.
@immutable
class OnboardingState {
  const OnboardingState({
    required this.answers,
    required this.step,
    this.forward = true,
  });

  final OnboardingAnswers answers;
  final OnboardingStep step;

  /// Whether the last move went on (else back): the screens slide that way.
  final bool forward;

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
  OnboardingState build() {
    // Closed without "Los geht's": the app looks as before again.
    final preview = ref.read(lookPreviewProvider.notifier);
    // Right after: Riverpod forbids changing a provider while disposing.
    ref.onDispose(() => scheduleMicrotask(() => preview.show(null)));
    unawaited(_prefill());
    return const OnboardingState(
      answers: OnboardingAnswers(),
      step: OnboardingStep.welcome,
    );
  }

  /// "Ziel neu berechnen": the questions start at what is saved (the goal,
  /// the latest weight, the target weight), not at typical values – also
  /// what a skipped question keeps. Only while still on the first screen.
  int? _savedAge;
  double? _savedHeight;
  double? _savedWeight;

  Future<void> _prefill() async {
    // Everything read at once: `ref` is gone if it closes meanwhile.
    final goalFuture = ref.read(goalsRepositoryProvider).getGoal();
    final weightsFuture = ref
        .read(weightRepositoryProvider)
        .watchLatest(limit: 1)
        .first;
    final targetFuture = ref.read(targetWeightProvider.future);
    final UserGoalRow? goal;
    final List<WeightEntry> weights;
    final double? target;
    try {
      (goal, weights, target) = await (
        goalFuture,
        weightsFuture,
        targetFuture,
      ).wait;
    } on Object {
      if (!ref.mounted) return; // closed (and the database maybe too)
      rethrow;
    }
    if (!ref.mounted || state.step != OnboardingStep.welcome) return;
    double half(double kg) => (kg.clamp(30.0, 250.0) * 2).round() / 2;
    final weight = weights.firstOrNull?.kg ?? goal?.weightKg;
    _savedAge = goal?.age;
    _savedHeight = goal?.heightCm;
    _savedWeight = weight;
    final goalType = goal?.goalType;
    state = OnboardingState(
      step: state.step,
      answers: state.answers.copyWith(
        direction: switch (goalType) {
          null => null,
          GoalType.maintain => WeightDirection.maintain,
          _ when goalType.kgPerWeek < 0 => WeightDirection.lose,
          _ => WeightDirection.gain,
        },
        pace: goalType == GoalType.lose || goalType == GoalType.loseSlow
            ? goalType
            : null,
        sex: goal?.sex,
        age: goal?.age?.clamp(10, 100),
        heightCm: goal?.heightCm?.clamp(120.0, 220.0).roundToDouble(),
        weightKg: weight == null ? null : half(weight),
        targetKg: target == null ? null : half(target),
        activity: goal?.activity,
        training: goal?.muscleGoal == MuscleGoal.train
            ? Training.regularly
            : null,
      ),
    );
  }

  void update(OnboardingAnswers Function(OnboardingAnswers) change) {
    final answers = change(state.answers);
    state = OnboardingState(
      answers: answers,
      step: state.step,
      forward: state.forward,
    );
    _showLook(answers.look);
  }

  /// The whole app shows the chosen look at once, so the user sees it
  /// before saying yes; it is saved only by [finish].
  void _showLook(AppLook? look) =>
      ref.read(lookPreviewProvider.notifier).show(look);

  void next() {
    if (!state.canGoNext) return;
    if (state.step == OnboardingStep.age) {
      update((a) => a.copyWith(ageGiven: true));
    }
    if (state.step == OnboardingStep.height) {
      update((a) => a.copyWith(heightGiven: true));
    }
    if (state.step == OnboardingStep.weight && !state.answers.weightGiven) {
      update((a) => a.copyWith(weightGiven: true));
    }
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    if (index < steps.length - 1) {
      state = OnboardingState(answers: state.answers, step: steps[index + 1]);
    }
  }

  /// "Überspringen": on to the next screen without an answer to this one
  /// Unconfirmed wheel values are never treated as profile data.
  void skipStep() {
    switch (state.step) {
      case OnboardingStep.building || OnboardingStep.result:
        return;
      case OnboardingStep.direction:
        update((a) => a.copyWith(clearDirection: true));
      case OnboardingStep.sex:
        update((a) => a.copyWith(clearSex: true));
      case OnboardingStep.age:
        update(
          (a) => a.copyWith(age: _savedAge ?? 30, ageGiven: _savedAge != null),
        );
      case OnboardingStep.height:
        update(
          (a) => a.copyWith(
            heightCm: _savedHeight ?? 170,
            heightGiven: _savedHeight != null,
          ),
        );
      case OnboardingStep.weight:
        update(
          (a) => a.copyWith(
            weightKg: _savedWeight ?? 70,
            weightKnown: _savedWeight != null,
            weightGiven: false,
          ),
        );
      case OnboardingStep.target:
        update((a) => a.copyWith(clearTarget: true));
      case OnboardingStep.design:
        update((a) => a.copyWith(clearLook: true));
      default:
        break;
    }
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    if (index < steps.length - 1) {
      state = OnboardingState(answers: state.answers, step: steps[index + 1]);
    }
  }

  void editBodyData() {
    state = OnboardingState(
      answers: state.answers,
      step: OnboardingStep.age,
      forward: false,
    );
  }

  void back() {
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    if (index > 0) {
      state = OnboardingState(
        answers: state.answers,
        step: steps[index - 1],
        forward: false,
      );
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
    if (answers.ageGiven) {
      await ref.read(minorSettingProvider.notifier).recordAge(input.age);
      if (isMinor(input.age)) {
        await ref.read(fastingRepositoryProvider).cancel();
        await ref
            .read(sharedPreferencesProvider)
            .remove(FastingHintSetting.key);
        ref.invalidate(fastingHintSeenProvider);
        await ref.read(goalsRepositoryProvider).clearGoal();
        await ref.read(targetWeightProvider.notifier).set(null);
      }
    }
    if (answers.canCalculate) {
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
            (answers.direction ?? WeightDirection.maintain) ==
                    WeightDirection.maintain
                ? null
                : answers.targetKg,
          );
    }
    if (answers.weightGiven) {
      await ref
          .read(weightRepositoryProvider)
          .save(todayKey(ref.read(clockProvider)), answers.weightKg);
    }
    if (answers.look case final look?) {
      if (darkStyleOf(look) case final style?) {
        await ref.read(darkStyleProvider.notifier).set(style);
      }
      await ref.read(themeModeProvider.notifier).set(themeModeOf(look));
    }
    await ref
        .read(onboardingStatusProvider.notifier)
        .set(OnboardingStatus.done);
  }

  /// The "×" on the first screen: nothing is saved; it will not come again
  /// by itself (someone who already finished it stays "done").
  Future<void> dismiss() async {
    final status = await ref.read(onboardingStatusProvider.future);
    if (status != null) return;
    await ref
        .read(onboardingStatusProvider.notifier)
        .set(OnboardingStatus.skipped);
  }
}

/// The look picked in the onboarding while it is open (null = the saved
/// one); `FoodTrackerApp` shows it instead of the saved look.
class LookPreview extends Notifier<AppLook?> {
  @override
  AppLook? build() => null;

  void show(AppLook? look) {
    if (ref.mounted && state != look) state = look;
  }
}

final lookPreviewProvider = NotifierProvider<LookPreview, AppLook?>(
  LookPreview.new,
);

/// The theme mode for [look]; the light look is always light.
ThemeMode themeModeOf(AppLook look) =>
    look == AppLook.light ? ThemeMode.light : ThemeMode.dark;

/// The dark design of [look]; null for the light look.
DarkStyle? darkStyleOf(AppLook look) =>
    look == AppLook.light ? null : DarkStyle.values.byName(look.name);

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
