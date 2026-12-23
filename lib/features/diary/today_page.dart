import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/appear.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../fasting/fasting_card.dart';
import '../goals/goals_repository.dart';
import '../onboarding/onboarding_gate.dart';
import '../products/nutrients.dart';
import '../reminders/enable_reminders.dart';
import '../reminders/reminder_settings.dart';
import '../water/water_card.dart';
import 'day_nutrients_page.dart';
import 'diary_repository.dart';
import 'widgets/day_ring.dart';
import 'widgets/goal_prompt.dart';
import 'widgets/kcal_summary.dart';
import 'widgets/macro_bars.dart';
import 'widgets/meal_card.dart';
import 'widgets/meal_sheet.dart';
import 'widgets/reminder_prompt.dart';
import 'widgets/repeat_meal.dart';
import 'widgets/streak.dart';

/// Tab "Heute": weekday and date with ‹ ›, the summary card (the day ring
/// with the kcal in the middle and the kcal bar), the three macro cards,
/// once something is logged a row "Alle Nährwerte" (sugars, salt, fibre;
/// opens every nutrient of the day), below them one card per meal. Tapping a card opens its entries in a
/// sheet. At the end the water of the day ([WaterCard]) and, on today,
/// intermittent fasting ([FastingCard]).
class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    final entries = ref.watch(selectedDayEntriesProvider);
    final slots = ref.watch(mealSlotsProvider);
    final goal = ref.watch(goalProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch ((entries, slots, goal)) {
          // While another day loads, the entries of the last day stay (see
          // selectedDayEntriesProvider): no spinner, the ring animates.
          (
            AsyncValue(hasError: false, value: final entries?),
            AsyncData(value: final slots),
            AsyncData(value: final goal),
          ) =>
            _TodayContent(day: day, entries: entries, slots: slots, goal: goal),
          (AsyncError(), _, _) ||
          (_, AsyncError(), _) ||
          (_, _, AsyncError()) => _HeaderOnly(
            day: day,
            child: StatusView(
              icon: Icons.error_outline_rounded,
              title: AppLocalizations.of(context).errorGeneric,
              actionLabel: AppLocalizations.of(context).actionRetry,
              onAction: () => ref
                ..invalidate(selectedDayEntriesProvider)
                ..invalidate(mealSlotsProvider)
                ..invalidate(goalProvider),
            ),
          ),
          _ => _HeaderOnly(
            day: day,
            child: const Padding(
              padding: EdgeInsets.all(Spacing.xxl),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        },
      ),
    );
  }
}

/// While loading or after an error: the date header, then [child].
class _HeaderOnly extends StatelessWidget {
  const _HeaderOnly({required this.day, required this.child});

  final String day;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      _DayHeader(day: day),
      child,
    ],
  );
}

/// "SAMSTAG" over "14. November" (+ a "Heute" pill) and ‹ ›. Tapping the
/// date opens a date picker; on another day the "Heute" pill is a button
/// that jumps back.
class _DayHeader extends ConsumerWidget {
  const _DayHeader({required this.day});

  final String day;

  Future<void> _pickDay(BuildContext context, WidgetRef ref) async {
    final clock = ref.read(clockProvider);
    // The same limits as ‹ › (the picker fails for a day outside them).
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDayKey(clampSelectableDay(day, clock)),
      firstDate: parseDayKey(firstSelectableDay),
      lastDate: parseDayKey(lastSelectableDay(clock)),
    );
    if (picked != null && context.mounted) {
      ref.read(selectedDayProvider.notifier).set(dayKeyOf(picked));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final date = parseDayKey(day);
    final isToday = day == ref.watch(todayProvider);
    final notifier = ref.read(selectedDayProvider.notifier);
    final pillStyle = Theme.of(context).textTheme.labelMedium!
        .copyWith(color: colors.onTonal, fontWeight: FontWeight.w800);
    const pillPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 4);

    return PageHeader(
      overline: DateFormat.EEEE(locale).format(date),
      // Wrap: with large text the pill moves below the date.
      titleWidget: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Spacing.s,
        children: [
          Tooltip(
            message: l10n.dayPick,
            child: InkWell(
              onTap: () => _pickDay(context, ref),
              borderRadius: BorderRadius.circular(Radii.s),
              child: Text(
                DateFormat.MMMMd(locale).format(date),
                style: PageHeader.titleStyle(context, large: true),
              ),
            ),
          ),
          if (isToday)
            Container(
              padding: pillPadding,
              decoration: ShapeDecoration(
                color: colors.tonal,
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.dayTodayBadge, style: pillStyle),
            )
          else
            TextButton(
              onPressed: notifier.today,
              style: TextButton.styleFrom(
                backgroundColor: colors.tonal,
                foregroundColor: colors.onTonal,
                textStyle: pillStyle,
                minimumSize: const Size(48, 28),
                padding: pillPadding,
                tapTargetSize: MaterialTapTargetSize.padded,
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.dayJumpToday),
            ),
        ],
      ),
      actions: [
        const StreakChip(),
        // Disabled at the first and last day the date picker offers.
        RoundIconButton(
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.dayPrevious,
          onPressed: notifier.canGoBack ? notifier.previous : null,
        ),
        RoundIconButton(
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.dayNext,
          onPressed: notifier.canGoForward ? notifier.next : null,
        ),
      ],
    );
  }
}

class _TodayContent extends ConsumerWidget {
  const _TodayContent({
    required this.day,
    required this.entries,
    required this.slots,
    required this.goal,
  });

  final String day;
  final List<DayEntry> entries;
  final List<MealSlot> slots;
  final UserGoalRow? goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final totals = DayTotals.of(entries);
    final goal = this.goal;
    final showGoalPrompt =
        goal == null && ref.watch(goalCardDismissedProvider).value == false;
    // Reminders are offered in context: once something is logged, and never
    // together with the goal card.
    final showReminderPrompt =
        !showGoalPrompt &&
        entries.isNotEmpty &&
        ref.watch(reminderSettingsProvider).value?.enabled == false &&
        ref.watch(reminderCardDismissedProvider).value == false;
    final missingKcal = totals.all[Nutrient.kcal].missingCount;
    final smallStyle = theme.textTheme.labelMedium!.copyWith(
      color: colors.inkMuted,
      fontWeight: FontWeight.w600,
    );

    // Visible meals, plus hidden meals that have entries on this day.
    final slotIdsWithEntries = {for (final item in entries) item.slot.id};
    final shownSlots = [
      for (final slot in slots)
        if (!slot.isHidden || slotIdsWithEntries.contains(slot.id)) slot,
    ];

    final ringMeals = ringMealsOf(entries, day);
    final materialL10n = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final mealTimes = {
      for (final meal in ringMeals)
        meal.slot.id: materialL10n.formatTimeOfDay(
          TimeOfDay(hour: meal.minute ~/ 60, minute: meal.minute % 60),
          alwaysUse24HourFormat: use24h,
        ),
    };

    final children = <Widget>[
      _DayHeader(day: day),
      // New users: the onboarding after a few seconds on "Heute".
      const OnboardingGate(),
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
        child: _GoalCelebration(
          day: day,
          isToday: day == ref.watch(todayProvider),
          reached: goal != null && totals.all[Nutrient.kcal].value >= goal.kcal,
          child: SummaryCard(
            child: _DaySummary(
              day: day,
              totals: totals,
              ringMeals: ringMeals,
              goal: goal,
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
        child: MacroBars(totals: totals.all, goal: goal),
      ),
      if (entries.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.l,
            Spacing.s,
            Spacing.l,
            0,
          ),
          child: _AllNutrientsRow(
            totals: totals.all,
            onTap: () => context.push(Routes.dayNutrients(day)),
          ),
        ),
      if (goal == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.page,
            Spacing.m,
            Spacing.page,
            0,
          ),
          child: Text(l10n.todayReferenceNote, style: smallStyle),
        ),
      if (missingKcal > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.page,
            Spacing.s,
            Spacing.page,
            0,
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: colors.inkMuted,
              ),
              const SizedBox(width: Spacing.xs),
              Flexible(
                child: Text(
                  l10n.todayMissingValues(missingKcal),
                  style: smallStyle,
                ),
              ),
            ],
          ),
        ),
      if (day == ref.watch(todayProvider) &&
          StreakMilestoneCard.pending(ref) != null)
        const Padding(
          padding: EdgeInsets.fromLTRB(Spacing.l, Spacing.m, Spacing.l, 0),
          child: _CelebrateOnce(child: StreakMilestoneCard()),
        ),
      if (showGoalPrompt)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.l,
            Spacing.m,
            Spacing.l,
            0,
          ),
          child: GoalPrompt(
            // Pushed on this tab, so "back" and saving return to Heute.
            onSetGoal: () => context.push(Routes.todayGoal),
            onDismiss: () =>
                ref.read(goalCardDismissedProvider.notifier).dismiss(),
          ),
        ),
      if (showReminderPrompt)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.l,
            Spacing.m,
            Spacing.l,
            0,
          ),
          child: ReminderPrompt(
            onTurnOn: () => turnOnReminders(context, ref, confirm: true),
            onDismiss: () =>
                ref.read(reminderCardDismissedProvider.notifier).dismiss(),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.page,
          Spacing.xl,
          Spacing.page,
          Spacing.xs,
        ),
        child: Text(l10n.mealsTitle, style: theme.textTheme.titleMedium),
      ),
      for (final slot in shownSlots)
        Padding(
          key: ValueKey(slot.id),
          padding: const EdgeInsets.fromLTRB(
            Spacing.l,
            Spacing.s,
            Spacing.l,
            0,
          ),
          child: Column(
            children: [
              MealCard(
                slot: slot,
                time: mealTimes[slot.id],
                entryNames: [
                  for (final item in entries)
                    if (item.slot.id == slot.id)
                      item.entry.name.isEmpty
                          ? l10n.productUnknownName
                          : item.entry.name,
                ],
                totals: totals.forMeal(slot.id),
                onOpen: () => showMealSheet(
                  context,
                  day: day,
                  slot: slot,
                  onAdd: () => context.push(Routes.addFood(day, slot.id)),
                ),
                onAdd: () => context.push(Routes.addFood(day, slot.id)),
              ),
              if (!slotIdsWithEntries.contains(slot.id))
                RepeatMeal(slot: slot, day: day),
            ],
          ),
        ),
      if (entries.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.xl,
            Spacing.xl,
            Spacing.xl,
            0,
          ),
          child: Text(
            l10n.todayEmptyDay,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.xl, Spacing.l, 0),
        child: WaterCard(day: day),
      ),
      // Fasting is about now, not about the day shown.
      if (day == ref.watch(todayProvider))
        const Padding(
          padding: EdgeInsets.fromLTRB(Spacing.l, Spacing.l, Spacing.l, 0),
          child: FastingCard(),
        ),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.xl),
      children: [
        // The cards glide in one after the other when "Heute" first appears.
        for (final (index, child) in children.indexed)
          Entrance(key: child.key, index: index, child: child),
      ],
    );
  }
}

/// The day ring card: when today's food reaches the daily goal (it was
/// below before, same day), a success vibration and a little pop.
class _GoalCelebration extends StatefulWidget {
  const _GoalCelebration({
    required this.day,
    required this.isToday,
    required this.reached,
    required this.child,
  });

  final String day;
  final bool isToday;
  final bool reached;
  final Widget child;

  @override
  State<_GoalCelebration> createState() => _GoalCelebrationState();
}

class _GoalCelebrationState extends State<_GoalCelebration> {
  int _celebrations = 0;

  @override
  void didUpdateWidget(_GoalCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isToday &&
        widget.day == oldWidget.day &&
        widget.reached &&
        !oldWidget.reached) {
      _celebrations++;
      Haptics.success();
    }
  }

  @override
  Widget build(BuildContext context) =>
      Bump(count: _celebrations, amount: 0.025, child: widget.child);
}

/// A success vibration the first time [child] appears since the app started
/// (the streak milestone).
class _CelebrateOnce extends StatefulWidget {
  const _CelebrateOnce({required this.child});

  final Widget child;

  @override
  State<_CelebrateOnce> createState() => _CelebrateOnceState();
}

class _CelebrateOnceState extends State<_CelebrateOnce> {
  static bool _done = false;

  @override
  void initState() {
    super.initState();
    if (!_done) {
      _done = true;
      Haptics.success();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The day ring with the kcal in the middle, and the kcal bar below it.
///
/// On today the ring is green up to now and shows a "jetzt" dot that moves
/// on every minute; past days are green all day, future days not at all.
class _DaySummary extends ConsumerWidget {
  const _DaySummary({
    required this.day,
    required this.totals,
    required this.ringMeals,
    required this.goal,
  });

  final String day;
  final DayTotals totals;
  final List<RingMeal> ringMeals;
  final UserGoalRow? goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final clock = ref.watch(clockProvider);
    final goalKcal = goal?.kcal;
    final center = KcalCenter(totals: totals.all, goalKcal: goalKcal);
    final bar = KcalBar(
      totals: totals.all,
      mealKcal: [
        for (final meal in ringMeals)
          totals.forMeal(meal.slot.id)[Nutrient.kcal].value,
      ],
      goalKcal: goalKcal,
    );

    Widget ring(int? greenUntil, int? now) => DayRing(
      meals: ringMeals,
      greenUntil: greenUntil,
      now: now,
      center: center,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.of(context).dayRingLegend,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        if (day == today)
          MinuteTicker(
            now: clock.now,
            builder: (context, now) {
              final minute = minuteOfDay(now);
              return ring(minute, minute);
            },
          )
        else
          ring(day.compareTo(today) < 0 ? DayRing.dayEnd : null, null),
        const SizedBox(height: Spacing.s),
        bar,
      ],
    );
  }
}

/// "Alle Nährwerte" with sugars, salt and fibre of the day; opens the page
/// with every nutrient.
class _AllNutrientsRow extends StatelessWidget {
  const _AllNutrientsRow({required this.totals, required this.onTap});

  final NutrientTotals totals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final summary = [
      for (final nutrient in const [
        Nutrient.sugars,
        Nutrient.salt,
        Nutrient.fibre,
      ])
        nutrientTotalWithName(totals, nutrient, l10n),
    ].join(' · ');
    return Semantics(
      button: true,
      container: true,
      label: '${l10n.todayAllNutrients}: $summary',
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.m,
          Spacing.m,
          Spacing.m,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.todayAllNutrients,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: colors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.s),
            Icon(Icons.chevron_right_rounded, color: colors.inkMuted),
          ],
        ),
      ),
    );
  }
}
