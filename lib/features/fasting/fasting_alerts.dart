import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/clock.dart';
import '../../core/messenger.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../live_activity/live_activities.dart' show liveActivityDayProvider;
import '../reminders/notification_service.dart';
import '../reminders/reminder_plan.dart';
import '../reminders/reminders.dart' show appLocaleFor;
import 'fasting.dart';
import 'fasting_repository.dart';

/// Keeps "Fasten geschafft" planned for the end of the running fast, and
/// asks "Fasten beenden?" when food is logged for today during a fast.
/// Started by `FoodTrackerApp` after the first frame.
final fastingAlertsProvider = Provider<FastingAlerts>((ref) {
  final alerts = FastingAlerts(ref);
  ref
    ..listen(activeFastProvider, (_, next) {
      if (next.hasValue) alerts.fastChanged(next.value);
    }, fireImmediately: true)
    ..listen(localeProvider, (_, _) => alerts.requestSync())
    ..listen(
      liveActivityDayProvider,
      (_, next) => alerts.diaryChanged(next.value),
    )
    ..onDispose(alerts.dispose);
  return alerts;
});

/// See [fastingAlertsProvider].
class FastingAlerts {
  FastingAlerts(this._ref);

  final Ref _ref;
  bool _disposed = false;

  /// The running fast, once loaded.
  FastingSession? _fast;
  bool _fastLoaded = false;

  /// Today's number of entries at the last diary change, to notice a new
  /// entry (not the ones that were there when the app started).
  ({String day, int count})? _lastDiary;

  /// What was planned last, so equal plans are skipped.
  AppNotification? _planned;

  Future<void>? _running;
  bool _again = false;

  void dispose() => _disposed = true;

  /// Waits until the current planning is done (for tests).
  Future<void> get idle async {
    for (var running = _running; running != null; running = _running) {
      await running;
    }
  }

  void fastChanged(FastingSession? fast) {
    _fast = fast;
    _fastLoaded = true;
    requestSync();
  }

  /// Plans again (soon); never two at once.
  void requestSync() {
    if (_disposed) return;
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
    if (!_fastLoaded) return;
    final service = _ref.read(notificationServiceProvider);
    try {
      final fast = _fast;
      final status = fast == null
          ? null
          : fastingStatus(
              startedAt: fast.startedAt,
              fastHours: fast.fastHours,
              now: _ref.read(clockProvider).now(),
            );
      // No fast, or its time is already over: nothing to announce.
      if (status == null || status.isDone) {
        _planned = null;
        if ((await service.pendingIds()).contains(fastingNotificationId)) {
          await service.cancel(fastingNotificationId);
        }
        return;
      }
      final location = await service.localLocation();
      if (_disposed) return;
      final l10n = _l10n();
      final notification = AppNotification(
        id: fastingNotificationId,
        kind: NotificationKind.fastingDone,
        title: l10n.notificationFastingDoneTitle,
        body: l10n.notificationFastingDoneBody(fast!.fastHours),
        payload: NotificationPayload.today,
        channelName: l10n.notificationChannelFasting,
        channelDescription: l10n.notificationChannelFastingText,
        time: tz.TZDateTime.from(status.endsAt, location),
      );
      if (notification == _planned) return;
      await service.schedule(notification);
      _planned = notification;
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  /// Today's diary changed: a new entry during a fast asks to end it.
  void diaryChanged(({String day, List<DiaryEntry> entries})? diary) {
    if (diary == null || _disposed) return;
    final before = _lastDiary;
    final count = diary.entries.length;
    _lastDiary = (day: diary.day, count: count);
    if (before == null || before.day != diary.day || count <= before.count) {
      return;
    }
    final fast = _fast;
    if (fast == null) return;
    final status = fastingStatus(
      startedAt: fast.startedAt,
      fastHours: fast.fastHours,
      now: _ref.read(clockProvider).now(),
    );
    // Eating before a planned start is just the last meal.
    if (status.hasStarted) _askToEnd(status);
  }

  void _askToEnd(FastingStatus status) {
    final messenger = _ref.read(appMessengerKeyProvider).currentState;
    if (messenger == null) return;
    final l10n = _l10n();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          status.isDone
              ? l10n.fastingPromptDone
              : l10n.fastingPromptRunning(
                  formatFastingDuration(status.remaining, l10n, roundUp: true),
                ),
        ),
        persist: false,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l10n.fastingPromptAction,
          onPressed: () {
            unawaited(HapticFeedback.lightImpact());
            unawaited(_ref.read(fastingRepositoryProvider).end());
          },
        ),
      ),
    );
  }

  /// The texts in the app's language (the user's choice, else the phone's).
  AppLocalizations _l10n() => lookupAppLocalizations(
    appLocaleFor(
      _ref.read(localeProvider).value,
      PlatformDispatcher.instance.locales,
    ),
  );

  void _report(Object error, StackTrace stack) {
    if (isPlatformError(error)) {
      debugPrint('Fasting notification: $error');
    } else {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'fasting'),
      );
    }
  }
}
