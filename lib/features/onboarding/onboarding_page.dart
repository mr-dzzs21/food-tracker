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
import '../../core/widgets/icon_square.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart' show Routes;
import '../goals/calculator.dart';
import '../goals/goal_enums.dart';
import '../goals/goal_page.dart' show roughDate;
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import '../profile/appearance_sheet.dart' show DarkStylePreview, darkStyleName;
import '../reminders/enable_reminders.dart';
import 'onboarding_controller.dart';

/// The onboarding: one question per screen with a progress bar, "Zurück",
/// "Weiter" and "Überspringen" (on to the next question without an answer).
/// The "×" on the first screen closes it, nothing saved. At the end "Los
/// geht's" saves the goal and shows "Heute". Opened by `OnboardingGate` (new users) or "Ziel
/// neu berechnen" in the profile.
class OnboardingPage extends ConsumerWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
  if (target == null) return null;
  final weeks = weeksToTarget(
    weightKg: answers.weightKg,
    targetKg: target,
    goalType: pace,
  );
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

/// A question: big title, an optional hint, the answers, an optional line
/// below them.
class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.child,
    this.text,
    this.footer,
  });

  final String title;
  final String? text;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = this.text;
    final footer = this.footer;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        Spacing.l,
        Spacing.xl,
        Spacing.l,
        Spacing.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.headlineSmall),
          ),
          if (text != null) ...[
            const SizedBox(height: Spacing.s),
            Text(
              text,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: context.appColors.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: Spacing.xl),
          child,
          if (footer != null) ...[const SizedBox(height: Spacing.l), footer],
        ],
      ),
    );
  }
}

/// Big answer rows; the chosen one has a green edge and a check.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<(T, String, String?, IconData)> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (index, (value, label, subtitle, icon)) in options.indexed)
          Appear(
            index: index,
            delay: const Duration(milliseconds: 140),
            child: Padding(
              padding: const EdgeInsets.only(bottom: Spacing.s),
              child: Semantics(
                selected: value == selected,
                child: Pop(
                  trigger: value == selected,
                  child: AnimatedContainer(
                    duration: shortAnimationDuration,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.card + 2),
                      border: Border.all(
                        color: value == selected
                            ? colors.brand
                            : const Color(0x00000000),
                        width: 2,
                      ),
                    ),
                    child: AppCard(
                      onTap: () => onSelected(value),
                      child: Row(
                        children: [
                          IconSquare(
                            icon: icon,
                            background: value == selected
                                ? colors.brand
                                : colors.surfaceAlt,
                            foreground: value == selected
                                ? colors.onCta
                                : colors.ink,
                            size: 40,
                            iconSize: 22,
                          ),
                          const SizedBox(width: Spacing.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(label, style: theme.textTheme.titleSmall),
                                if (subtitle != null)
                                  Text(
                                    subtitle,
                                    style: theme.textTheme.bodySmall!.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          AnimatedScale(
                            scale: value == selected ? 1 : 0.4,
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutBack,
                            child: AnimatedOpacity(
                              opacity: value == selected ? 1 : 0,
                              duration: shortAnimationDuration,
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: colors.brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A wheel of [values] (iOS style); starts at [selected].
class _Wheel<T> extends StatefulWidget {
  const _Wheel({
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  State<_Wheel<T>> createState() => _WheelState<T>();
}

class _WheelState<T> extends State<_Wheel<T>> {
  late final FixedExtentScrollController _scroll = FixedExtentScrollController(
    initialItem: widget.values
        .indexOf(widget.selected)
        .clamp(0, widget.values.length - 1),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 240,
      child: CupertinoPicker(
        scrollController: _scroll,
        itemExtent: 52,
        onSelectedItemChanged: (index) =>
            widget.onChanged(widget.values[index]),
        children: [
          for (final value in widget.values)
            Center(
              child: Text(
                widget.label(value),
                style: theme.textTheme.headlineSmall!.copyWith(
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The salad bowl of the first screen (assets/images/README.md).
const welcomePhotoAsset = 'assets/images/welcome_bowl.jpg';

/// The photo as the AI photo sees it, the greeting and what the app does.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.l10n});

  final AppLocalizations l10n;

  /// The greeting comes just after the screen.
  static const _textDelay = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final palettes = colors.mealPalettes;
    final points = [
      (
        Icons.photo_camera_rounded,
        l10n.onboardingWelcomePhotoTitle,
        l10n.onboardingWelcomePhotoText,
        palettes[0],
      ),
      (
        Icons.qr_code_scanner_rounded,
        l10n.onboardingWelcomeScanTitle,
        l10n.onboardingWelcomeScanText,
        palettes[1],
      ),
      (
        Icons.flag_rounded,
        l10n.onboardingWelcomeGoalTitle,
        l10n.onboardingWelcomeGoalText,
        palettes[2],
      ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _ScanPhoto(),
          const SizedBox(height: Spacing.xl),
          Appear(
            index: 0,
            delay: _textDelay,
            child: Semantics(
              header: true,
              child: Text(
                l10n.onboardingWelcomeTitle,
                style: theme.textTheme.headlineMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: Spacing.s),
          Appear(
            index: 1,
            delay: _textDelay,
            child: Text(
              l10n.onboardingWelcomeText,
              style: theme.textTheme.bodyLarge!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: Spacing.s),
          // The points come while the labels pop up on the photo.
          for (final (index, (icon, title, text, palette)) in points.indexed)
            Appear(
              index: index,
              delay: const Duration(milliseconds: 900),
              from: const Offset(0.15, 0),
              child: Padding(
                padding: const EdgeInsets.only(top: Spacing.m),
                child: Row(
                  children: [
                    IconSquare(
                      icon: icon,
                      background: palette.background,
                      foreground: palette.icon,
                      gradient: context.appSurfaces.mealIcon(palette),
                      size: 44,
                      iconSize: 22,
                    ),
                    const SizedBox(width: Spacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleSmall),
                          Text(
                            text,
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The salad bowl: a line runs over it once, then the foods get their
/// labels like after an AI photo (BLS values for typical amounts: ½ avocado
/// 80 g, chickpeas 80 g, sweet potato 120 g, cherry tomatoes 100 g).
class _ScanPhoto extends StatefulWidget {
  const _ScanPhoto();

  @override
  State<_ScanPhoto> createState() => _ScanPhotoState();
}

class _ScanPhotoState extends State<_ScanPhoto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..addListener(_tickLabels);

  /// When label [index] starts to pop up (share of the animation).
  static double _labelAt(int index) => 0.3 + index * 0.1;

  /// Labels popped up so far: each one a soft tick.
  int _labels = 0;

  void _tickLabels() {
    if (_labels < 4 && _scan.value >= _labelAt(_labels)) {
      _labels++;
      if (_scan.isAnimating) Haptics.tap();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scan.isAnimating || _scan.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scan.value = 1;
    } else {
      unawaited(_scan.forward());
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    // Name, kcal, where on the square photo (0…1), label right of the dot.
    final foods = [
      (l10n.onboardingFoodTomatoes, 22, const Offset(0.49, 0.24), true),
      (l10n.onboardingFoodChickpeas, 109, const Offset(0.57, 0.50), false),
      (l10n.onboardingFoodSweetPotato, 143, const Offset(0.87, 0.63), false),
      (l10n.onboardingFoodAvocado, 106, const Offset(0.41, 0.79), true),
    ];
    return AspectRatio(
      aspectRatio: 1.2,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.summary),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            // The square photo covers the wider box: cut at top and bottom.
            final cut = (size.width - size.height) / 2;
            Offset onPhoto(Offset at) =>
                Offset(at.dx * size.width, at.dy * size.width - cut);
            return AnimatedBuilder(
              animation: _scan,
              builder: (context, _) {
                final t = _scan.value;
                final line = Curves.easeInOut.transform(
                  (t / 0.55).clamp(0.0, 1.0),
                );
                const band = 90.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      welcomePhotoAsset,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                    if (t < 0.58)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: line * (size.height + band) - band,
                        height: band,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                colors.brand.withValues(alpha: 0),
                                colors.brand.withValues(alpha: 0.45),
                              ],
                            ),
                            border: Border(
                              bottom: BorderSide(
                                color: colors.brand,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (final (index, (name, kcal, at, right))
                        in foods.indexed)
                      _FoodLabel(
                        name: name,
                        kcal:
                            '${formatKcal(kcal.toDouble(), l10n.localeName)} kcal',
                        at: onPhoto(at),
                        width: size.width,
                        right: right,
                        shown: Curves.easeOutBack.transform(
                          ((t - _labelAt(index)) / 0.25).clamp(0.0, 1.0),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// A dot on a food with its name and kcal beside it.
class _FoodLabel extends StatelessWidget {
  const _FoodLabel({
    required this.name,
    required this.kcal,
    required this.at,
    required this.width,
    required this.right,
    required this.shown,
  });

  final String name;
  final String kcal;
  final Offset at;
  final double width;
  final bool right;

  /// 0 = not yet, 1 = there (a little over 1 while popping up).
  final double shown;

  static const _dot = 14.0;

  @override
  Widget build(BuildContext context) {
    if (shown <= 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final brand = context.appColors.brand;
    final dot = Container(
      width: _dot,
      height: _dot,
      decoration: BoxDecoration(
        color: brand,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFFFFF), width: 2.5),
        boxShadow: [
          BoxShadow(color: brand.withValues(alpha: 0.7), blurRadius: 10),
        ],
      ),
    );
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE0101614),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: name),
            TextSpan(
              text: '  $kcal',
              style: const TextStyle(
                color: Color(0xB3FFFFFF),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        maxLines: 1,
        style: theme.textTheme.labelMedium!.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: right
          ? [dot, const SizedBox(width: 6), pill]
          : [pill, const SizedBox(width: 6), dot],
    );
    return Positioned(
      top: at.dy,
      left: right ? at.dx - _dot / 2 : null,
      right: right ? null : width - at.dx - _dot / 2,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: Opacity(
          opacity: shown.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.6 + 0.4 * shown,
            alignment: right ? Alignment.centerLeft : Alignment.centerRight,
            child: row,
          ),
        ),
      ),
    );
  }
}

/// The target weight; starts 5 kg below (or above) the weight.
class _TargetStep extends ConsumerStatefulWidget {
  const _TargetStep({required this.answers});

  final OnboardingAnswers answers;

  @override
  ConsumerState<_TargetStep> createState() => _TargetStepState();
}

class _TargetStepState extends ConsumerState<_TargetStep> {
  @override
  void initState() {
    super.initState();
    final answers = widget.answers;
    if (answers.targetKg == null) {
      final change = answers.direction == WeightDirection.gain ? 5 : -5;
      final start = (answers.weightKg + change).clamp(30.0, 250.0);
      // After this frame: the controller may not change while building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(onboardingControllerProvider.notifier)
            .update((a) => a.copyWith(targetKg: (start * 2).round() / 2));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final answers = ref.watch(onboardingControllerProvider).answers;
    final controller = ref.read(onboardingControllerProvider.notifier);
    String kg(double value) => l10n.weightKg(formatKg(value, locale));
    final target = answers.targetKg;
    final difference = target == null ? 0.0 : target - answers.weightKg;
    return _Question(
      title: l10n.onboardingTargetTitle,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (difference != 0)
            Text(
              difference < 0
                  ? l10n.onboardingTargetDifference(kg(-difference))
                  : l10n.onboardingTargetMore(kg(difference)),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          const SizedBox(height: Spacing.m),
          TextButton(
            onPressed: () {
              controller
                ..update((a) => a.copyWith(clearTarget: true))
                ..next();
            },
            child: Text(l10n.onboardingTargetUnknown),
          ),
        ],
      ),
      child: _Wheel<double>(
        values: _weights,
        selected:
            target ??
            (widget.answers.weightKg +
                    (widget.answers.direction == WeightDirection.gain ? 5 : -5))
                .clamp(30.0, 250.0),
        label: kg,
        onChanged: (value) {
          Haptics.tap();
          controller.update((a) => a.copyWith(targetKg: value));
        },
      ),
    );
  }
}

/// Light or one of the dark designs, each as a small live preview. A tap
/// shows the design in the whole app at once (saved only at the end).
class _DesignStep extends ConsumerWidget {
  const _DesignStep({required this.answers});

  final OnboardingAnswers answers;

  /// What the app looks like now, as one of the choices.
  static AppLook _savedLook(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final style = ref.watch(darkStyleProvider).value ?? defaultDarkStyle;
    final light = switch (mode) {
      ThemeMode.light => true,
      ThemeMode.dark => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.light,
    };
    return light ? AppLook.light : AppLook.values.byName(style.name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final look = answers.look ?? _savedLook(context, ref);
    final controller = ref.read(onboardingControllerProvider.notifier);
    String name(AppLook option) => option == AppLook.light
        ? l10n.onboardingDesignLight
        : darkStyleName(DarkStyle.values.byName(option.name), l10n);
    return _Question(
      title: l10n.onboardingDesignTitle,
      text: l10n.onboardingDesignText,
      footer: Row(
        children: [
          Icon(Icons.tune_rounded, size: 16, color: colors.inkMuted),
          const SizedBox(width: Spacing.s),
          Expanded(
            child: Text(
              l10n.onboardingDesignLater,
              style: theme.textTheme.bodySmall!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
        ],
      ),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: Spacing.m,
        crossAxisSpacing: Spacing.m,
        childAspectRatio: 0.7,
        children: [
          for (final (index, option) in AppLook.values.indexed)
            Appear(
              index: index,
              delay: const Duration(milliseconds: 140),
              child: Semantics(
                button: true,
                selected: option == look,
                label: name(option),
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () {
                    Haptics.tap();
                    controller.update((a) => a.copyWith(look: option));
                  },
                  child: Column(
                    children: [
                      Expanded(
                        child: Pop(
                          trigger: option == look,
                          amount: 0.035,
                          child: AnimatedContainer(
                            duration: shortAnimationDuration,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(Radii.l + 3),
                              border: Border.all(
                                color: option == look
                                    ? colors.brand
                                    : colors.border,
                                width: 2.5,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(Radii.l),
                              child: DarkStylePreview(
                                style: option == AppLook.light
                                    ? DarkStyle.sky
                                    : DarkStyle.values.byName(option.name),
                                light: option == AppLook.light,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Spacing.s),
                      Text(name(option), style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RemindersStep extends ConsumerWidget {
  const _RemindersStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(onboardingControllerProvider.notifier);
    final palette = context.appColors.mealPalettes[3];
    return _Question(
      title: l10n.onboardingRemindersTitle,
      text: l10n.onboardingRemindersText,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CtaButton(
            label: l10n.onboardingRemindersYes,
            onPressed: () async {
              await turnOnReminders(context, ref);
              controller.next();
            },
          ),
          const SizedBox(height: Spacing.s),
          TonalButton(
            label: l10n.onboardingRemindersLater,
            onPressed: controller.next,
          ),
        ],
      ),
      child: Center(
        child: IconSquare(
          icon: Icons.notifications_active_rounded,
          background: palette.background,
          foreground: palette.icon,
          gradient: context.appSurfaces.mealIcon(palette),
          size: 96,
          iconSize: 48,
          radius: Radii.summary,
        ),
      ),
    );
  }
}

/// "Dein Plan wird erstellt …": a ring fills, three lines tick one after
/// the other (each with a check that pops and a light vibration), then the
/// result (at once with reduced motion).
class _BuildingStep extends ConsumerStatefulWidget {
  const _BuildingStep();

  @override
  ConsumerState<_BuildingStep> createState() => _BuildingStepState();
}

class _BuildingStepState extends ConsumerState<_BuildingStep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// How many of the lines are ticked.
  int _ticked = 0;

  static const _lines = 3;

  /// Where along the ring line [index] ticks.
  static double _tickAt(int index) => (index + 1) * 0.3;

  @override
  void initState() {
    super.initState();
    _progress
      ..addListener(() {
        if (_ticked < _lines && _progress.value >= _tickAt(_ticked)) {
          setState(() => _ticked++);
          Haptics.light();
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          ref.read(onboardingControllerProvider.notifier).next();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_progress.isAnimating || _progress.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.duration = const Duration(milliseconds: 1);
    }
    unawaited(_progress.forward());
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final lines = [
      l10n.onboardingBuildingBmr,
      l10n.onboardingBuildingKcal,
      l10n.onboardingBuildingMacros,
    ];
    return AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final value = Curves.easeInOut.transform(_progress.value);
        return Padding(
          padding: const EdgeInsets.all(Spacing.l),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 140,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: value,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color: colors.brand,
                      backgroundColor: colors.track,
                    ),
                    Center(
                      child: Text(
                        '${(value * 100).round()} %',
                        style: theme.textTheme.headlineSmall!.copyWith(
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.xl),
              Text(
                l10n.onboardingBuildingTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: Spacing.l),
              for (final (index, line) in lines.indexed)
                AnimatedOpacity(
                  opacity: index < _ticked ? 1 : 0.25,
                  duration: shortAnimationDuration,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: index < _ticked ? 1 : 0.5,
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            index < _ticked
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 20,
                            color: colors.brand,
                          ),
                        ),
                        const SizedBox(width: Spacing.s),
                        Flexible(
                          child: Text(line, style: theme.textTheme.bodyLarge),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The daily goal, counting up, with the macros and the hints of
/// "Tagesziel" (under 18, losing while underweight).
class _ResultStep extends ConsumerWidget {
  const _ResultStep({required this.answers});

  final OnboardingAnswers answers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final result = answers.result;
    final input = answers.input;
    final bmi = bodyMassIndex(input.weightKg, input.heightCm);
    final hints = [
      if (result.isMinor) (l10n.goalMinorTitle, l10n.goalMinorText),
      if (input.goalType.kgPerWeek < 0 && bmi < healthyBmiMin)
        (
          l10n.goalUnderweightTitle,
          l10n.goalUnderweightText(
            '${formatKg(input.heightCm, locale)} cm',
            l10n.weightKg(formatKg(input.weightKg, locale)),
            formatBmi(bmi, locale),
          ),
        ),
    ];
    final macros = [
      (
        Nutrient.protein,
        result.macros.protein,
        CardTone.protein,
        colors.protein,
      ),
      (Nutrient.carbs, result.macros.carbs, CardTone.carbs, colors.carbs),
      (Nutrient.fat, result.macros.fat, CardTone.fat, colors.fat),
    ];
    final eta = _eta(context, ref, answers, input.goalType);
    return _Question(
      title: l10n.onboardingResultTitle,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?eta,
          for (final (title, text) in hints) ...[
            const SizedBox(height: Spacing.m),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: Spacing.xs),
                  Text(text, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          const SizedBox(height: Spacing.m),
          Text(
            l10n.onboardingResultText,
            style: theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted),
          ),
        ],
      ),
      child: Column(
        children: [
          SummaryCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: result.kcal),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : springAnimationDuration,
                  curve: Curves.easeOutCubic,
                  // The goal stands: a success vibration.
                  onEnd: Haptics.success,
                  builder: (context, kcal, _) => Text(
                    formatKcal(kcal, locale),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall!.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ),
                Text(
                  l10n.onboardingResultKcal,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.s),
          Row(
            children: [
              for (final (index, (nutrient, grams, tone, color))
                  in macros.indexed) ...[
                if (index > 0) const SizedBox(width: Spacing.s),
                Expanded(
                  child: Appear(
                    index: index,
                    delay: const Duration(milliseconds: 300),
                    child: AppCard(
                      tone: tone,
                      padding: const EdgeInsets.all(Spacing.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nutrientName(nutrient, l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium!.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                          Text(
                            '${formatGrams(grams, locale)} g',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: Spacing.xs),
                          Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(Radii.pill),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
