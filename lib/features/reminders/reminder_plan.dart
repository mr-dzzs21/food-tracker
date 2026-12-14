import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/diary_repository.dart';
import '../products/nutrients.dart';
import 'reminder_settings.dart';

// Which notifications the phone should show in the next days – pure Dart,
// so every rule is covered by unit tests (test/features/reminders/).
//
// The app plans one-shot notifications for a rolling window (today and the
// next 6 days) and plans again whenever something changes: app start, back
// in the foreground, every diary change and every settings change. So a
// meal reminder disappears as soon as that meal has an entry, and a phone
// that was not opened for a week simply gets no more reminders.

/// The kinds of notifications the app shows.
enum NotificationKind {
  /// "Frühstück schon eingetragen?" – a meal without entries.
  meal,

  /// "Alles eingetragen?" – every evening.
  evening,

  /// "Dein Wochenrückblick" – Sunday evening.
  weekly,

  /// The kcal goal of the day was reached (shown at once, not planned).
  goalKcal,

  /// The protein goal of the day was reached (shown at once, not planned).
  goalProtein,

  /// "Fast am Kalorienziel": 90 % of the kcal goal (shown at once).
  limitKcal,

  /// "Achte auf dein Fett": 90 % of the fat goal (shown at once).
  limitFat,

  /// "Achte auf deinen Zucker": 90 % of the EU reference (shown at once).
  limitSugars,

  /// "Achte auf dein Salz": 90 % of the EU reference (shown at once).
  limitSalt,

  /// "Kräftiger Start in den Tag": before lunch after a big morning.
  bigMorning,

  /// "Fasten geschafft": the planned fasting time is over (planned by
  /// `FastingAlerts`, always with [fastingNotificationId]).
  fastingDone;

  /// Android groups notifications in channels the user can switch off
  /// separately: reminders, goals and fasting.
  String get channelId => switch (this) {
    meal || evening || weekly => 'reminders',
    goalKcal || goalProtein => 'goals',
    limitKcal || limitFat || limitSugars || limitSalt || bigMorning => 'tips',
    fastingDone => 'fasting',
  };
}

/// The one id of "Fasten geschafft" (only one fast runs at a time). Above
/// every id of [notificationId] (at most 9 999 999), so planning the
/// reminders never takes it for one of its own.
const fastingNotificationId = 10000001;

/// Today and the next 6 days.
const reminderWindowDays = 7;

/// iOS keeps at most 64 pending notifications of an app (the newest win).
/// The app stays far below that; the soonest ones are kept.
const maxPlannedNotifications = 40;

/// One notification, either planned for [time] or shown at once (`null`).
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.payload,
    required this.channelName,
    required this.channelDescription,
    this.time,
  });

  /// Stable for the same day and kind (see [notificationId]), so planning
  /// again replaces a notification instead of adding a second one.
  final int id;
  final NotificationKind kind;
  final String title;
  final String body;

  /// Where a tap leads (see [notificationTarget]).
  final String payload;

  /// The name of the Android channel (shown in the system settings).
  final String channelName;
  final String channelDescription;

  /// When it should appear, in the phone's time zone.
  final tz.TZDateTime? time;

  @override
  bool operator ==(Object other) =>
      other is AppNotification &&
      other.id == id &&
      other.kind == kind &&
      other.title == title &&
      other.body == body &&
      other.payload == payload &&
      other.channelName == channelName &&
      other.channelDescription == channelDescription &&
      other.time == time;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    title,
    body,
    payload,
    channelName,
    channelDescription,
    time,
  );

  @override
  String toString() => 'AppNotification($id, ${kind.name}, $time, "$title")';
}

// -----------------------------------------------------------------------------
// Ids and payloads

/// A notification id that stays the same for the same [day] and kind:
/// `days since 2000 (last 4 digits) × 1000 + code`. Codes: 1 evening,
/// 2 weekly, 3 kcal goal, 4 protein goal, 5–8 "Achte auf …" (kcal, fat,
/// sugars, salt), 9 "Kräftiger Start", 100–999 one meal ([mealSlotId]).
/// Fits easily into the 32-bit ids Android needs.
int notificationId(NotificationKind kind, String day, {int? mealSlotId}) {
  final date = parseDayKey(day);
  final ordinal = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(2000)).inDays;
  final code = switch (kind) {
    NotificationKind.evening => 1,
    NotificationKind.weekly => 2,
    NotificationKind.goalKcal => 3,
    NotificationKind.goalProtein => 4,
    NotificationKind.limitKcal => 5,
    NotificationKind.limitFat => 6,
    NotificationKind.limitSugars => 7,
    NotificationKind.limitSalt => 8,
    NotificationKind.bigMorning => 9,
    // Meal ids only grow; two meals would only share a code 900 ids apart.
    NotificationKind.meal => 100 + (mealSlotId ?? 0) % 900,
    NotificationKind.fastingDone => throw ArgumentError.value(
      kind,
      'kind',
      'has the fixed id fastingNotificationId',
    ),
  };
  return (ordinal % 10000) * 1000 + code;
}

/// Payloads: where a tap on a notification leads.
abstract final class NotificationPayload {
  static const today = 'today';
  static const stats = 'stats';

  /// The add-food page of meal [slotId] (on today).
  static String meal(int slotId) => 'meal:$slotId';
}

/// The address a tap on a notification with [payload] opens: a meal
/// reminder → "add food" for that meal on [today], the weekly review → the
/// statistics, everything else → "Heute". A meal that no longer exists or is
/// hidden ([visibleSlotIds]) also leads to "Heute".
String notificationTarget(
  String? payload, {
  required String today,
  required Set<int> visibleSlotIds,
}) {
  if (payload == NotificationPayload.stats) return Routes.stats;
  if (payload != null && payload.startsWith('meal:')) {
    final slotId = int.tryParse(payload.substring('meal:'.length));
    if (slotId != null && visibleSlotIds.contains(slotId)) {
      return Routes.addFood(today, slotId);
    }
  }
  return Routes.today;
}

// -----------------------------------------------------------------------------
// Planning

/// The notifications to plan from [now] on (only times after [now]),
/// soonest first, at most [maxCount].
///
/// - Meal reminders: every visible meal with a reminder time, on each day of
///   the window – but not on a day that already has an entry for that meal
///   ([loggedSlotsByDay]: day key → meal ids with entries).
/// - Evening reminder: every day at its time.
/// - Weekly review: the next Sunday at its time.
///
/// Times are wall-clock times in [now]'s time zone: 10:00 stays 10:00 when
/// the clocks change for daylight saving time.
List<AppNotification> planReminders({
  required ReminderSettings settings,
  required tz.TZDateTime now,
  required List<MealSlot> slots,
  required Map<String, Set<int>> loggedSlotsByDay,
  required AppLocalizations l10n,
  int maxCount = maxPlannedNotifications,
}) {
  if (!settings.enabled) return const [];
  final location = now.location;
  final plan = <AppNotification>[];

  for (var offset = 0; offset <= reminderWindowDays; offset++) {
    // Calendar arithmetic, so a 23- or 25-hour day never skips a date.
    final date = DateTime(now.year, now.month, now.day + offset);
    final day = dayKeyOf(date);
    tz.TZDateTime at(int minute) => tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
      minute ~/ 60,
      minute % 60,
    );
    bool upcoming(tz.TZDateTime time) => time.isAfter(now);
    // The window is today + 6 days; the extra 8th day only exists so the
    // weekly review on a Sunday evening that is already over can move to
    // next Sunday.
    final inWindow = offset < reminderWindowDays;

    if (inWindow && settings.meals) {
      final logged = loggedSlotsByDay[day] ?? const <int>{};
      for (final slot in slots) {
        final minute = settings.mealMinute(slot);
        if (slot.isHidden || minute == null || logged.contains(slot.id)) {
          continue;
        }
        final time = at(minute);
        if (!upcoming(time)) continue;
        final meal = mealSlotName(slot, l10n);
        plan.add(
          AppNotification(
            id: notificationId(NotificationKind.meal, day, mealSlotId: slot.id),
            kind: NotificationKind.meal,
            title: l10n.notificationMealTitle(meal),
            body: l10n.notificationMealBody(mealSlotTextKey(slot), meal),
            payload: NotificationPayload.meal(slot.id),
            channelName: l10n.notificationChannelReminders,
            channelDescription: l10n.notificationChannelRemindersText,
            time: time,
          ),
        );
      }
    }

    if (inWindow && settings.evening) {
      final time = at(settings.eveningMinute);
      if (upcoming(time)) {
        plan.add(
          AppNotification(
            id: notificationId(NotificationKind.evening, day),
            kind: NotificationKind.evening,
            title: l10n.notificationEveningTitle,
            body: l10n.notificationEveningBody,
            payload: NotificationPayload.today,
            channelName: l10n.notificationChannelReminders,
            channelDescription: l10n.notificationChannelRemindersText,
            time: time,
          ),
        );
      }
    }

    if (settings.weekly && date.weekday == DateTime.sunday) {
      final time = at(settings.weeklyMinute);
      final alreadyPlanned = plan.any((n) => n.kind == NotificationKind.weekly);
      if (upcoming(time) && !alreadyPlanned) {
        plan.add(
          AppNotification(
            id: notificationId(NotificationKind.weekly, day),
            kind: NotificationKind.weekly,
            title: l10n.notificationWeeklyTitle,
            body: l10n.notificationWeeklyBody,
            payload: NotificationPayload.stats,
            channelName: l10n.notificationChannelReminders,
            channelDescription: l10n.notificationChannelRemindersText,
            time: time,
          ),
        );
      }
    }
  }

  plan.sort((a, b) {
    final byTime = a.time!.compareTo(b.time!);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return plan.length > maxCount ? plan.sublist(0, maxCount) : plan;
}

/// Day key → ids of the meals that have entries on that day.
Map<String, Set<int>> loggedSlotsByDay(Iterable<DiaryEntry> entries) {
  final result = <String, Set<int>>{};
  for (final entry in entries) {
    result.putIfAbsent(entry.day, () => {}).add(entry.mealSlotId);
  }
  return result;
}

/// The wall-clock time of [local] (the phone's local time, as the app's
/// clock gives it) as a time in [location].
tz.TZDateTime wallClockIn(tz.Location location, DateTime local) =>
    tz.TZDateTime(
      location,
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );

// -----------------------------------------------------------------------------
// Goal reached

/// Whether a total went from below [goal] to [goal] or more – only then
/// "Ziel erreicht" is shown (never for a goal that was lowered, and never
/// without a real goal).
bool goalJustReached({
  required double before,
  required double after,
  required double? goal,
}) => goal != null && goal > 0 && before < goal && after >= goal;

/// The "Ziel erreicht" notification for [kind] (goalKcal or goalProtein) on
/// [day].
AppNotification goalReachedNotification(
  NotificationKind kind,
  String day,
  AppLocalizations l10n,
) {
  assert(
    kind == NotificationKind.goalKcal || kind == NotificationKind.goalProtein,
    'only for goals',
  );
  final kcal = kind == NotificationKind.goalKcal;
  return AppNotification(
    id: notificationId(kind, day),
    kind: kind,
    title: kcal
        ? l10n.notificationGoalKcalTitle
        : l10n.notificationGoalProteinTitle,
    body: kcal
        ? l10n.notificationGoalKcalBody
        : l10n.notificationGoalProteinBody,
    payload: NotificationPayload.today,
    channelName: l10n.notificationChannelGoals,
    channelDescription: l10n.notificationChannelGoalsText,
  );
}

// -----------------------------------------------------------------------------
// Tips for the day

/// Share of a daily value from which "Achte auf …" is shown.
const limitTipShare = 0.9;

/// Share of the kcal goal eaten before lunch that counts as a big morning.
const bigMorningShare = 0.4;

/// "Kräftiger Start" comes this long before the lunch reminder …
const bigMorningLead = Duration(minutes: 30);

/// … or at 12:00 when lunch has no reminder time.
const bigMorningFallbackMinute = 12 * 60;

/// Whether a total went from below 90 % of [limit] to 90 % or more – then
/// "Achte auf …" is due (once per day, see `Reminders`).
bool limitJustNear({
  required double before,
  required double after,
  required double? limit,
}) =>
    limit != null &&
    limit > 0 &&
    before < limit * limitTipShare &&
    after >= limit * limitTipShare;

/// "Achte auf …" for [kind] (limitKcal, limitFat, limitSugars or limitSalt)
/// on [day]: how much is left until [limit], or that it is reached.
AppNotification limitNotification(
  NotificationKind kind,
  String day, {
  required double total,
  required double limit,
  required AppLocalizations l10n,
}) {
  final locale = l10n.localeName;
  final left = limit - total;
  final reached = left <= 0;
  String grams(double value) => kind == NotificationKind.limitSalt
      ? formatSalt(value, locale)
      : formatGrams(value, locale);
  final (title, body) = switch (kind) {
    NotificationKind.limitKcal => (
      l10n.notificationLimitKcalTitle,
      l10n.notificationLimitKcalBody(formatKcal(left < 0 ? 0 : left, locale)),
    ),
    NotificationKind.limitFat => (
      l10n.notificationLimitFatTitle,
      reached
          ? l10n.notificationLimitFatReached(grams(limit))
          : l10n.notificationLimitFatLeft(grams(left), grams(limit)),
    ),
    NotificationKind.limitSugars => (
      l10n.notificationLimitSugarsTitle,
      reached
          ? l10n.notificationLimitSugarsReached(grams(limit))
          : l10n.notificationLimitSugarsLeft(grams(left), grams(limit)),
    ),
    NotificationKind.limitSalt => (
      l10n.notificationLimitSaltTitle,
      reached
          ? l10n.notificationLimitSaltReached(grams(limit))
          : l10n.notificationLimitSaltLeft(grams(left), grams(limit)),
    ),
    _ => throw ArgumentError.value(kind, 'kind', 'is no limit tip'),
  };
  return AppNotification(
    id: notificationId(kind, day),
    kind: kind,
    title: title,
    body: body,
    payload: NotificationPayload.today,
    channelName: l10n.notificationChannelTips,
    channelDescription: l10n.notificationChannelTipsText,
  );
}

/// "Kräftiger Start in den Tag" for today, or `null`:
///
/// - only with an own kcal goal ([kcalGoal]) and not while gaining weight
///   ([gaining]),
/// - only while lunch (the built-in meal) has no entry today,
/// - when the meals before lunch ([todayEntries] of meals with a lower
///   position) have at least 40 % of the goal,
/// - planned 30 minutes before the lunch reminder (12:00 without one), and
///   only while that time is still ahead.
///
/// It names the target weight ([targetWeightKg]) while losing weight
/// ([losing]); otherwise it encourages to stick with the goal.
AppNotification? planMorningTip({
  required ReminderSettings settings,
  required tz.TZDateTime now,
  required List<MealSlot> slots,
  required List<DiaryEntry> todayEntries,
  required double? kcalGoal,
  required bool gaining,
  required bool losing,
  required double? targetWeightKg,
  required AppLocalizations l10n,
}) {
  if (!settings.enabled || !settings.dayTips) return null;
  if (kcalGoal == null || kcalGoal <= 0 || gaining) return null;
  final lunch = slots.where((s) => s.builtIn == 'lunch' && !s.isHidden);
  if (lunch.isEmpty) return null;
  final lunchSlot = lunch.first;
  if (todayEntries.any((e) => e.mealSlotId == lunchSlot.id)) return null;
  final before = {
    for (final slot in slots)
      if (slot.position < lunchSlot.position) slot.id,
  };
  final eaten = todayEntries
      .where((e) => before.contains(e.mealSlotId))
      .fold<double>(0, (sum, e) => sum + (e.nutrients.kcal ?? 0));
  if (eaten < kcalGoal * bigMorningShare) return null;
  final minute = settings.mealMinute(lunchSlot);
  final at = minute == null
      ? tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day,
        ).add(const Duration(minutes: bigMorningFallbackMinute))
      : tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day,
        ).add(Duration(minutes: minute) - bigMorningLead);
  if (!at.isAfter(now)) return null;
  final locale = l10n.localeName;
  final left = kcalGoal - eaten;
  final first = left > 0
      ? l10n.notificationBigMorningBody(
          formatKcal(eaten, locale),
          formatKcal(left, locale),
        )
      : l10n.notificationBigMorningAllEaten(formatKcal(eaten, locale));
  final second = losing && targetWeightKg != null
      ? l10n.notificationBigMorningWeight(formatKg(targetWeightKg, locale))
      : l10n.notificationBigMorningKeepGoing;
  return AppNotification(
    id: notificationId(NotificationKind.bigMorning, dayKeyOf(now)),
    kind: NotificationKind.bigMorning,
    title: l10n.notificationBigMorningTitle,
    body: '$first $second',
    payload: NotificationPayload.today,
    channelName: l10n.notificationChannelTips,
    channelDescription: l10n.notificationChannelTipsText,
    time: at,
  );
}
