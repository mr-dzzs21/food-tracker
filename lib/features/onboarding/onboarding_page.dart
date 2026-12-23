import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPicker, FixedExtentScrollController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/dark_style.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/appear.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/food_label.dart';
import '../../core/widgets/icon_square.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart' show Routes;
import '../goals/calculator.dart';
import '../goals/goal_enums.dart';
import '../goals/goal_page.dart' show roughDate;
import '../photo/meal_recognizer.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import '../profile/appearance_sheet.dart' show DarkStylePreview, darkStyleName;
import '../reminders/enable_reminders.dart';
import 'onboarding_controller.dart';
import 'onboarding_gate.dart';

part 'onboarding_inputs.dart';
part 'onboarding_welcome.dart';
part 'onboarding_preferences.dart';
part 'onboarding_result.dart';

/// The onboarding: one question per screen with a progress bar, "Zurück",
/// "Weiter" and "Überspringen" (on to the next question without an answer).
/// The "×" on the first screen closes it, nothing saved. At the end "Los
/// geht's" saves the goal and shows "Heute". Opened by `OnboardingGate` (new users) or "Ziel
/// neu berechnen" in the profile.
class OnboardingPage extends ConsumerWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The first screen of a new user: the app may draw now.
    if (holdingFirstFrame) {
      WidgetsBinding.instance.addPostFrameCallback((_) => releaseFirstFrame());
    }
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);
    final step = state.step;
    final steps = state.steps;
    final first = steps.indexOf(step) == 0;
    final canSkip =
        !first &&
        step != OnboardingStep.building &&
        step != OnboardingStep.result;

    Future<void> close(Future<void> Function() save) async {
      await save();
      if (context.mounted) await Navigator.of(context).maybePop();
    }

    final Widget? bottom = switch (step) {
      OnboardingStep.reminders || OnboardingStep.building => null,
      OnboardingStep.welcome => CtaButton(
        label: l10n.onboardingStart,
        onPressed: controller.next,
      ),
      // Done: straight to "Heute" (also when opened from the profile).
      OnboardingStep.result => CtaButton(
        label: l10n.onboardingStart,
        onPressed: () => unawaited(() async {
          await controller.finish();
          if (context.mounted) GoRouter.of(context).go(Routes.todayNow);
        }()),
      ),
      _ => CtaButton(
        label: l10n.onboardingNext,
        onPressed: state.canGoNext ? controller.next : null,
      ),
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.s,
                Spacing.s,
                Spacing.s,
                0,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: switch (step) {
                      OnboardingStep.building => null,
                      _ when first => IconButton(
                        onPressed: () => unawaited(close(controller.dismiss)),
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip,
                        icon: const Icon(Icons.close_rounded),
                      ),
                      _ => IconButton(
                        onPressed: controller.back,
                        tooltip: l10n.onboardingBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    },
                  ),
                  Expanded(child: _Progress(value: state.progress)),
                  // Same width with and without it: the bar does not jump.
                  Visibility(
                    visible: canSkip,
                    maintainState: true,
                    maintainAnimation: true,
                    maintainSize: true,
                    child: TextButton(
                      onPressed: controller.skipStep,
                      child: Text(l10n.onboardingSkip),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                // Questions start at the top, not in the middle.
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                // On: the new screen comes from the right, the old one
                // leaves to the left; back the other way round.
                transitionBuilder: (child, animation) {
                  final incoming = child.key == ValueKey(step);
                  final side = state.forward == incoming ? 1.0 : -1.0;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position:
                          Tween(
                            begin: Offset(0.12 * side, 0),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey(step),
                  child: _StepView(step: step),
                ),
              ),
            ),
            if (first)
              TextButton(
                onPressed: () => unawaited(close(controller.dismiss)),
                child: Text(l10n.startWithoutGoal),
              ),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.l,
                  Spacing.l,
                ),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : shortAnimationDuration * 2,
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => ClipRRect(
        borderRadius: BorderRadius.circular(Radii.pill),
        child: LinearProgressIndicator(
          value: shown,
          minHeight: 6,
          color: colors.brand,
          backgroundColor: colors.track,
        ),
      ),
    );
  }
}

/// The content of one step.
class _StepView extends ConsumerWidget {
  const _StepView({required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final answers = ref.watch(onboardingControllerProvider).answers;
    final controller = ref.read(onboardingControllerProvider.notifier);
    final locale = l10n.localeName;
    String kg(double value) => l10n.weightKg(formatKg(value, locale));

    void set(OnboardingAnswers Function(OnboardingAnswers) change) {
      Haptics.tap();
      controller.update(change);
    }

    return switch (step) {
      OnboardingStep.welcome => _Welcome(l10n: l10n),
      OnboardingStep.direction => _Question(
        title: l10n.onboardingDirectionTitle,
        child: _Choices<WeightDirection>(
          selected: answers.direction,
          onSelected: (value) => set((a) => a.copyWith(direction: value)),
          options: [
            (
              WeightDirection.lose,
              l10n.onboardingLose,
              null,
              Icons.trending_down_rounded,
            ),
            (
              WeightDirection.maintain,
              l10n.onboardingMaintain,
              null,
              Icons.balance_rounded,
            ),
            (
              WeightDirection.gain,
              l10n.onboardingGain,
              null,
              Icons.trending_up_rounded,
            ),
          ],
        ),
      ),
      OnboardingStep.sex => _Question(
        title: l10n.onboardingSexTitle,
        text: l10n.onboardingSexText,
        child: _Choices<Sex>(
          selected: answers.sex,
          onSelected: (value) => set((a) => a.copyWith(sex: value)),
          options: [
            (Sex.female, l10n.goalSexFemale, null, Icons.female_rounded),
            (Sex.male, l10n.goalSexMale, null, Icons.male_rounded),
            (
              Sex.unspecified,
              l10n.goalSexUnspecified,
              null,
              Icons.remove_rounded,
            ),
          ],
        ),
      ),
      OnboardingStep.age => _Question(
        title: l10n.onboardingAgeTitle,
        child: _Wheel<int>(
          values: [for (var age = 10; age <= 100; age++) age],
          selected: answers.age,
          label: l10n.onboardingYears,
          onChanged: (value) => set((a) => a.copyWith(age: value)),
        ),
      ),
      OnboardingStep.height => _Question(
        title: l10n.onboardingHeightTitle,
        child: _Wheel<double>(
          values: [for (var cm = 120; cm <= 220; cm++) cm.toDouble()],
          selected: answers.heightCm,
          label: (cm) => '${formatKcal(cm, locale)} cm',
          onChanged: (value) => set((a) => a.copyWith(heightCm: value)),
        ),
      ),
      OnboardingStep.weight => _Question(
        title: l10n.onboardingWeightTitle,
        child: _Wheel<double>(
          values: _weights,
          selected: answers.weightKg,
          label: kg,
          onChanged: (value) => set((a) => a.copyWith(weightKg: value)),
        ),
      ),
      OnboardingStep.target => _TargetStep(answers: answers),
      OnboardingStep.pace => _Question(
        title: l10n.onboardingPaceTitle,
        footer: _eta(context, ref, answers, answers.pace),
        child: _Choices<GoalType>(
          selected: answers.pace,
          onSelected: (value) => set((a) => a.copyWith(pace: value)),
          options: [
            (
              GoalType.loseSlow,
              l10n.onboardingPaceSlow,
              l10n.onboardingPaceSlowText,
              Icons.directions_walk_rounded,
            ),
            (
              GoalType.lose,
              l10n.onboardingPaceFast,
              l10n.onboardingPaceFastText,
              Icons.directions_run_rounded,
            ),
          ],
        ),
      ),
      OnboardingStep.training => _Question(
        title: l10n.onboardingTrainingTitle,
        text: l10n.onboardingTrainingText,
        child: _Choices<Training>(
          selected: answers.training,
          onSelected: (value) => set((a) => a.copyWith(training: value)),
          options: [
            (
              Training.none,
              l10n.onboardingTrainingNone,
              null,
              Icons.self_improvement_rounded,
            ),
            (
              Training.sometimes,
              l10n.onboardingTrainingSometimes,
              l10n.onboardingTrainingSometimesText,
              Icons.fitness_center_rounded,
            ),
            (
              Training.regularly,
              l10n.onboardingTrainingRegularly,
              l10n.onboardingTrainingRegularlyText,
              Icons.sports_gymnastics_rounded,
            ),
          ],
        ),
      ),
      OnboardingStep.activity => _Question(
        title: l10n.onboardingActivityTitle,
        child: _Choices<ActivityLevel>(
          selected: answers.activity,
          onSelected: (value) => set((a) => a.copyWith(activity: value)),
          options: [
            (
              ActivityLevel.low,
              l10n.goalActivityLow,
              l10n.goalActivityLowText,
              Icons.weekend_rounded,
            ),
            (
              ActivityLevel.light,
              l10n.goalActivityLight,
              l10n.goalActivityLightText,
              Icons.directions_bike_rounded,
            ),
            (
              ActivityLevel.active,
              l10n.goalActivityActive,
              l10n.goalActivityActiveText,
              Icons.hiking_rounded,
            ),
            (
              ActivityLevel.veryActive,
              l10n.goalActivityVeryActive,
              l10n.goalActivityVeryActiveText,
              Icons.construction_rounded,
            ),
          ],
        ),
      ),
      OnboardingStep.design => _DesignStep(answers: answers),
      OnboardingStep.reminders => const _RemindersStep(),
      OnboardingStep.building => const _BuildingStep(),
      OnboardingStep.result => _ResultStep(answers: answers),
    };
  }
}

/// 30 to 250 kg in half kilos.
final _weights = [for (var i = 60; i <= 500; i++) i / 2];

/// "Dein Ziel erreichst du etwa Mitte Mai." – with a target weight that the
/// pace leads to; else nothing.
Widget? _eta(
  BuildContext context,
  WidgetRef ref,
  OnboardingAnswers answers,
  GoalType pace,
) {
  final target = answers.targetKg;
  if (target == null || !answers.canCalculate) return null;
  final preview = answers.copyWith(pace: pace).result;
  if (preview.wasClamped) {
    return Text(AppLocalizations.of(context).targetClamped);
  }
  final weeks = projectedWeeks(answers.copyWith(pace: pace).input, target);
  if (weeks == null || weeks <= 0) return null;
  final l10n = AppLocalizations.of(context);
  final today = ref.read(clockProvider).now();
  return Text(
    l10n.onboardingEta(
      roughDate(today.add(Duration(days: weeks * 7)), today, l10n),
    ),
    style: Theme.of(context).textTheme.bodyMedium,
  );
}
