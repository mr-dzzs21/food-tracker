import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/status_view.dart';
import '../../core/widgets/switch_row.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../diary/diary_repository.dart';
import '../goals/goals_repository.dart';
import 'enable_reminders.dart';
import 'notification_service.dart';
import 'reminder_settings.dart';

/// Profile → "Erinnerungen": the main switch, one switch per kind and the
/// times (per meal, evening, weekly review).
class RemindersPage extends ConsumerStatefulWidget {
  const RemindersPage({super.key});

  @override
  ConsumerState<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends ConsumerState<RemindersPage> {
  late final AppLifecycleListener _lifecycle;

  /// Whether the system allows notifications (`null` while asking). Asked
  /// again when the user comes back from the system settings.
  bool? _permission;

  @override
  void initState() {
    super.initState();
    unawaited(_checkPermission());
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_checkPermission()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _checkPermission() async {
    bool allowed;
    try {
      allowed = await ref.read(notificationServiceProvider).hasPermission();
    } on Object catch (error) {
      if (!isPlatformError(error)) rethrow;
      allowed = false;
    }
    if (mounted) setState(() => _permission = allowed);
  }

  Future<void> _setEnabled(bool on) async {
    if (on) {
      await turnOnReminders(context, ref);
      await _checkPermission();
    } else {
      await ref
          .read(reminderSettingsProvider.notifier)
          .change((s) => s.copyWith(enabled: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(reminderSettingsProvider);
    final slots = ref.watch(mealSlotsProvider);
    return Scaffold(
      appBar: PageHeader(title: l10n.remindersTitle),
      body: switch ((settings, slots)) {
        (AsyncData(value: final settings), AsyncData(value: final slots)) =>
          _RemindersList(
            settings: settings,
            slots: [
              for (final slot in slots)
                if (!slot.isHidden) slot,
            ],
            permissionMissing: settings.enabled && _permission == false,
            onEnabledChanged: _setEnabled,
          ),
        (AsyncError(), _) || (_, AsyncError()) => StatusView(
          icon: Icons.error_outline_rounded,
          title: l10n.errorGeneric,
          actionLabel: l10n.actionRetry,
          onAction: () => ref
            ..invalidate(reminderSettingsProvider)
            ..invalidate(mealSlotsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _RemindersList extends ConsumerWidget {
  const _RemindersList({
    required this.settings,
    required this.slots,
    required this.permissionMissing,
    required this.onEnabledChanged,
  });

  final ReminderSettings settings;

  /// The visible meals, in order.
  final List<MealSlot> slots;
  final bool permissionMissing;
  final ValueChanged<bool> onEnabledChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(reminderSettingsProvider.notifier);
    final hasGoal = ref.watch(goalProvider).value != null;
    final settings = this.settings;

    Future<void> pickTime(int initial, ValueChanged<int> onPicked) async {
      final minute = await _pickMinute(context, initial);
      if (minute != null) onPicked(minute);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.xl),
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
          child: SwitchRow(
            title: l10n.remindersMasterTitle,
            subtitle: l10n.remindersMasterText,
            value: settings.enabled,
            onChanged: onEnabledChanged,
          ),
        ),
        if (permissionMissing) ...[
          const SizedBox(height: Spacing.m),
          const _PermissionNote(),
        ],
        if (settings.enabled) ...[
          const SizedBox(height: Spacing.m),
          _KindCard(
            title: l10n.remindersMealsTitle,
            subtitle: l10n.remindersMealsText,
            value: settings.meals,
            onChanged: (on) => notifier.change((s) => s.copyWith(meals: on)),
            children: [
              for (final slot in slots)
                _MealReminderRow(slot: slot, minute: settings.mealMinute(slot)),
            ],
          ),
          const SizedBox(height: Spacing.m),
          _KindCard(
            title: l10n.remindersEveningTitle,
            subtitle: l10n.remindersEveningText,
            value: settings.evening,
            onChanged: (on) => notifier.change((s) => s.copyWith(evening: on)),
            children: [
              _TimeRow(
                minute: settings.eveningMinute,
                onTap: () => pickTime(
                  settings.eveningMinute,
                  (m) => notifier.change((s) => s.copyWith(eveningMinute: m)),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.m),
          _KindCard(
            title: l10n.remindersWeeklyTitle,
            subtitle: l10n.remindersWeeklyText,
            value: settings.weekly,
            onChanged: (on) => notifier.change((s) => s.copyWith(weekly: on)),
            children: [
              _TimeRow(
                minute: settings.weeklyMinute,
                onTap: () => pickTime(
                  settings.weeklyMinute,
                  (m) => notifier.change((s) => s.copyWith(weeklyMinute: m)),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.m),
          _KindCard(
            title: l10n.remindersGoalTitle,
            subtitle: hasGoal
                ? l10n.remindersGoalText
                : '${l10n.remindersGoalText} ${l10n.remindersGoalNeedsGoal}',
            value: settings.goalReached,
            onChanged: (on) =>
                notifier.change((s) => s.copyWith(goalReached: on)),
            children: const [],
          ),
          const SizedBox(height: Spacing.m),
          _KindCard(
            title: l10n.remindersTipsTitle,
            subtitle: l10n.remindersTipsText,
            value: settings.dayTips,
            onChanged: (on) => notifier.change((s) => s.copyWith(dayTips: on)),
            children: const [],
          ),
        ],
      ],
    );
  }
}

/// A white card with the switch of one kind and, while it is on, its
/// [children] (times).
class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.children,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchRow(
            title: title,
            subtitle: subtitle,
            value: value,
            onChanged: onChanged,
          ),
          if (value)
            for (final child in children) ...[
              Divider(
                height: 1,
                indent: Spacing.l,
                endIndent: Spacing.l,
                color: context.appColors.border,
              ),
              child,
            ],
        ],
      ),
    );
  }
}

/// "Uhrzeit · 21:00 ›" – opens the time picker.
class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.minute, required this.onTap});

  final int minute;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return CardRow(
      title: l10n.remindersTime,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatMinuteOfDay(context, minute),
            style: theme.textTheme.bodyLarge!.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.appColors.inkMuted),
        ],
      ),
    );
  }
}

/// One meal: name, "um 10:00" or "Keine Erinnerung", and a switch.
/// Tapping the row (or switching on) opens the time picker.
class _MealReminderRow extends ConsumerWidget {
  const _MealReminderRow({required this.slot, required this.minute});

  final MealSlot slot;

  /// The reminder time, `null` = none.
  final int? minute;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final initial =
        minute ??
        defaultMealReminderMinute(slot) ??
        slot.startMinute ??
        12 * 60;
    final picked = await _pickMinute(context, initial);
    if (picked == null) return;
    await ref
        .read(reminderSettingsProvider.notifier)
        .setMealMinute(slot.id, picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = mealSlotName(slot, l10n);
    final minute = this.minute;
    return CardRow(
      title: name,
      subtitle: minute == null
          ? l10n.remindersMealOff
          : l10n.remindersMealAt(formatMinuteOfDay(context, minute)),
      onTap: () => _pick(context, ref),
      trailing: Semantics(
        label: l10n.remindersMealSwitch(name),
        child: Switch.adaptive(
          value: minute != null,
          onChanged: (on) => on
              ? _pick(context, ref)
              : ref
                    .read(reminderSettingsProvider.notifier)
                    .setMealMinute(slot.id, null),
        ),
      ),
    );
  }
}

/// "Mitteilungen sind aus" while reminders are on but the system does not
/// allow them (switched off in the system settings).
class _PermissionNote extends ConsumerWidget {
  const _PermissionNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    return AppCard(
      color: colors.surfaceAlt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.remindersDeniedTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: Spacing.xs),
          Text(notificationsDeniedText(l10n), style: theme.textTheme.bodySmall),
          const SizedBox(height: Spacing.m),
          TonalButton(
            icon: Icons.settings_rounded,
            label: l10n.remindersOpenSettings,
            onPressed: () async {
              try {
                await ref.read(notificationServiceProvider).openSettings();
              } on Object catch (error) {
                if (!isPlatformError(error)) rethrow;
              }
            },
          ),
        ],
      ),
    );
  }
}

/// The system time picker; the chosen time in minutes after midnight.
Future<int?> _pickMinute(BuildContext context, int initial) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}

/// "10:00" (or "10:00 AM"), in the format of the device (12/24 h).
String formatMinuteOfDay(BuildContext context, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
