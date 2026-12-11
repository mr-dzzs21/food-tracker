import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/clock.dart';
import '../../core/theme/dark_style.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../diary/diary_repository.dart';
import '../fasting/fasting_repository.dart';
import '../goals/goals_repository.dart';
import '../products/nutrients.dart';
import '../reminders/notification_service.dart' show isPlatformError;
import '../reminders/reminders.dart' show appLocaleFor;
import 'live_activity_content.dart';
import 'live_activity_service.dart';

/// The switch "Live-Aktivität" in the profile. On by default; it only
/// matters on iPhones that support Live Activities.
class LiveActivitySetting extends AsyncNotifier<bool> {
  static const key = 'live_activity_enabled';

  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(key) ?? true;

  Future<void> set(bool enabled) async {
    state = AsyncData(enabled);
    await ref.read(sharedPreferencesProvider).setBool(key, enabled);
  }
}

final liveActivitySettingProvider =
    AsyncNotifierProvider<LiveActivitySetting, bool>(LiveActivitySetting.new);

/// Whether this phone can show the Live Activity (asked again when the app
/// comes back – the user may have changed it in the iOS settings).
final liveActivityAvailabilityProvider =
    FutureProvider.autoDispose<LiveActivityAvailability>((ref) async {
      try {
        return await ref.watch(liveActivityServiceProvider).availability();
      } on Object catch (error) {
        if (!isPlatformError(error)) rethrow;
        return LiveActivityAvailability.unsupported;
      }
    });

/// Today's diary entries, with the day they belong to (so a stream that is
/// still loading after midnight is not taken for the new day).
final liveActivityDayProvider =
    StreamProvider<({String day, List<DiaryEntry> entries})>((ref) {
      final today = ref.watch(todayProvider);
      return ref
          .watch(diaryRepositoryProvider)
          .watchEntriesBetween(today, today)
          .map((entries) => (day: today, entries: entries));
    });

/// Keeps the Live Activity "Heute" in step with the diary, the goal, the
/// language and the profile switch. Started once by `FoodTrackerApp` after
/// the first frame; `appOpened` on every return to the foreground.
final liveActivitiesProvider = Provider<LiveActivities>((ref) {
  final activities = LiveActivities(ref);
  void sync(Object? _, Object? _) => activities.requestSync();
  ref
    ..listen(liveActivitySettingProvider, sync)
    ..listen(goalProvider, sync)
    ..listen(localeProvider, sync)
    ..listen(darkStyleProvider, sync)
    ..listen(themeModeProvider, sync)
    ..listen(
      liveActivityDayProvider,
      (_, next) => activities.diaryChanged(next.value),
    )
    ..listen(
      activeFastProvider,
      (previous, next) => activities.fastChanged(
        started: previous?.value == null && next.value != null,
      ),
    )
    ..onDispose(activities.dispose);
  return activities;
});

/// See [liveActivitiesProvider] and [decideLiveActivity] for the rules.
class LiveActivities {
  LiveActivities(this._ref);

  final Ref _ref;

  bool _started = false;
  bool _disposed = false;

  /// The update that runs now, and whether something changed meanwhile.
  Future<void>? _running;
  bool _again = false;

  /// Whether the next update may start a new activity (see
  /// [decideLiveActivity]). Kept until the data for today is loaded.
  bool _wantStart = false;

  /// Today's number of entries at the last diary change, to notice the
  /// first entry of the day.
  ({String day, int count})? _lastDiary;

  /// What the running activity shows, so equal updates are skipped.
  LiveActivityContent? _shown;

  LiveActivityService get _service => _ref.read(liveActivityServiceProvider);

  /// The app started: show the activity.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    appOpened();
  }

  /// The app was opened or came back: start an activity if none runs (Apple
  /// ends them after 8 hours), replace yesterday's after midnight.
  void appOpened() {
    _wantStart = true;
    requestSync();
  }

  /// The switch in the profile.
  Future<void> setEnabled(bool enabled) async {
    await _ref.read(liveActivitySettingProvider.notifier).set(enabled);
    if (enabled) appOpened();
  }

  /// The diary of today changed. The first entry of the day may start an
  /// activity; every change updates a running one.
  void diaryChanged(({String day, List<DiaryEntry> entries})? diary) {
    if (diary == null) return;
    final before = _lastDiary;
    final count = diary.entries.length;
    _lastDiary = (day: diary.day, count: count);
    if (before != null &&
        before.day == diary.day &&
        before.count == 0 &&
        count > 0) {
      _wantStart = true;
    }
    requestSync();
  }

  /// The running fast changed. Starting one may start an activity (the
  /// user is in the app and wants to see the countdown); every change
  /// updates a running one.
  void fastChanged({required bool started}) {
    if (started) _wantStart = true;
    requestSync();
  }

  /// "Alle Daten löschen": ends the activity. It comes back on the next app
  /// start (with the settings reset to "on").
  Future<void> endAll() async {
    _wantStart = false;
    await idle;
    _shown = null;
    try {
      final service = _service;
      if (await service.availability() !=
          LiveActivityAvailability.unsupported) {
        await service.end();
      }
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  void dispose() => _disposed = true;

  /// Waits until the current update is done (for tests).
  Future<void> get idle async {
    for (var running = _running; running != null; running = _running) {
      await running;
    }
  }

  /// Updates the activity (soon). Requests while one runs run once more at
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
    final enabled = _ref.read(liveActivitySettingProvider).value;
    final diary = _ref.read(liveActivityDayProvider).value;
    final goal = _ref.read(goalProvider);
    final fast = _ref.read(activeFastProvider);
    // Not loaded yet: the listeners call again when it is.
    if (enabled == null || diary == null || !goal.hasValue || !fast.hasValue) {
      return;
    }
    final today = _ref.read(todayProvider);
    // After midnight the entries of the new day are still on their way.
    if (diary.day != today) return;
    final wantStart = _wantStart;
    _wantStart = false;
    try {
      final service = _service;
      final available =
          await service.availability() == LiveActivityAvailability.enabled;
      final running = available ? await service.current() : null;
      if (_disposed) return;
      final action = decideLiveActivity(
        enabled: enabled,
        available: available,
        runningDay: running?.day,
        today: today,
        wantStart: wantStart,
      );
      if (action == LiveActivityAction.none) return;
      if (action == LiveActivityAction.end) {
        _shown = null;
        await service.end();
        return;
      }
      final content = buildLiveActivityContent(
        day: today,
        totals: NutrientTotals.sum([
          for (final entry in diary.entries) entry.nutrients,
        ]),
        goal: goal.value,
        l10n: _l10n(),
        fast: fast.value,
        now: _ref.read(clockProvider).now(),
        darkStyle: _ref.read(darkStyleProvider).value ?? defaultDarkStyle,
        themeMode: _ref.read(themeModeProvider).value ?? ThemeMode.system,
      );
      switch (action) {
        case LiveActivityAction.start:
          await service.start(content);
        case LiveActivityAction.restart:
          await service.end();
          await service.start(content);
        case LiveActivityAction.update:
          if (content == _shown) return;
          await service.update(content);
        case LiveActivityAction.none:
        case LiveActivityAction.end:
          return;
      }
      _shown = content;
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

  /// Errors of the system (Live Activities off, app in the background) are
  /// logged – the app works without the activity; everything else is a bug.
  void _report(Object error, StackTrace stack) {
    if (isPlatformError(error)) {
      debugPrint('Live Activity: $error');
    } else {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'live activity',
        ),
      );
    }
  }
}
