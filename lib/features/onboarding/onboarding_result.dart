part of 'onboarding_page.dart';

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
    final input = answers.input;
    if (!answers.canCalculate) {
      final minor = answers.ageGiven && isMinor(answers.age);
      final underweight =
          answers.complete &&
          !minor &&
          bodyMassIndex(input.weightKg, input.heightCm) < healthyBmiMin;
      return SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.diaryOnlyTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: Spacing.m),
            if (minor)
              Text(l10n.goalMinorTitle, style: theme.textTheme.titleMedium)
            else if (answers.complete)
              Text(
                underweight
                    ? l10n.goalUnderweightTitle
                    : l10n.goalTargetLowTitle,
                style: theme.textTheme.titleMedium,
              ),
            Text(
              minor
                  ? l10n.goalMinorText
                  : !answers.complete
                  ? l10n.diaryOnlyBody
                  : l10n.unsafeGoal,
            ),
          ],
        ),
      );
    }
    final result = answers.result;
    final hints = [if (result.wasClamped) (l10n.goalTitle, l10n.targetClamped)];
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
          Text(
            '${input.age} ${l10n.ageUnitShort} · ${formatKg(input.heightCm, locale)} cm · ${l10n.weightKg(formatKg(input.weightKg, locale))}',
          ),
          TextButton(
            onPressed: () =>
                ref.read(onboardingControllerProvider.notifier).editBodyData(),
            child: Text(l10n.actionEdit),
          ),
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
