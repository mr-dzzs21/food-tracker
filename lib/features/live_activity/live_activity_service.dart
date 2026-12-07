import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'live_activity_content.dart';

/// Whether the phone can show the Live Activity.
enum LiveActivityAvailability {
  /// iPhone with iOS 16.2 or newer, Live Activities allowed.
  enabled,

  /// The user turned Live Activities off for the app in the iOS settings.
  disabled,

  /// Android, iPad or an older iOS: there is no Live Activity.
  unsupported,
}

/// The Live Activity that is on the phone now.
@immutable
class RunningLiveActivity {
  const RunningLiveActivity({required this.id, required this.day});

  final String id;

  /// The diary day (yyyy-MM-dd) it was started for.
  final String day;
}

/// Starts, updates and ends the Live Activity "Heute". The app decides when
/// (see `LiveActivities`); this only talks to the system.
///
/// Tests use a fake (test/helpers/fake_live_activity.dart).
abstract class LiveActivityService {
  Future<LiveActivityAvailability> availability();

  /// The running activity (also one that is stale after midnight), or null.
  Future<RunningLiveActivity?> current();

  /// Ends every old activity and starts a new one with [content].
  Future<void> start(LiveActivityContent content);

  /// New numbers for the running activity.
  Future<void> update(LiveActivityContent content);

  /// Ends every activity at once (it leaves the Lock Screen).
  Future<void> end();
}

final liveActivityServiceProvider = Provider<LiveActivityService>(
  (ref) => ChannelLiveActivityService(),
);

/// [LiveActivityService] through the method channel of the iOS app
/// (ios/Runner/LiveActivityChannel.swift). Everywhere but iOS it does
/// nothing and reports [LiveActivityAvailability.unsupported].
class ChannelLiveActivityService implements LiveActivityService {
  ChannelLiveActivityService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'food_tracker/live_activity';

  final MethodChannel _channel;

  bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<LiveActivityAvailability> availability() async {
    if (!_isIos) return LiveActivityAvailability.unsupported;
    final name = await _channel.invokeMethod<String>('availability');
    return switch (name) {
      'enabled' => LiveActivityAvailability.enabled,
      'disabled' => LiveActivityAvailability.disabled,
      _ => LiveActivityAvailability.unsupported,
    };
  }

  @override
  Future<RunningLiveActivity?> current() async {
    if (!_isIos) return null;
    final running = await _channel.invokeMapMethod<String, Object?>('current');
    final id = running?['id'];
    final day = running?['day'];
    if (id is! String || day is! String) return null;
    return RunningLiveActivity(id: id, day: day);
  }

  @override
  Future<void> start(LiveActivityContent content) async {
    if (!_isIos) return;
    await _channel.invokeMethod<String>('start', {
      'day': content.day,
      ..._contentArguments(content),
    });
  }

  @override
  Future<void> update(LiveActivityContent content) async {
    if (!_isIos) return;
    await _channel.invokeMethod<void>('update', _contentArguments(content));
  }

  @override
  Future<void> end() async {
    if (!_isIos) return;
    await _channel.invokeMethod<void>('end');
  }

  static Map<String, Object> _contentArguments(LiveActivityContent content) => {
    'staleAt': content.staleAt.millisecondsSinceEpoch,
    'state': content.encodeState(),
  };
}
