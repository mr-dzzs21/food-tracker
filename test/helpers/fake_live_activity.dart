import 'package:food_tracker/features/live_activity/live_activity_content.dart';
import 'package:food_tracker/features/live_activity/live_activity_service.dart';

/// Stands in for the iPhone's Live Activities in tests: records what the app
/// starts, updates and ends, and acts like the system (one activity at a
/// time, [endedBySystem] for Apple's 8-hour limit or a swipe).
class FakeLiveActivityService implements LiveActivityService {
  FakeLiveActivityService({
    this.availabilityValue = LiveActivityAvailability.enabled,
    this.runningDay,
  });

  LiveActivityAvailability availabilityValue;

  /// The day of the activity on the "phone" now, null = none.
  String? runningDay;

  /// What the activity on the "phone" shows now.
  LiveActivityContent? shown;

  /// Thrown by [start], like iOS does when the app may not start one (for
  /// example while it is in the background).
  Object? startError;

  /// Every call in order: `start`, `update`, `end`.
  final calls = <String>[];
  final started = <LiveActivityContent>[];
  final updated = <LiveActivityContent>[];

  /// The system ended the activity (after 8 hours) or the user swiped it
  /// away.
  void endedBySystem() {
    runningDay = null;
    shown = null;
  }

  @override
  Future<LiveActivityAvailability> availability() async => availabilityValue;

  @override
  Future<RunningLiveActivity?> current() async {
    final day = runningDay;
    return day == null ? null : RunningLiveActivity(id: 'fake', day: day);
  }

  @override
  Future<void> start(LiveActivityContent content) async {
    calls.add('start');
    if (startError case final error?) throw error;
    started.add(content);
    runningDay = content.day;
    shown = content;
  }

  @override
  Future<void> update(LiveActivityContent content) async {
    calls.add('update');
    updated.add(content);
    shown = content;
  }

  @override
  Future<void> end() async {
    calls.add('end');
    runningDay = null;
    shown = null;
  }
}
