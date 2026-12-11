import 'dart:async';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show basicLocaleListResolution;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/diary_repository.dart';
import '../goals/goals_repository.dart';
import '../products/nutrients.dart';
import 'notification_service.dart';
import 'reminder_plan.dart';
import 'reminder_settings.dart';

/// The diary entries of the reminder window (today and the next 6 days):
/// which meals already have entries, and today's totals for "Ziel erreicht".
final reminderWindowEntriesProvider = StreamProvider<List<DiaryEntry>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(diaryRepositoryProvider)
      .watchEntriesBetween(today, addDays(today, reminderWindowDays - 1));
});

/// Keeps the planned notifications in step with the diary and the settings,
/// shows "Ziel erreicht" and opens the right page when a notification is
/// tapped. Started once by `FoodTrackerApp` after the first frame.
final remindersProvider = Provider<Reminders>((ref) {
  final reminders = Reminders(ref);
  void plan(Object? _, Object? _) => reminders.requestSync();
  ref
    ..listen(reminderSettingsProvider, plan)
    ..listen(mealSlotsProvider, plan)
    ..listen(localeProvider, plan)
    ..listen(reminderWindowEntriesProvider, (_, _) {
      reminders.checkGoals();
      reminders.requestSync();
    })
    ..listen(goalProvider, (_, _) => reminders.checkGoals())
    ..onDispose(reminders.dispose);
  return reminders;
});

/// See [remindersProvider].
class Reminders {
  Reminders(this._ref);

  final Ref _ref;

  StreamSubscription<String?>? _taps;
  bool _started = false;
  bool _disposed = false;

  /// The planning that runs now, and whether something changed meanwhile.
  Future<void>? _running;
  bool _again = false;

  /// What this app instance planned, so unchanged notifications are not
  /// handed to the system again on every diary change.
  final _scheduled = <int, AppNotification>{};

  /// Today's totals at the last diary change (for "Ziel erreicht").
  _DayProgress? _baseline;

  NotificationService get _service => _ref.read(notificationServiceProvider);

  /// Listens for taps, opens the page of the notification that started the
  /// app (if one did) and plans the notifications.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _taps = _service.taps.listen((payload) => unawaited(open(payload)));
    try {
      final payload = await _service.launchPayload();
      if (payload != null) await open(payload);
    } on Object catch (error, stack) {
      _report(error, stack);
    }
    checkGoals();
    requestSync();
  }

  void dispose() {
    _disposed = true;
    unawaited(_taps?.cancel());
  }

  /// Waits until the current planning is done (for tests).
  Future<void> get idle async {
    for (var running = _running; running != null; running = _running) {
      await running;
    }
  }

  /// Plans again (soon). Several requests while planning run once more at
  /// the end, never in parallel.
  void requestSync() {
    if (!_started || _disposed) return;
    if (_running != null) {
      _again = true;
      return;
    }
    _running = _syncLoop();
  }

  Future<void> _syncLoop() async {
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again && !_disposed);
    } finally {
      _running = null;
    }
  }

  Future<void> _syncOnce() async {
    final settings = _ref.read(reminderSettingsProvider).value;
    final slots = _ref.read(mealSlotsProvider).value;
    final entries = _ref.read(reminderWindowEntriesProvider).value;
    // Not loaded yet: the listener calls again when it is.
    if (settings == null || slots == null || entries == null) return;
    final service = _service;
    try {
      var plan = const <AppNotification>[];
      if (settings.enabled) {
        final location = await service.localLocation();
        if (_disposed) return;
        plan = planReminders(
          settings: settings,
          now: wallClockIn(location, _ref.read(clockProvider).now()),
          slots: slots,
          loggedSlotsByDay: loggedSlotsByDay(entries),
          l10n: _l10n(),
        );
      }
      final pending = await service.pendingIds();
      final wanted = {for (final n in plan) n.id: n};
      for (final id in pending) {
        // "Fasten geschafft" belongs to FastingAlerts.
        if (wanted.containsKey(id) || id == fastingNotificationId) continue;
        await service.cancel(id);
        _scheduled.remove(id);
      }
      for (final notification in plan) {
        final unchanged =
            pending.contains(notification.id) &&
            _scheduled[notification.id] == notification;
        if (unchanged) continue;
        await service.schedule(notification);
        _scheduled[notification.id] = notification;
      }
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  /// Shows "Ziel erreicht" when the last diary change brought today's kcal
  /// or protein total to the goal – once per day each, only with a real goal
  /// (not the EU reference) and only when the user wants it.
  void checkGoals() {
    if (_disposed) return;
    final entries = _ref.read(reminderWindowEntriesProvider).value;
    final goalValue = _ref.read(goalProvider);
    if (entries == null || !goalValue.hasValue) {
      _baseline = null;
      return;
    }
    final goal = goalValue.value;
    final today = _ref.read(todayProvider);
    final totals = NutrientTotals.sum([
      for (final entry in entries)
        if (entry.day == today) entry.nutrients,
    ]);
    final now = _DayProgress(
      day: today,
      kcalGoal: goal?.kcal.toDouble(),
      proteinGoal: goal?.protein,
      kcal: totals[Nutrient.kcal].value,
      protein: totals[Nutrient.protein].value,
    );
    final before = _baseline;
    _baseline = now;
    // A new day or a changed goal is no entry that reached the goal.
    if (!_started || before == null || !before.sameDayAndGoal(now)) return;
    final settings = _ref.read(reminderSettingsProvider).value;
    if (settings == null || !settings.enabled || !settings.goalReached) return;

    if (goalJustReached(
      before: before.kcal,
      after: now.kcal,
      goal: now.kcalGoal,
    )) {
      unawaited(_notifyGoal(NotificationKind.goalKcal, today));
    }
    if (goalJustReached(
      before: before.protein,
      after: now.protein,
      goal: now.proteinGoal,
    )) {
      unawaited(_notifyGoal(NotificationKind.goalProtein, today));
    }
  }

  /// Settings keys: the day "Ziel erreicht" was last shown for a kind.
  static String _goalShownKey(NotificationKind kind) =>
      kind == NotificationKind.goalKcal
      ? 'goal_reached_kcal_day'
      : 'goal_reached_protein_day';

  Future<void> _notifyGoal(NotificationKind kind, String day) async {
    try {
      final prefs = _ref.read(sharedPreferencesProvider);
      final key = _goalShownKey(kind);
      if (await prefs.getString(key) == day || _disposed) return;
      await prefs.setString(key, day);
      if (_disposed) return;
      await _service.show(goalReachedNotification(kind, day, _l10n()));
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  /// Opens the page a notification with [payload] leads to (see
  /// [notificationTarget]), on today.
  Future<void> open(String? payload) async {
    if (_disposed) return;
    final slots = await _ref.read(mealSlotsProvider.future);
    if (_disposed) return;
    // The app may have slept since yesterday.
    _ref.read(todayProvider.notifier).refresh();
    final today = _ref.read(todayProvider);
    _ref.read(selectedDayProvider.notifier).today();
    _ref
        .read(routerProvider)
        .go(
          notificationTarget(
            payload,
            today: today,
            visibleSlotIds: {
              for (final slot in slots)
                if (!slot.isHidden) slot.id,
            },
          ),
        );
  }

  /// "Alle Daten löschen": removes every planned and shown notification.
  Future<void> clearAll() async {
    _scheduled.clear();
    _baseline = null;
    try {
      await _service.cancelAll();
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  /// The texts in the app's language (the user's choice, else the phone's).
  AppLocalizations _l10n() => lookupAppLocalizations(
    appLocaleFor(
      _ref.read(localeProvider).value,
      PlatformDispatcher.instance.locales,
    ),
  );

  /// Errors of the notification system are logged (the app works without
  /// notifications); everything else is a bug and reported.
  void _report(Object error, StackTrace stack) {
    if (isPlatformError(error)) {
      debugPrint('Notifications: $error');
    } else {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'reminders',
        ),
      );
    }
  }
}

/// The language the app shows: [chosen] in the settings, otherwise the best
/// match for the phone's languages ([deviceLocales]) – like MaterialApp.
Locale appLocaleFor(Locale? chosen, List<Locale> deviceLocales) =>
    chosen ??
    basicLocaleListResolution(deviceLocales, AppLocalizations.supportedLocales);

/// Today's kcal and protein with the goals they were compared to.
@immutable
class _DayProgress {
  const _DayProgress({
    required this.day,
    required this.kcalGoal,
    required this.proteinGoal,
    required this.kcal,
    required this.protein,
  });

  final String day;
  final double? kcalGoal;
  final double? proteinGoal;
  final double kcal;
  final double protein;

  bool sameDayAndGoal(_DayProgress other) =>
      other.day == day &&
      other.kcalGoal == kcalGoal &&
      other.proteinGoal == proteinGoal;
}
