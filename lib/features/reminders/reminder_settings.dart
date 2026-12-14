import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/settings_repository.dart';

/// What the user chose on the page "Erinnerungen" (Profile).
///
/// Nothing is sent anywhere: the app plans the notifications on the phone
/// itself (see reminder_plan.dart). Stored in the small settings store, so
/// "Alle Daten löschen" resets it.
@immutable
class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.meals = true,
    this.evening = true,
    this.weekly = true,
    this.goalReached = true,
    this.dayTips = true,
    this.eveningMinute = defaultEveningMinute,
    this.weeklyMinute = defaultWeeklyMinute,
    this.mealMinutes = const {},
  });

  /// "Abend-Erinnerung" at 21:00.
  static const defaultEveningMinute = 21 * 60;

  /// "Wochenrückblick" on Sundays at 19:00.
  static const defaultWeeklyMinute = 19 * 60;

  /// The main switch. Off until the user turns reminders on (and allows
  /// notifications); then all four kinds below start switched on.
  final bool enabled;

  /// "Mahlzeit vergessen?" – one reminder per meal that has a time.
  final bool meals;

  /// The daily evening reminder.
  final bool evening;

  /// The weekly review on Sunday.
  final bool weekly;

  /// "Ziel erreicht" (kcal or protein goal of the day).
  final bool goalReached;

  /// "Tipps zu deinem Tag": "Achte auf …" near the daily value of kcal,
  /// fat, sugar or salt, and "Kräftiger Start" after a big morning.
  final bool dayTips;

  /// Minutes after midnight (0–1439).
  final int eveningMinute;
  final int weeklyMinute;

  /// The reminder time of each meal the user changed, by meal id: minutes
  /// after midnight, or `null` = no reminder for this meal. Meals not in the
  /// map use [defaultMealReminderMinute].
  final Map<int, int?> mealMinutes;

  /// The reminder time of [slot] (minutes after midnight), `null` = none.
  int? mealMinute(MealSlot slot) => mealMinutes.containsKey(slot.id)
      ? mealMinutes[slot.id]
      : defaultMealReminderMinute(slot);

  ReminderSettings copyWith({
    bool? enabled,
    bool? meals,
    bool? evening,
    bool? weekly,
    bool? goalReached,
    bool? dayTips,
    int? eveningMinute,
    int? weeklyMinute,
    Map<int, int?>? mealMinutes,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    meals: meals ?? this.meals,
    evening: evening ?? this.evening,
    weekly: weekly ?? this.weekly,
    goalReached: goalReached ?? this.goalReached,
    dayTips: dayTips ?? this.dayTips,
    eveningMinute: eveningMinute ?? this.eveningMinute,
    weeklyMinute: weeklyMinute ?? this.weeklyMinute,
    mealMinutes: mealMinutes ?? this.mealMinutes,
  );

  @override
  bool operator ==(Object other) =>
      other is ReminderSettings &&
      other.enabled == enabled &&
      other.meals == meals &&
      other.evening == evening &&
      other.weekly == weekly &&
      other.goalReached == goalReached &&
      other.dayTips == dayTips &&
      other.eveningMinute == eveningMinute &&
      other.weeklyMinute == weeklyMinute &&
      mapEquals(other.mealMinutes, mealMinutes);

  @override
  int get hashCode => Object.hash(
    enabled,
    meals,
    evening,
    weekly,
    goalReached,
    dayTips,
    eveningMinute,
    weeklyMinute,
    Object.hashAllUnordered(
      mealMinutes.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

/// The reminder time a meal starts with: Frühstück 10:00, Mittagessen
/// 14:00, Abendessen 20:00. Snacks and meals the user added have none (the
/// user can set one).
int? defaultMealReminderMinute(MealSlot slot) => switch (slot.builtIn) {
  'breakfast' => 10 * 60,
  'lunch' => 14 * 60,
  'dinner' => 20 * 60,
  _ => null,
};

/// Loads and saves [ReminderSettings].
class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  static const _enabled = 'reminders_enabled';
  static const _meals = 'reminders_meals';
  static const _evening = 'reminders_evening';
  static const _weekly = 'reminders_weekly';
  static const _goalReached = 'reminders_goal_reached';
  static const _dayTips = 'reminders_day_tips';
  static const _eveningMinute = 'reminders_evening_minute';
  static const _weeklyMinute = 'reminders_weekly_minute';
  static const _mealMinutes = 'reminders_meal_minutes';

  @override
  Future<ReminderSettings> build() async {
    final prefs = ref.read(sharedPreferencesProvider);
    const defaults = ReminderSettings();
    return ReminderSettings(
      enabled: await prefs.getBool(_enabled) ?? defaults.enabled,
      meals: await prefs.getBool(_meals) ?? defaults.meals,
      evening: await prefs.getBool(_evening) ?? defaults.evening,
      weekly: await prefs.getBool(_weekly) ?? defaults.weekly,
      goalReached: await prefs.getBool(_goalReached) ?? defaults.goalReached,
      dayTips: await prefs.getBool(_dayTips) ?? defaults.dayTips,
      eveningMinute: _minuteOr(
        await prefs.getInt(_eveningMinute),
        defaults.eveningMinute,
      ),
      weeklyMinute: _minuteOr(
        await prefs.getInt(_weeklyMinute),
        defaults.weeklyMinute,
      ),
      mealMinutes: _decodeMealMinutes(await prefs.getString(_mealMinutes)),
    );
  }

  /// Changes the settings with [change] and stores the result.
  Future<void> change(
    ReminderSettings Function(ReminderSettings current) change,
  ) async {
    final current = state.value ?? await future;
    final next = change(current);
    state = AsyncData(next);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_enabled, next.enabled);
    await prefs.setBool(_meals, next.meals);
    await prefs.setBool(_evening, next.evening);
    await prefs.setBool(_weekly, next.weekly);
    await prefs.setBool(_goalReached, next.goalReached);
    await prefs.setBool(_dayTips, next.dayTips);
    await prefs.setInt(_eveningMinute, next.eveningMinute);
    await prefs.setInt(_weeklyMinute, next.weeklyMinute);
    await prefs.setString(_mealMinutes, _encodeMealMinutes(next.mealMinutes));
  }

  /// Turns reminders on with all four kinds switched on (the times the user
  /// set before stay).
  Future<void> enable() => change(
    (s) => s.copyWith(
      enabled: true,
      meals: true,
      evening: true,
      weekly: true,
      goalReached: true,
      dayTips: true,
    ),
  );

  /// Sets the reminder time of one meal (`null` = no reminder).
  Future<void> setMealMinute(int slotId, int? minute) => change(
    (s) => s.copyWith(mealMinutes: {...s.mealMinutes, slotId: minute}),
  );

  static int _minuteOr(int? minute, int fallback) =>
      minute != null && minute >= 0 && minute < 24 * 60 ? minute : fallback;

  /// `{"3": 600, "4": null}` – JSON keys are always text.
  static String _encodeMealMinutes(Map<int, int?> minutes) =>
      jsonEncode({for (final e in minutes.entries) '${e.key}': e.value});

  static Map<int, int?> _decodeMealMinutes(String? json) {
    if (json == null) return const {};
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, Object?>) return const {};
      return {
        for (final MapEntry(:key, :value) in decoded.entries)
          if (int.tryParse(key) case final id?)
            if (value == null)
              id: null
            else if (value is int && value >= 0 && value < 24 * 60)
              id: value,
      };
    } on FormatException {
      return const {};
    }
  }
}

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );

/// Whether the user closed the card "Erinnerungen einschalten?" on "Heute".
class ReminderCardDismissed extends AsyncNotifier<bool> {
  static const _key = 'reminder_card_dismissed';

  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> dismiss() async {
    state = const AsyncData(true);
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}

final reminderCardDismissedProvider =
    AsyncNotifierProvider<ReminderCardDismissed, bool>(
      ReminderCardDismissed.new,
    );
