import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/pill_choices.dart';
import '../../l10n/app_localizations.dart';
import 'water_repository.dart';

/// Most glasses the card shows in its row; a bigger goal still counts.
const _maxGlasses = 12;

/// The calm blue of water: the meal palette that is blue.
MealPalette _waterPalette(AppColors colors) => colors.mealPalettes[4];

/// "Wasser" on "Heute": the water of [day] as a row of glasses
/// (tap a glass to fill up to it, tap the last full one to empty it),
/// "1,25 / 2 L", "−" and "+ 250 ml". Reaching the goal shows a quiet
/// "Tagesziel erreicht"; more is never marked as too much. The ⚙ opens
/// goal and glass size.
class WaterCard extends ConsumerWidget {
  const WaterCard({super.key, required this.day});

  /// The day shown on "Heute" (`yyyy-MM-dd`).
  final String day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final palette = _waterPalette(colors);
    final locale = l10n.localeName;
    final ml = ref.watch(waterOfDayProvider(day)).value ?? 0;
    final goal = ref.watch(waterGoalProvider).value ?? defaultWaterGoalMl;
    final glass = ref.watch(waterGlassProvider).value ?? defaultWaterGlassMl;
    final repository = ref.read(waterRepositoryProvider);
    final glasses = (goal / glass).ceil().clamp(1, _maxGlasses);
    final full = (ml / glass).floor().clamp(0, glasses);
    final reached = ml >= goal;

    void setTo(int value) => unawaited(repository.set(day, value));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconSquare(
                icon: Icons.water_drop_rounded,
                background: palette.background,
                foreground: palette.icon,
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Text(l10n.waterTitle, style: theme.textTheme.titleSmall),
              ),
              Semantics(
                label: l10n.waterSemantics(
                  formatLitres(ml, locale),
                  formatLitres(goal, locale),
                ),
                excludeSemantics: true,
                child: Text(
                  l10n.waterAmountOfGoal(
                    formatLitres(ml, locale),
                    formatLitres(goal, locale),
                  ),
                  style: theme.textTheme.titleSmall!.copyWith(
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
              RoundIconButton(
                icon: Icons.tune_rounded,
                tooltip: l10n.waterSettingsTitle,
                iconSize: 20,
                background: colors.surfaceAlt,
                foreground: colors.inkMuted,
                onPressed: () => showWaterSettingsSheet(context),
              ),
            ],
          ),
          const SizedBox(height: Spacing.s),
          // The buttons below say the same for screen readers.
          ExcludeSemantics(
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (var index = 0; index < glasses; index++)
                  _Glass(
                    full: index < full,
                    palette: palette,
                    track: colors.track,
                    onTap: () => setTo(
                      index + 1 == full ? index * glass : (index + 1) * glass,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.s),
          Row(
            children: [
              RoundIconButton(
                icon: Icons.remove_rounded,
                tooltip: l10n.waterRemove(
                  formatInputNumber(glass.toDouble(), locale),
                ),
                background: colors.surfaceAlt,
                onPressed: ml == 0
                    ? null
                    : () => unawaited(repository.add(day, -glass)),
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: reached
                    ? Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: palette.icon,
                          ),
                          const SizedBox(width: Spacing.xs),
                          Flexible(
                            child: Text(
                              l10n.waterGoalReached,
                              style: theme.textTheme.bodyMedium!.copyWith(
                                color: colors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              TonalButton(
                icon: Icons.add_rounded,
                label: l10n.waterAdd(
                  formatInputNumber(glass.toDouble(), locale),
                ),
                onPressed: ml >= maxWaterMlPerDay
                    ? null
                    : () => unawaited(repository.add(day, glass)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One glass of the row: a drop, full or empty, with a 40 px touch area.
class _Glass extends StatelessWidget {
  const _Glass({
    required this.full,
    required this.palette,
    required this.track,
    required this.onTap,
  });

  final bool full;
  final MealPalette palette;
  final Color track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: 22,
    child: SizedBox(
      width: 40,
      height: 40,
      child: Icon(
        full ? Icons.water_drop_rounded : Icons.water_drop_outlined,
        size: 26,
        color: full ? palette.icon : track,
      ),
    ),
  );
}

/// "Wasser einstellen": daily goal and glass size.
Future<void> showWaterSettingsSheet(BuildContext context) =>
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _WaterSettingsSheet(),
    );

class _WaterSettingsSheet extends ConsumerWidget {
  const _WaterSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    final goal = ref.watch(waterGoalProvider).value ?? defaultWaterGoalMl;
    final glass = ref.watch(waterGlassProvider).value ?? defaultWaterGlassMl;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.waterSettingsTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Spacing.l),
            Text(l10n.waterGoalLabel, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.s),
            PillChoices<int>(
              choices: [
                for (final ml in waterGoalChoicesMl)
                  PillChoice(l10n.waterLitres(formatLitres(ml, locale)), ml),
              ],
              selected: goal,
              onSelected: (ml) =>
                  unawaited(ref.read(waterGoalProvider.notifier).set(ml)),
            ),
            const SizedBox(height: Spacing.s),
            Text(l10n.waterGoalHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.l),
            Text(l10n.waterGlassLabel, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.s),
            PillChoices<int>(
              choices: [
                for (final ml in waterGlassChoicesMl)
                  PillChoice(
                    l10n.waterMl(formatInputNumber(ml.toDouble(), locale)),
                    ml,
                  ),
              ],
              selected: glass,
              onSelected: (ml) =>
                  unawaited(ref.read(waterGlassProvider.notifier).set(ml)),
            ),
          ],
        ),
      ),
    );
  }
}
