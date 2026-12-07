import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';

/// Everything the app needs from the phone's notification system.
///
/// The app talks only to this interface: the real one uses the package
/// flutter_local_notifications, widget tests use a fake that records what
/// was planned (test/helpers/fake_notifications.dart).
abstract class NotificationService {
  /// Payloads of notifications the user tapped while the app was running.
  Stream<String?> get taps;

  /// The payload of the notification that started the app, if one did.
  Future<String?> launchPayload();

  /// Whether the app may show notifications (asks nobody).
  Future<bool> hasPermission();

  /// Asks the system for permission (the system dialog appears only once;
  /// later this just returns the current answer).
  Future<bool> requestPermission();

  /// Opens the app's notification settings in the system settings.
  Future<void> openSettings();

  /// The phone's time zone (for wall-clock times like 10:00).
  Future<tz.Location> localLocation();

  /// Ids of the planned notifications that have not appeared yet.
  Future<Set<int>> pendingIds();

  /// Plans [notification] for its [AppNotification.time] (same id =
  /// replaces the old one).
  Future<void> schedule(AppNotification notification);

  /// Shows [notification] now – also while the app is open.
  Future<void> show(AppNotification notification);

  Future<void> cancel(int id);

  /// Removes all planned and shown notifications of the app.
  Future<void> cancelAll();
}

/// The notification system of the phone. Tests override it with a fake.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = PluginNotificationService();
  ref.onDispose(service.dispose);
  return service;
});

/// [NotificationService] with flutter_local_notifications.
///
/// - No permission question at start: iOS asks only when the user turns
///   reminders on ([requestPermission]).
/// - Android: inexact alarms (no "exact alarm" permission needed – a reminder
///   a few minutes late is fine), the small monochrome icon
///   `@drawable/ic_notification`.
/// - iOS: shown also while the app is in the foreground (banner + list).
class PluginNotificationService implements NotificationService {
  PluginNotificationService();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String?>.broadcast();
  Future<void>? _initialized;

  static const _androidIcon = 'ic_notification';

  @override
  Stream<String?> get taps => _taps.stream;

  void dispose() => unawaited(_taps.close());

  Future<void> _ensureInitialized() => _initialized ??= _initialize();

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _taps.add(response.payload),
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<String?> launchPayload() async {
    await _ensureInitialized();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }

  @override
  Future<bool> hasPermission() async {
    await _ensureInitialized();
    if (_ios case final ios?) {
      return (await ios.checkPermissions())?.isEnabled ?? false;
    }
    if (_android case final android?) {
      return await android.areNotificationsEnabled() ?? false;
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    if (_ios case final ios?) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    if (_android case final android?) {
      // Android 13+ shows the system question; older versions allow
      // notifications by default.
      return await android.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  @override
  Future<void> openSettings() async {
    await _ensureInitialized();
    await _plugin.openAppNotificationSettings();
  }

  @override
  Future<tz.Location> localLocation() async {
    await _ensureInitialized();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      return tz.getLocation(zone.identifier);
    } on Object catch (error) {
      // An unknown zone name: use the current offset (correct until the next
      // daylight-saving change; the app plans again on every start).
      debugPrint('Time zone not found, using the current offset: $error');
      final now = DateTime.now();
      return tz.Location('Local', [tz.minTime], [0], [
        tz.TimeZone(
          now.timeZoneOffset,
          isDst: false,
          abbreviation: now.timeZoneName,
        ),
      ]);
    }
  }

  @override
  Future<Set<int>> pendingIds() async {
    await _ensureInitialized();
    final pending = await _plugin.pendingNotificationRequests();
    return {for (final request in pending) request.id};
  }

  @override
  Future<void> schedule(AppNotification notification) async {
    final time = notification.time;
    if (time == null) throw ArgumentError('A planned notification needs time');
    await _ensureInitialized();
    await _plugin.zonedSchedule(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      payload: notification.payload,
      scheduledDate: time,
      notificationDetails: _details(notification),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> show(AppNotification notification) async {
    await _ensureInitialized();
    await _plugin.show(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      payload: notification.payload,
      notificationDetails: _details(notification),
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _ensureInitialized();
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    await _plugin.cancelAll();
  }

  NotificationDetails _details(AppNotification notification) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          notification.kind.channelId,
          notification.channelName,
          channelDescription: notification.channelDescription,
          icon: _androidIcon,
          category: AndroidNotificationCategory.reminder,
        ),
        iOS: DarwinNotificationDetails(
          // Also while the app is open (iOS hides them otherwise).
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
          threadIdentifier: notification.kind.channelId,
        ),
      );
}

/// Whether [error] came from the phone's notification system (permission
/// missing, plugin not available …). Such errors are logged, not shown.
bool isPlatformError(Object error) =>
    error is PlatformException || error is MissingPluginException;
