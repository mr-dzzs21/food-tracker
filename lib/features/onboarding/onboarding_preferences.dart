part of 'onboarding_page.dart';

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
