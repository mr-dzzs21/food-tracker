import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/clock.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/goals/calculator.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/onboarding/onboarding_controller.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

// The questions of the onboarding, which ones are asked, what they give
// and what is saved – only at the end.

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = newTestDatabase();
    container = ProviderContainer(overrides: testOverrides(db: db))
      // The onboarding lives only while someone listens (the page).
      ..listen(onboardingControllerProvider, (_, _) {});
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  OnboardingController controller() =>
      container.read(onboardingControllerProvider.notifier);
  OnboardingState state() => container.read(onboardingControllerProvider);

  group('steps', () {
    test('losing: every question, with target weight and pace', () {
      expect(
        stepsFor(const OnboardingAnswers(direction: WeightDirection.lose)),
        [
          OnboardingStep.welcome,
          OnboardingStep.direction,
          OnboardingStep.sex,
          OnboardingStep.age,
          OnboardingStep.height,
          OnboardingStep.weight,
          OnboardingStep.target,
          OnboardingStep.pace,
          OnboardingStep.training,
          OnboardingStep.activity,
          OnboardingStep.design,
          OnboardingStep.reminders,
          OnboardingStep.building,
          OnboardingStep.result,
        ],
      );
    });

    test('keeping the weight: no target weight, no pace', () {
      final steps = stepsFor(
        const OnboardingAnswers(direction: WeightDirection.maintain),
      );
      expect(steps, isNot(contains(OnboardingStep.target)));
      expect(steps, isNot(contains(OnboardingStep.pace)));
    });

    test('gaining: a target weight, but only one pace (no question)', () {
      final steps = stepsFor(
        const OnboardingAnswers(direction: WeightDirection.gain),
      );
      expect(steps, contains(OnboardingStep.target));
      expect(steps, isNot(contains(OnboardingStep.pace)));
    });
  });

  group('answers', () {
    test('strength training gives the muscle goal of "Tagesziel"', () {
      expect(muscleFor(Training.none), MuscleGoal.keep);
      expect(muscleFor(Training.sometimes), MuscleGoal.keep);
      expect(muscleFor(Training.regularly), MuscleGoal.train);
    });

    test('the goal type follows direction and pace', () {
      const lose = OnboardingAnswers(direction: WeightDirection.lose);
      expect(lose.goalType, GoalType.loseSlow);
      expect(lose.copyWith(pace: GoalType.lose).goalType, GoalType.lose);
      expect(
        lose.copyWith(direction: WeightDirection.maintain).goalType,
        GoalType.maintain,
      );
      expect(
        lose.copyWith(direction: WeightDirection.gain).goalType,
        GoalType.gainSlow,
      );
    });

    test('the input of the calculator; no answer on sex = average', () {
      const answers = OnboardingAnswers(
        direction: WeightDirection.lose,
        age: 25,
        heightCm: 175,
        weightKg: 60,
        training: Training.regularly,
        activity: ActivityLevel.light,
      );
      final input = answers.input;
      expect(input.sex, Sex.unspecified);
      expect(input.age, 25);
      expect(input.heightCm, 175);
      expect(input.weightKg, 60);
      expect(input.goalType, GoalType.loseSlow);
      expect(input.muscle, MuscleGoal.train);
      expect(input.activity, ActivityLevel.light);
      expect(answers.result.kcal, calculateGoal(input).kcal);
    });
  });

  group('controller', () {
    test('next and back walk the steps; answers stay', () {
      expect(state().step, OnboardingStep.welcome);
      controller().next();
      expect(state().step, OnboardingStep.direction);
      // A choice is needed first.
      expect(state().canGoNext, isFalse);
      controller().update(
        (a) => a.copyWith(direction: WeightDirection.maintain),
      );
      expect(state().canGoNext, isTrue);
      controller()
        ..next()
        // "Geschlecht" also needs a choice.
        ..next();
      expect(state().step, OnboardingStep.sex);
      controller()
        ..update((a) => a.copyWith(sex: Sex.female))
        ..next()
        ..next();
      expect(state().step, OnboardingStep.height);
      controller().update((a) => a.copyWith(heightCm: 181));
      controller()
        ..back()
        ..back();
      expect(state().step, OnboardingStep.sex);
      expect(state().answers.heightCm, 181);
      expect(state().answers.direction, WeightDirection.maintain);
      // The progress grows with the steps.
      expect(state().progress, greaterThan(0));
      expect(state().progress, lessThan(1));
    });

    test(
      'finish saves goal, target weight, design and that it is done',
      () async {
        controller().update(
          (a) => a.copyWith(
            direction: WeightDirection.lose,
            sex: Sex.male,
            age: 30,
            heightCm: 180,
            weightKg: 85,
            ageGiven: true,
            heightGiven: true,
            weightGiven: true,
            targetKg: 78,
            pace: GoalType.lose,
            training: Training.regularly,
            activity: ActivityLevel.active,
            look: AppLook.glass,
          ),
        );
        await controller().finish();
        final goal = (await db.select(db.userGoal).get()).single;
        final expected = state().answers.result;
        expect(goal.kcal, expected.kcal.round());
        expect(goal.protein, expected.macros.protein);
        expect(goal.goalType, GoalType.lose);
        expect(goal.muscleGoal, MuscleGoal.train);
        expect(goal.weightKg, 85);
        expect(await container.read(targetWeightProvider.future), 78);
        expect(await container.read(themeModeProvider.future), ThemeMode.dark);
        expect(await container.read(darkStyleProvider.future), DarkStyle.glass);
        expect(await SharedPreferencesAsync().getString('onboarding'), 'done');
      },
    );

    test('the weight becomes today\'s weight', () async {
      controller().update(
        (a) => a.copyWith(
          direction: WeightDirection.maintain,
          sex: Sex.male,
          weightKg: 59,
        ),
      );
      while (state().step != OnboardingStep.weight) {
        controller().next();
      }
      controller().next();
      await controller().finish();
      final weight = (await db.select(db.weightEntries).get()).single;
      expect(weight.kg, 59);
      expect(weight.day, todayKey(Clock.fixed(testNow)));
    });

    test('a skipped weight is not saved as a weight', () async {
      controller().update(
        (a) => a.copyWith(direction: WeightDirection.maintain, sex: Sex.male),
      );
      while (state().step != OnboardingStep.weight) {
        controller().next();
      }
      controller().skipStep();
      await controller().finish();
      expect(await db.select(db.weightEntries).get(), isEmpty);
    });

    test('the light look keeps the app light', () async {
      controller().update(
        (a) => a.copyWith(
          direction: WeightDirection.maintain,
          look: AppLook.light,
        ),
      );
      await controller().finish();
      expect(await container.read(themeModeProvider.future), ThemeMode.light);
      expect(await container.read(targetWeightProvider.future), isNull);
    });

    test('closing saves nothing but that it was skipped', () async {
      controller().update(
        (a) => a.copyWith(direction: WeightDirection.lose, look: AppLook.glass),
      );
      await controller().dismiss();
      expect(await db.select(db.userGoal).get(), isEmpty);
      expect(await container.read(themeModeProvider.future), ThemeMode.system);
      expect(await SharedPreferencesAsync().getString('onboarding'), 'skipped');
    });

    test('closing it again later keeps "done"', () async {
      await container.read(onboardingStatusProvider.future);
      await container
          .read(onboardingStatusProvider.notifier)
          .set(OnboardingStatus.done);
      await controller().dismiss();
      expect(await SharedPreferencesAsync().getString('onboarding'), 'done');
    });
  });

  group('"Ziel neu berechnen"', () {
    test('starts at the saved goal and the latest weight', () async {
      final other = ProviderContainer(overrides: testOverrides(db: db));
      addTearDown(other.dispose);
      await other
          .read(goalsRepositoryProvider)
          .saveGoal(
            kcal: 1800,
            protein: 100,
            carbs: 200,
            fat: 60,
            sex: Sex.male,
            age: 27,
            heightCm: 178,
            weightKg: 60,
            activity: ActivityLevel.active,
            goalType: GoalType.loseSlow,
            muscleGoal: MuscleGoal.train,
          );
      await other.read(weightRepositoryProvider).save('2026-12-10', 58.3);
      await other.read(targetWeightProvider.future);
      await other.read(targetWeightProvider.notifier).set(54.5);
      other.listen(onboardingControllerProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final answers = other.read(onboardingControllerProvider).answers;
      expect(answers.direction, WeightDirection.lose);
      expect(answers.pace, GoalType.loseSlow);
      expect(answers.sex, Sex.male);
      expect(answers.age, 27);
      expect(answers.heightCm, 178);
      expect(answers.weightKg, 58.5); // the wheel has half kilos
      expect(answers.targetKg, 54.5);
      expect(answers.activity, ActivityLevel.active);
      expect(answers.training, Training.regularly);
    });

    test('a new user starts at the typical values', () async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(state().answers.weightKg, 70);
      expect(state().answers.direction, isNull);
    });
  });

  group('"Überspringen"', () {
    void goTo(OnboardingStep step) {
      controller().update(
        (a) => a.copyWith(
          direction: a.direction ?? WeightDirection.lose,
          sex: Sex.female,
        ),
      );
      while (state().step != step) {
        controller().next();
      }
    }

    test('goes on by one question, even without an answer', () {
      controller().next();
      expect(state().step, OnboardingStep.direction);
      expect(state().canGoNext, isFalse);
      controller().skipStep();
      expect(state().step, OnboardingStep.sex);
      controller().skipStep();
      expect(state().step, OnboardingStep.age);
    });

    test('drops the answer of the skipped question', () {
      controller()
        ..next()
        ..update((a) => a.copyWith(direction: WeightDirection.lose))
        ..skipStep();
      expect(state().answers.direction, isNull);
      expect(state().answers.goalType, GoalType.maintain);
      expect(state().steps, isNot(contains(OnboardingStep.target)));
      expect(state().steps, isNot(contains(OnboardingStep.pace)));
    });

    test('no target weight is saved when the goal was skipped', () async {
      controller().update(
        (a) => a.copyWith(direction: WeightDirection.lose, targetKg: 60),
      );
      controller()
        ..next()
        ..skipStep();
      await controller().finish();
      expect(await container.read(targetWeightProvider.future), isNull);
      expect(await db.select(db.userGoal).get(), isEmpty);
    });

    test('a skipped target weight is "Weiß ich noch nicht"', () {
      controller().update(
        (a) => a.copyWith(direction: WeightDirection.lose, targetKg: 60),
      );
      goTo(OnboardingStep.target);
      controller().skipStep();
      expect(state().step, OnboardingStep.pace);
      expect(state().answers.targetKg, isNull);
    });

    test('a skipped design keeps the look of the app', () {
      controller().update((a) => a.copyWith(look: AppLook.glass));
      goTo(OnboardingStep.design);
      controller().skipStep();
      expect(state().answers.look, isNull);
      expect(container.read(lookPreviewProvider), isNull);
    });

    test('not on the plan and the result', () {
      goTo(OnboardingStep.building);
      controller().skipStep();
      expect(state().step, OnboardingStep.building);
    });
  });

  group('the look', () {
    test('shows at once and goes away when the onboarding closes', () async {
      controller().update((a) => a.copyWith(look: AppLook.colorful));
      expect(container.read(lookPreviewProvider), AppLook.colorful);
      expect(themeModeOf(AppLook.colorful), ThemeMode.dark);
      expect(darkStyleOf(AppLook.colorful), DarkStyle.colorful);
      expect(themeModeOf(AppLook.light), ThemeMode.light);
      expect(darkStyleOf(AppLook.light), isNull);
      // Nothing saved yet.
      expect(await container.read(themeModeProvider.future), ThemeMode.system);

      final other = ProviderContainer(overrides: testOverrides(db: db));
      addTearDown(other.dispose);
      final listener = other.listen(onboardingControllerProvider, (_, _) {});
      other
          .read(onboardingControllerProvider.notifier)
          .update((a) => a.copyWith(look: AppLook.light));
      expect(other.read(lookPreviewProvider), AppLook.light);
      listener.close();
      await Future<void>.delayed(Duration.zero);
      expect(other.read(lookPreviewProvider), isNull);
    });
  });
}
