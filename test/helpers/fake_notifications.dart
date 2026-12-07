import 'dart:async';

import 'package:food_tracker/features/reminders/notification_service.dart';
import 'package:food_tracker/features/reminders/reminder_plan.dart';
import 'package:timezone/timezone.dart' as tz;

/// A notification system that only records what the app asks for: the
/// planned notifications by id, the ones shown at once, the permission
/// questions. Taps are simulated with [tap].
class FakeNotificationService implements NotificationService {
  FakeNotificationService({
    this.permission = true,
    this.answerToRequest = true,
    this.launch,
    tz.Location? location,
  }) : location = location ?? tz.UTC;

  /// Whether the system allows notifications right now.
  bool permission;

  /// What the system question answers (and then stays).
  bool answerToRequest;

  /// The payload of a notification that started the app.
  String? launch;

  final tz.Location location;

  /// Planned and not yet shown, by id.
  final scheduled = <int, AppNotification>{};

  /// Shown at once ("Ziel erreicht").
  final shown = <AppNotification>[];

  int permissionRequests = 0;
  int settingsOpened = 0;
  int cancelAllCalls = 0;
  final cancelled = <int>[];

  /// How often [schedule] was called (also for unchanged notifications).
  int scheduleCalls = 0;

  final _taps = StreamController<String?>.broadcast();

  /// The user taps a notification with [payload] while the app runs.
  void tap(String? payload) => _taps.add(payload);

  /// The planned notifications, soonest first.
  List<AppNotification> get planned =>
      scheduled.values.toList()..sort((a, b) => a.time!.compareTo(b.time!));

  @override
  Stream<String?> get taps => _taps.stream;

  @override
  Future<String?> launchPayload() async => launch;

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    permission = answerToRequest;
    return permission;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<tz.Location> localLocation() async => location;

  @override
  Future<Set<int>> pendingIds() async => scheduled.keys.toSet();

  @override
  Future<void> schedule(AppNotification notification) async {
    scheduleCalls++;
    scheduled[notification.id] = notification;
  }

  @override
  Future<void> show(AppNotification notification) async =>
      shown.add(notification);

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }
}
