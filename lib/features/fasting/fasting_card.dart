import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/pill_choices.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../goals/calculator.dart';
import '../goals/goals_repository.dart';
import '../reminders/notification_service.dart';
import 'fasting.dart';
import 'fasting_repository.dart';

/// The calm violet of the evening: the meal palette that is violet.
MealPalette _fastingPalette(AppColors colors) => colors.mealPalettes[2];

/// "Fasten" on "Heute" (only on today): start a fast after the last meal,
/// see the time left as a ring ("noch 5 h 12 min", "Ziel um 12:00"), move
/// the start ("Beginn 20:00") and end it. After the planned time it says
/// "Geschafft!" until the user ends it. The ⚙ opens the plan (16:8 …).
///
/// Before the very first fast a sheet says who should not fast.
class FastingCard extends ConsumerStatefulWidget {
  const FastingCard({super.key});

  @override
  ConsumerState<FastingCard> createState() => _FastingCardState();
}

class _FastingCardState extends ConsumerState<FastingCard> {
  /// Moves the countdown on every minute while a fast runs.
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick(bool running) {
    if (!running) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  String _time(BuildContext context, DateTime time) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(time),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  Future<void> _start(FastingPlan plan) async {
    final seen = ref.read(fastingHintSeenProvider).value ?? false;
    if (!seen) {
      final go = await showFastingHintSheet(context, canStart: true);
      if (go != true || !mounted) return;
      await ref.read(fastingHintSeenProvider.notifier).markSeen();
    }
    unawaited(HapticFeedback.mediumImpact());
    await ref.read(fastingRepositoryProvider).start(plan);
    // For "Fasten geschafft": iOS asks only the first time.
    try {
      await ref.read(notificationServiceProvider).requestPermission();
    } on Object catch (error) {
      if (!isPlatformError(error)) rethrow;
    }
  }

  Future<void> _end(FastingStatus status) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    unawaited(HapticFeedback.lightImpact());
    await ref.read(fastingRepositoryProvider).end();
    final time = formatFastingDuration(status.elapsed, l10n);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          status.isDone
              ? l10n.fastingEndedDone(time)
              : l10n.fastingEndedEarly(time),
        ),
      ),
    );
  }

  /// "Beginn heute 19:30", "Beginn gestern 19:30" – so a start is never
  /// taken for another day. Older starts (a fast left running) with date.
  String _startLabel(BuildContext context, DateTime start, DateTime now) {
    final l10n = AppLocalizations.of(context);
    final time = _time(context, start);
    final day = dayKeyOf(start);
    if (day == dayKeyOf(now)) return l10n.fastingStartToday(time);
    if (day == dayKeyOf(DateTime(now.year, now.month, now.day - 1))) {
      return l10n.fastingStartYesterday(time);
    }
    final date = MaterialLocalizations.of(context).formatShortMonthDay(start);
    return l10n.fastingStartedAt('$date $time');
  }

  Future<void> _changeStart(FastingSession fast) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(fast.startedAt),
      helpText: l10n.fastingChangeStart,
    );
    if (picked == null || !mounted) return;
    final now = ref.read(clockProvider).now();
    await ref
        .read(fastingRepositoryProvider)
        .changeStart(
          startTimeFor(hour: picked.hour, minute: picked.minute, now: now),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final palette = _fastingPalette(colors);
    final fast = ref.watch(activeFastProvider).value;
    final age = ref.watch(goalProvider).value?.age;
    final minor = ref.watch(minorSettingProvider).value;
    if (minor != false || (age != null && isMinor(age))) {
      _tick(false);
      return const SizedBox.shrink();
    }
    final plan = ref.watch(fastingPlanProvider).value ?? defaultFastingPlan;
    _tick(fast != null);
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);

    final header = Row(
      children: [
        IconSquare(
          icon: Icons.bedtime_rounded,
          background: palette.background,
          foreground: palette.icon,
          gradient: context.appSurfaces.mealIcon(palette),
        ),
        const SizedBox(width: Spacing.m),
        Expanded(
          child: Text(
            l10n.fastingTitle(
              fast == null ? plan.label : fastingLabel(fast.fastHours),
            ),
            style: theme.textTheme.titleSmall,
          ),
        ),
        RoundIconButton(
          icon: Icons.tune_rounded,
          tooltip: l10n.fastingSettingsTitle,
          iconSize: 20,
          background: colors.surfaceAlt,
          foreground: colors.inkMuted,
          onPressed: () => showFastingSettingsSheet(context),
        ),
      ],
    );

    if (fast == null) {
      return AppCard(
        tone: CardTone.fasting,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: Spacing.s),
            Text(l10n.fastingIdleHint, style: muted),
            const SizedBox(height: Spacing.m),
            TonalButton(
              label: l10n.fastingStart,
              icon: Icons.play_arrow_rounded,
              onPressed: () => unawaited(_start(plan)),
            ),
          ],
        ),
      );
    }

    final now = ref.watch(clockProvider).now();
    final status = fastingStatus(
      startedAt: fast.startedAt,
      fastHours: fast.fastHours,
      now: now,
    );
    final endTime = _time(context, status.endsAt);
    final planned = !status.hasStarted;
    final headline = planned
        ? l10n.fastingPlannedHeadline(_time(context, fast.startedAt))
        : status.isDone
        ? l10n.fastingDone
        : l10n.fastingRemaining(
            formatFastingDuration(status.remaining, l10n, roundUp: true),
          );
    final elapsed = planned
        ? l10n.fastingPlannedIn(
            formatFastingDuration(status.untilStart, l10n, roundUp: true),
          )
        : l10n.fastingElapsed(formatFastingDuration(status.elapsed, l10n));
    final goal = status.isDone
        ? l10n.fastingDoneSince(endTime)
        : dayKeyOf(status.endsAt) == dayKeyOf(now)
        ? l10n.fastingGoalAt(endTime)
        : l10n.fastingGoalTomorrowAt(endTime);

    return AppCard(
      tone: CardTone.fasting,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: Spacing.m),
          Semantics(
            label: '$headline. $elapsed. $goal',
            excludeSemantics: true,
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 60,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: status.progress,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        color: context.appSurfaces.accentOf(palette),
                        backgroundColor: colors.track,
                      ),
                      Icon(
                        status.isDone
                            ? Icons.check_rounded
                            : Icons.bedtime_rounded,
                        color: context.appSurfaces.accentOf(palette),
                        size: 24,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.l),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        style: theme.textTheme.titleMedium!.copyWith(
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(elapsed, style: muted),
                      Text(goal, style: muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.m),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  hint: l10n.fastingChangeStart,
                  child: TextButton.icon(
                    onPressed: () => unawaited(_changeStart(fast)),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: Text(_startLabel(context, fast.startedAt, now)),
                  ),
                ),
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                // Before a planned start there is nothing to end yet.
                child: planned
                    ? TonalButton(
                        label: l10n.actionCancel,
                        onPressed: () => unawaited(
                          ref.read(fastingRepositoryProvider).cancel(),
                        ),
                      )
                    : TonalButton(
                        label: l10n.fastingEnd,
                        onPressed: () => unawaited(_end(status)),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Who should not fast. With [canStart] (before the first fast) it ends
/// with "Abbrechen" and "Verstanden, starten" and returns true for the
/// latter; from the settings it only informs.
Future<bool?> showFastingHintSheet(
  BuildContext context, {
  required bool canStart,
}) => showModalBottomSheet<bool>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _FastingHintSheet(canStart: canStart),
);

class _FastingHintSheet extends StatelessWidget {
  const _FastingHintSheet({required this.canStart});

  final bool canStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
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
                l10n.fastingHintTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Spacing.m),
            Text(l10n.fastingHintIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Spacing.s),
            for (final item in l10n.fastingHintItems.split('\n'))
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: theme.textTheme.bodyMedium),
                    Expanded(
                      child: Text(item, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Spacing.s),
            Text(l10n.fastingHintDoctor, style: theme.textTheme.bodyMedium),
            if (canStart) ...[
              const SizedBox(height: Spacing.xl),
              CtaButton(
                label: l10n.fastingHintConfirm,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: Spacing.s),
              TonalButton(
                label: l10n.actionCancel,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The plan (14:10 … 20:4) for the next fast – and the running one.
Future<void> showFastingSettingsSheet(BuildContext context) =>
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _FastingSettingsSheet(),
    );

class _FastingSettingsSheet extends ConsumerWidget {
  const _FastingSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fast = ref.watch(activeFastProvider).value;
    final plan =
        FastingPlan.ofHours(fast?.fastHours) ??
        ref.watch(fastingPlanProvider).value ??
        defaultFastingPlan;

    Future<void> choose(FastingPlan plan) async {
      unawaited(HapticFeedback.selectionClick());
      await ref.read(fastingPlanProvider.notifier).set(plan);
      await ref.read(fastingRepositoryProvider).changePlan(plan);
    }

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
                l10n.fastingSettingsTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Spacing.l),
            Text(l10n.fastingPlanLabel, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.s),
            PillChoices<FastingPlan>(
              choices: [
                for (final plan in FastingPlan.values)
                  PillChoice(plan.label, plan),
              ],
              selected: plan,
              onSelected: (plan) => unawaited(choose(plan)),
            ),
            const SizedBox(height: Spacing.s),
            Text(
              l10n.fastingPlanText(plan.fastHours, plan.eatHours),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: Spacing.xs),
            Text(l10n.fastingPlanHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.s),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () =>
                    unawaited(showFastingHintSheet(context, canStart: false)),
                child: Text(l10n.fastingWhoNot),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
