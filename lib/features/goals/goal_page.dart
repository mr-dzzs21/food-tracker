import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/eating_disorder_help.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/pill_choices.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selectable_card.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import 'calculator.dart';
import 'goal_enums.dart';
import 'goals_repository.dart';

part 'goal_fields.dart';
part 'goal_result.dart';

/// Calculates or sets the daily calorie and macro goal.
///
/// Two modes: "Berechnen" (calculator with a live result) and "Selbst
/// eingeben" (calories typed in, macros optional). The saved goal prefills
/// the form. The disclaimer and the eating-disorder help are always visible.
class GoalPage extends ConsumerWidget {
  const GoalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final goal = ref.watch(goalProvider);
    final target = ref.watch(targetWeightProvider);
    return Scaffold(
      appBar: PageHeader(title: l10n.goalTitle),
      body: switch ((goal, target)) {
        // The form reads the saved values only once, when it is created, so
        // the user's typing is not overwritten by later updates.
        (AsyncData(value: final saved), AsyncData(value: final savedTarget)) =>
          _GoalForm(saved: saved, savedTarget: savedTarget),
        (AsyncError(), _) || (_, AsyncError()) => StatusView(
          icon: Icons.error_outline_rounded,
          title: l10n.errorGeneric,
          actionLabel: l10n.actionRetry,
          onAction: () => ref
            ..invalidate(goalProvider)
            ..invalidate(targetWeightProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

enum _Mode { calculate, manual }

/// Highest calories a manual goal may have (protects against typos).
const _maxManualKcal = 10000;

/// Highest grams for one macro goal.
const _maxMacroGrams = 1000.0;

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.saved, required this.savedTarget});

  final UserGoalRow? saved;

  /// The target weight from "Profil" (shared with the weight chart).
  final double? savedTarget;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  final _formKey = GlobalKey<FormState>();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _target = TextEditingController();
  final _manualKcal = TextEditingController();
  final _macros = {
    Nutrient.protein: TextEditingController(),
    Nutrient.carbs: TextEditingController(),
    Nutrient.fat: TextEditingController(),
  };

  _Mode _mode = _Mode.calculate;
  Sex _sex = Sex.unspecified;
  ActivityLevel _activity = ActivityLevel.low;
  GoalType _goalType = GoalType.maintain;

  /// Without a saved goal the app suggests keeping muscle (more protein is
  /// safe for healthy adults and helps when losing weight).
  MuscleGoal _muscle = MuscleGoal.keep;
  bool _saving = false;

  /// The saved goal is put into the fields only once.
  bool _isPrefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Needs the locale for the decimal comma, so not in initState.
    if (_isPrefilled) return;
    _isPrefilled = true;
    _prefill(widget.saved);
  }

  void _prefill(UserGoalRow? saved) {
    final locale = AppLocalizations.of(context).localeName;
    String text(double value) => formatInputNumber(value, locale);
    final target = widget.savedTarget;
    if (target != null) _target.text = text(target);
    if (saved == null) return;
    // Goals saved before the muscle question used the standard protein.
    _muscle = saved.muscleGoal ?? MuscleGoal.standard;

    _manualKcal.text = '${saved.kcal}';
    // The saved macros go into the manual fields (whole grams), so typing
    // one value changes only that value; nothing else is recalculated
    // (owner's wish).
    for (final (nutrient, value) in [
      (Nutrient.protein, saved.protein),
      (Nutrient.carbs, saved.carbs),
      (Nutrient.fat, saved.fat),
    ]) {
      if (value != null) {
        _macros[nutrient]!.text = formatInputNumber(
          value,
          locale,
          maxDecimals: 0,
        );
      }
    }
    final sex = saved.sex;
    final age = saved.age;
    final height = saved.heightCm;
    final weight = saved.weightKg;
    final activity = saved.activity;
    final goalType = saved.goalType;
    if (sex != null &&
        age != null &&
        height != null &&
        weight != null &&
        activity != null &&
        goalType != null) {
      _sex = sex;
      _age.text = '$age';
      _height.text = text(height);
      _weight.text = text(weight);
      _activity = activity;
      _goalType = goalType;
      return;
    }

    // A goal typed in by hand.
    _mode = _Mode.manual;
  }

  @override
  void dispose() {
    for (final controller in [
      _age,
      _height,
      _weight,
      _target,
      _manualKcal,
      ..._macros.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Reading the fields

  /// The language decides how "1.000" or "1,5" is read (see parseUserNumber).
  String get _locale => AppLocalizations.of(context).localeName;

  int? get _ageValue => parseUserInt(_age.text, _locale);

  /// The calculator input, or `null` while a field is empty or invalid.
  CalculatorInput? get _input {
    final age = _ageValue;
    final height = parseUserNumber(_height.text, _locale);
    final weight = parseUserNumber(_weight.text, _locale);
    if (age == null || height == null || weight == null) return null;
    final input = CalculatorInput(
      sex: _sex,
      age: age,
      heightCm: height,
      weightKg: weight,
      activity: _activity,
      goalType: _goalType,
      muscle: _muscle,
    );
    return input.isValid ? input : null;
  }

  /// The target weight, or `null` while the field is empty or invalid.
  double? get _targetValue {
    final kg = parseUserNumber(_target.text, _locale);
    return kg != null && isValidWeightKg(kg) ? kg : null;
  }

  /// A typed target weight picks a matching goal: lower → lose slowly,
  /// higher → gain slowly. A goal that already fits is kept.
  void _onTargetChanged() {
    final target = _targetValue;
    final weight = parseUserNumber(_weight.text, _locale);
    setState(() {
      if (target == null || weight == null || !isValidWeightKg(weight)) {
        return;
      }
      final change = target - weight;
      if (change.abs() < 0.05) return;
      final pace = _goalType.kgPerWeek;
      if (change < 0 && pace >= 0) _goalType = GoalType.loseSlow;
      if (change > 0 && pace <= 0) _goalType = GoalType.gainSlow;
    });
  }

  /// Lowest goal without the confirm dialog: from the calculator fields if
  /// they are filled in, otherwise 1200 kcal.
  double get _manualFloor {
    final input = _input;
    if (input == null) return minimumGoalKcal;
    return calculateGoal(input).floor;
  }

  /// Validator for a number field: empty is fine (no error while typing),
  /// otherwise the value must pass [isValid].
  String? Function(String?) _numberValidator(
    bool Function(String text) isValid,
    String message,
  ) {
    return (text) {
      final trimmed = (text ?? '').trim();
      if (trimmed.isEmpty) return null;
      return isValid(trimmed) ? null : message;
    };
  }

  // ---------------------------------------------------------------------------
  // Saving

  Future<void> _saveCalculated(GoalResult result, CalculatorInput input) {
    if (!supportsAutomaticGoal(input, _targetValue)) return Future.value();
    // An invalid target weight is shown as a field error, not saved.
    final target = _targetValue;
    if (_target.text.trim().isNotEmpty && target == null) {
      _formKey.currentState?.validate();
      return Future.value();
    }
    return _save(() async {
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
      await ref.read(minorSettingProvider.notifier).recordAge(input.age);
      await ref.read(targetWeightProvider.notifier).set(target);
    });
  }

  Future<void> _saveManual() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    // Checked by the validator above.
    final kcal = parseUserInt(_manualKcal.text, _locale);
    if (kcal == null) return;
    final floor = _manualFloor;
    if (kcal < floor) {
      final confirmed = await _confirmBelowFloor(floor);
      if (confirmed != true || !mounted) return;
    }
    double? grams(Nutrient nutrient) =>
        parseUserNumber(_macros[nutrient]!.text, _locale);
    final macros = manualMacros(
      kcal.toDouble(),
      protein: grams(Nutrient.protein),
      fat: grams(Nutrient.fat),
      carbs: grams(Nutrient.carbs),
    );
    if (macros.protein * 4 + macros.carbs * 4 + macros.fat * 9 > kcal * 1.1) {
      final l10n = AppLocalizations.of(context);
      if (!await showConfirmDialog(
            context,
            title: l10n.goalTitle,
            message: l10n.macroMismatch,
            confirmLabel: l10n.actionSave,
          ) ||
          !mounted) {
        return;
      }
    }
    // Retain a known age restriction when replacing a legacy calculated
    // goal with a manual one, which deliberately drops the input fields.
    final previousAge = ref.read(goalProvider).value?.age;
    if (previousAge != null && isMinor(previousAge)) {
      await ref.read(minorSettingProvider.notifier).recordAge(previousAge);
      if (!mounted) return;
    }
    await _save(
      // No calculator inputs: a manual goal removes the old ones.
      () => ref
          .read(goalsRepositoryProvider)
          .saveGoal(
            kcal: kcal,
            protein: macros.protein,
            carbs: macros.carbs,
            fat: macros.fat,
          ),
    );
  }

  Future<bool?> _confirmBelowFloor(double floor) {
    final l10n = AppLocalizations.of(context);
    final kcal = formatKcal(floor, l10n.localeName);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.goalBelowFloorTitle(kcal)),
        content: Text(l10n.goalBelowFloorText(kcal)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.goalBelowFloorChange),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.goalBelowFloorSave),
          ),
        ],
      ),
    );
  }

  /// Runs [write], shows "gespeichert" and closes the page.
  Future<void> _save(Future<void> Function() write) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).goalSaved;
    setState(() => _saving = true);
    try {
      await write();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
    if (!mounted) return;
    // Back to where the page was opened (Profil, or Heute via
    // Routes.todayGoal); if there is nothing to go back to, open Profil.
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.profile);
    }
  }

  // ---------------------------------------------------------------------------
  // Layout

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final input = _input;
    final result = input == null || !supportsAutomaticGoal(input, _targetValue)
        ? null
        : calculateGoal(input);

    return Column(
      children: [
        Expanded(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            // Not a ListView: the Form can only validate fields that are
            // built.
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                top: Spacing.s,
                bottom: Spacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
                    child: PillChoices<_Mode>(
                      segmented: true,
                      choices: [
                        PillChoice(l10n.goalModeCalculate, _Mode.calculate),
                        PillChoice(l10n.goalModeManual, _Mode.manual),
                      ],
                      selected: _mode,
                      onSelected: (mode) => setState(() => _mode = mode),
                    ),
                  ),
                  const SizedBox(height: Spacing.s),
                  if (_mode == _Mode.calculate)
                    ..._calculatorFields(l10n, result)
                  else
                    ..._manualFields(l10n),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Spacing.l + Spacing.xs,
                      Spacing.xl,
                      Spacing.l + Spacing.xs,
                      0,
                    ),
                    child: Text(
                      l10n.disclaimerGoals,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      Spacing.l,
                      Spacing.l,
                      Spacing.l,
                      0,
                    ),
                    child: AppCard(child: EatingDisorderHelp()),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Always reachable, below the scrolling form.
        BottomCtaBar(
          child: _mode == _Mode.calculate
              ? CtaButton(
                  icon: Icons.check_rounded,
                  label: l10n.goalApply,
                  onPressed: result == null || input == null || _saving
                      ? null
                      : () => _saveCalculated(result, input),
                )
              : CtaButton(
                  icon: Icons.check_rounded,
                  label: l10n.actionSave,
                  onPressed: _saving ? null : _saveManual,
                ),
        ),
      ],
    );
  }

  List<Widget> _calculatorFields(AppLocalizations l10n, GoalResult? result) {
    const gap = SizedBox(height: Spacing.m);
    final age = _ageValue;

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Label(l10n.goalSexLabel),
              PillChoices<Sex>(
                segmented: true,
                choices: [
                  for (final sex in Sex.values)
                    PillChoice(_sexLabel(sex, l10n), sex),
                ],
                selected: _sex,
                onSelected: (sex) => setState(() => _sex = sex),
              ),
              gap,
              _NumberField(
                controller: _age,
                label: l10n.goalAgeLabel,
                suffix: l10n.goalAgeSuffix,
                decimal: false,
                validator: _numberValidator((text) {
                  final value = parseUserInt(text, l10n.localeName);
                  return value != null && isValidAge(value);
                }, l10n.goalAgeInvalid),
                onChanged: () => setState(() {}),
              ),
              gap,
              _NumberField(
                controller: _height,
                label: l10n.goalHeightLabel,
                suffix: 'cm',
                validator: _numberValidator((text) {
                  final value = parseUserNumber(text, l10n.localeName);
                  return value != null && isValidHeightCm(value);
                }, l10n.goalHeightInvalid),
                onChanged: () => setState(() {}),
              ),
              gap,
              _NumberField(
                controller: _weight,
                label: l10n.goalWeightLabel,
                suffix: 'kg',
                validator: _numberValidator((text) {
                  final value = parseUserNumber(text, l10n.localeName);
                  return value != null && isValidWeightKg(value);
                }, l10n.goalWeightInvalid),
                onChanged: () => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      SectionHeader(l10n.goalActivityLabel),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final level in ActivityLevel.values)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.s),
                child: SelectableCard(
                  title: _activityLabel(level, l10n),
                  subtitle: _activityText(level, l10n),
                  selected: _activity == level,
                  onTap: () => setState(() => _activity = level),
                ),
              ),
          ],
        ),
      ),
      CardSection(
        title: l10n.goalTypeLabel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillChoices<GoalType>(
              segmented: true,
              choices: [
                for (final type in GoalType.values)
                  PillChoice(_goalTypeLabel(type, l10n), type),
              ],
              selected: _goalType,
              onSelected: (type) => setState(() => _goalType = type),
            ),
            gap,
            _NumberField(
              controller: _target,
              label: l10n.goalTargetWeightLabel,
              suffix: 'kg',
              validator: _numberValidator((text) {
                final value = parseUserNumber(text, l10n.localeName);
                return value != null && isValidWeightKg(value);
              }, l10n.goalWeightInvalid),
              onChanged: _onTargetChanged,
            ),
            ?_targetNote(l10n),
          ],
        ),
      ),
      ?_weightHint(l10n),
      SectionHeader(switch (_goalType.kgPerWeek) {
        < 0 => l10n.goalMuscleLabelLose,
        > 0 => l10n.goalMuscleLabelGain,
        _ => l10n.goalMuscleLabelMaintain,
      }),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final muscle in _muscleOrder)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.s),
                child: SelectableCard(
                  title: _muscleLabel(muscle, l10n),
                  subtitle: _muscleText(muscle, l10n),
                  selected: _muscle == muscle,
                  onTap: () => setState(() => _muscle = muscle),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: Spacing.l),
      // Shown as soon as the age is known, even before the result.
      if (age != null && isValidAge(age) && isMinor(age)) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
          child: _InfoCard(
            title: l10n.goalMinorTitle,
            text: l10n.goalMinorText,
          ),
        ),
        gap,
      ],
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
        child: _ResultCard(result: result, input: _input),
      ),
    ];
  }

  /// Under the target weight: how long it takes, or which goal fits.
  Widget? _targetNote(AppLocalizations l10n) {
    final target = _targetValue;
    final weight = parseUserNumber(_weight.text, _locale);
    if (target == null || weight == null || !isValidWeightKg(weight)) {
      return null;
    }
    final locale = l10n.localeName;
    String kg(double value) => l10n.weightKg(formatKg(value, locale));
    final change = target - weight;
    if (change.abs() < 0.05) return null;
    final input = _input;
    if (input == null || !supportsAutomaticGoal(input, target)) return null;
    if (calculateGoal(input).wasClamped) return Text(l10n.targetClamped);
    final weeks = projectedWeeks(input, target);
    final String text;
    if (weeks != null) {
      final today = parseDayKey(ref.watch(todayProvider));
      text = l10n.goalTargetEta(
        kg(change.abs()),
        weeks,
        roughDate(today.add(Duration(days: weeks * 7)), today, l10n),
      );
    } else if (change < 0) {
      text = l10n.goalTargetNeedsLose(kg(target));
    } else {
      text = l10n.goalTargetNeedsGain(kg(target));
    }
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.s),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }

  /// A hint when the target or the current weight is below a healthy BMI.
  Widget? _weightHint(AppLocalizations l10n) {
    final height = parseUserNumber(_height.text, _locale);
    final weight = parseUserNumber(_weight.text, _locale);
    if (height == null ||
        !isValidHeightCm(height) ||
        weight == null ||
        !isValidWeightKg(weight)) {
      return null;
    }
    final locale = l10n.localeName;
    String kg(double value) => l10n.weightKg(formatKg(value, locale));
    String bmi(double value) => formatBmi(value, locale);
    final heightText = '${formatKg(height, locale)} cm';
    final currentBmi = bodyMassIndex(weight, height);
    final target = _targetValue;
    final String title;
    final String text;
    if (_goalType.kgPerWeek < 0 && currentBmi < healthyBmiMin) {
      title = l10n.goalUnderweightTitle;
      text = l10n.goalUnderweightText(heightText, kg(weight), bmi(currentBmi));
    } else if (target != null &&
        target < weight &&
        bodyMassIndex(target, height) < healthyBmiMin) {
      title = l10n.goalTargetLowTitle;
      text = l10n.goalTargetLowText(
        heightText,
        kg(target),
        bmi(bodyMassIndex(target, height)),
        // Rounded up to half a kilo, so the suggestion is not below 18.5.
        kg((weightAtBmi(healthyBmiMin, height) * 2).ceil() / 2),
      );
    } else {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.m, Spacing.l, 0),
      child: _InfoCard(title: title, text: text),
    );
  }

  List<Widget> _manualFields(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final maxGrams = formatKcal(_maxMacroGrams, l10n.localeName);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
        child: AppCard(
          child: _NumberField(
            controller: _manualKcal,
            label: l10n.goalManualKcal,
            suffix: 'kcal',
            decimal: false,
            validator: (text) {
              // Whole calories only: "2.000" is 2000 in German, never 2.
              final value = parseUserInt(text ?? '', l10n.localeName);
              return value == null || value < 1 || value > _maxManualKcal
                  ? l10n.goalManualKcalInvalid(
                      formatKcal(_maxManualKcal.toDouble(), l10n.localeName),
                    )
                  : null;
            },
          ),
        ),
      ),
      CardSection(
        title: l10n.goalManualMacrosTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.goalManualMacrosHint, style: theme.textTheme.bodySmall),
            for (final MapEntry(key: nutrient, value: controller)
                in _macros.entries) ...[
              const SizedBox(height: Spacing.m),
              _NumberField(
                controller: controller,
                label: nutrientName(nutrient, l10n),
                suffix: 'g',
                validator: _numberValidator((text) {
                  final value = parseUserNumber(text, l10n.localeName);
                  return value != null && value >= 0 && value <= _maxMacroGrams;
                }, l10n.goalMacroInvalid(maxGrams)),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

// -----------------------------------------------------------------------------
// Texts for the enums

String _sexLabel(Sex sex, AppLocalizations l10n) => switch (sex) {
  Sex.male => l10n.goalSexMale,
  Sex.female => l10n.goalSexFemale,
  Sex.unspecified => l10n.goalSexUnspecified,
};

String _activityLabel(ActivityLevel level, AppLocalizations l10n) =>
    switch (level) {
      ActivityLevel.low => l10n.goalActivityLow,
      ActivityLevel.light => l10n.goalActivityLight,
      ActivityLevel.active => l10n.goalActivityActive,
      ActivityLevel.veryActive => l10n.goalActivityVeryActive,
    };

String _activityText(ActivityLevel level, AppLocalizations l10n) =>
    switch (level) {
      ActivityLevel.low => l10n.goalActivityLowText,
      ActivityLevel.light => l10n.goalActivityLightText,
      ActivityLevel.active => l10n.goalActivityActiveText,
      ActivityLevel.veryActive => l10n.goalActivityVeryActiveText,
    };

String _goalTypeLabel(GoalType type, AppLocalizations l10n) => switch (type) {
  GoalType.maintain => l10n.goalTypeMaintain,
  GoalType.loseSlow => l10n.goalTypeLoseSlow,
  GoalType.lose => l10n.goalTypeLose,
  GoalType.gainSlow => l10n.goalTypeGainSlow,
};

/// Most muscle first, like the activity levels.
const _muscleOrder = [MuscleGoal.train, MuscleGoal.keep, MuscleGoal.standard];

String _muscleLabel(MuscleGoal muscle, AppLocalizations l10n) =>
    switch (muscle) {
      MuscleGoal.train => l10n.goalMuscleTrain,
      MuscleGoal.keep => l10n.goalMuscleKeep,
      MuscleGoal.standard => l10n.goalMuscleStandard,
    };

String _muscleText(MuscleGoal muscle, AppLocalizations l10n) =>
    switch (muscle) {
      MuscleGoal.train => l10n.goalMuscleTrainText,
      MuscleGoal.keep => l10n.goalMuscleKeepText,
      MuscleGoal.standard => l10n.goalMuscleStandardText,
    };

/// "Anfang Mai", "Mitte Februar 2028": a date as rough as the estimate. The
/// year is only named when it is not the current one.
String roughDate(DateTime date, DateTime today, AppLocalizations l10n) {
  final pattern = date.year == today.year ? 'MMMM' : 'MMMM y';
  final month = DateFormat(pattern, l10n.localeName).format(date);
  return switch (date.day) {
    <= 10 => l10n.goalEtaEarly(month),
    <= 20 => l10n.goalEtaMid(month),
    _ => l10n.goalEtaLate(month),
  };
}
