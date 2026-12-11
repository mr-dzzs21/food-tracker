import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/icon_square.dart';
import '../../../data/settings_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../streak.dart';

/// The warm colours of the flame: the palette of breakfast (peach).
MealPalette _flame(BuildContext context) =>
    // The vivid meal colours would make the flame shout: a calm ember.
    context.appSurfaces.vividMealIcons
    ? const MealPalette(Color(0xFF3A2A1F), Color(0xFFFFB98A))
    : context.appColors.mealPalettes.first;

/// "🔥 5" in the header of "Heute": the days in a row with entries. Hidden
/// without a streak. Tapping it opens [showStreakSheet].
class StreakChip extends ConsumerWidget {
  const StreakChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final days = ref.watch(loggedDaysProvider).value;
    if (days == null) return const SizedBox.shrink();
    final streak = loggingStreak(days, ref.watch(todayProvider));
    if (streak == 0) return const SizedBox.shrink();
    final flame = _flame(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Spacing.xs),
      child: Semantics(
        button: true,
        label: l10n.streakSemantics(streak),
        excludeSemantics: true,
        child: Material(
          color: flame.background,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => showStreakSheet(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 22,
                      color: flame.icon,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '$streak',
                      style: Theme.of(context).textTheme.titleSmall!.copyWith(
                        color: flame.icon,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The streak in detail: days in a row, the last seven days, the record and
/// what keeps it going. Calm when it broke: "Neue Serie gestartet".
Future<void> showStreakSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => const _StreakSheet(),
);

class _StreakSheet extends ConsumerWidget {
  const _StreakSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final flame = _flame(context);
    final days = ref.watch(loggedDaysProvider).value ?? const <String>{};
    final today = ref.watch(todayProvider);
    final streak = loggingStreak(days, today);
    final record = longestStreak(days);
    final loggedToday = days.contains(today);
    final week = [for (var i = 6; i >= 0; i--) addDays(today, -i)];
    final locale = l10n.localeName;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconSquare(
                  icon: Icons.local_fire_department_rounded,
                  background: flame.background,
                  foreground: flame.icon,
                  size: 56,
                  iconSize: 32,
                ),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.streakDays(streak),
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.m),
            Text(
              streak == 0
                  ? l10n.streakNone
                  : loggedToday
                  ? (streak == 1 && record > 1
                        ? l10n.streakNewStarted
                        : l10n.streakTodayDone)
                  : l10n.streakKeepGoing,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: Spacing.l),
            Semantics(
              label: l10n.streakWeekSemantics(
                '${week.where(days.contains).length}',
              ),
              excludeSemantics: true,
              child: Row(
                children: [
                  for (final day in week)
                    Expanded(
                      child: Column(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: days.contains(day)
                                  ? flame.icon
                                  : Colors.transparent,
                              border: Border.all(
                                color: days.contains(day)
                                    ? flame.icon
                                    : colors.border,
                                width: 2,
                              ),
                            ),
                            child: days.contains(day)
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: flame.background,
                                  )
                                : null,
                          ),
                          const SizedBox(height: Spacing.xs),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              DateFormat.E(locale).format(parseDayKey(day)),
                              style: theme.textTheme.labelSmall!.copyWith(
                                color: day == today
                                    ? colors.ink
                                    : colors.inkMuted,
                                fontWeight: day == today
                                    ? FontWeight.w800
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.l),
            Row(
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  size: 20,
                  color: colors.inkMuted,
                ),
                const SizedBox(width: Spacing.s),
                Expanded(
                  child: Text(
                    l10n.streakRecord(record),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.s),
            Text(
              l10n.streakNote,
              style: theme.textTheme.bodySmall!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "🔥 7 Tage am Stück – stark!" on "Heute" when the streak reaches a
/// milestone (3, 7, 14, 30 … days); once per milestone and streak.
class StreakMilestoneCard extends ConsumerWidget {
  const StreakMilestoneCard({super.key});

  /// The milestone to show today, `null` for none (also while loading).
  static String? pending(WidgetRef ref) {
    final days = ref.watch(loggedDaysProvider).value;
    final celebrated = ref.watch(streakCelebratedProvider);
    if (days == null || !celebrated.hasValue) return null;
    final key = streakMilestoneKey(days, ref.watch(todayProvider));
    return key == celebrated.value ? null : key;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = pending(ref);
    if (key == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final flame = _flame(context);
    final days = milestoneDays(key);
    return AppCard(
      color: flame.background,
      padding: const EdgeInsetsDirectional.fromSTEB(
        Spacing.m,
        Spacing.m,
        Spacing.xs,
        Spacing.m,
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            size: 36,
            color: flame.icon,
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.streakMilestoneTitle(days),
                  style: theme.textTheme.titleSmall!.copyWith(
                    color: flame.icon,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.streakMilestoneText(days),
                  style: theme.textTheme.bodySmall!.copyWith(color: flame.icon),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            color: flame.icon,
            tooltip: l10n.todayGoalCardDismiss,
            onPressed: () =>
                ref.read(streakCelebratedProvider.notifier).set(key),
          ),
        ],
      ),
    );
  }
}
