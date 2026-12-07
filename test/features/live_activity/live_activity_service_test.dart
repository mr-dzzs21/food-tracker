import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/live_activity/live_activity_content.dart';
import 'package:food_tracker/features/live_activity/live_activity_service.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart' show Locale;

// The method channel to ios/Runner/LiveActivityChannel.swift: what the app
// sends and how it reads the answers.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(ChannelLiveActivityService.channelName);
  final calls = <MethodCall>[];
  Object? Function(MethodCall call) answer = (_) => null;

  setUp(() {
    calls.clear();
    answer = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return answer(call);
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  final content = buildLiveActivityContent(
    day: '2026-11-14',
    totals: NutrientTotals.sum(const [Nutrients(kcal: 1150, protein: 62)]),
    goal: null,
    l10n: lookupAppLocalizations(const Locale('de')),
  );

  group('on iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    test('availability', () async {
      final service = ChannelLiveActivityService();
      for (final (name, expected) in [
        ('enabled', LiveActivityAvailability.enabled),
        ('disabled', LiveActivityAvailability.disabled),
        ('unsupported', LiveActivityAvailability.unsupported),
        (null, LiveActivityAvailability.unsupported),
      ]) {
        answer = (_) => name;
        expect(await service.availability(), expected);
      }
    });

    test('current: the running activity or none', () async {
      final service = ChannelLiveActivityService();
      answer = (_) => {'id': 'A1', 'day': '2026-11-14'};
      final running = await service.current();
      expect(running?.id, 'A1');
      expect(running?.day, '2026-11-14');
      answer = (_) => null;
      expect(await service.current(), isNull);
    });

    test('start, update and end send day, staleAt and the state', () async {
      final service = ChannelLiveActivityService();
      await service.start(content);
      await service.update(content);
      await service.end();
      expect(calls.map((c) => c.method), ['start', 'update', 'end']);

      final start = calls[0].arguments as Map<Object?, Object?>;
      expect(start['day'], '2026-11-14');
      expect(start['staleAt'], DateTime(2026, 11, 15).millisecondsSinceEpoch);
      final state = jsonDecode(start['state']! as String) as Map;
      expect(state['headline'], '1.150 kcal gegessen');

      final update = calls[1].arguments as Map<Object?, Object?>;
      expect(update.keys, unorderedEquals(['staleAt', 'state']));
      expect(update['state'], start['state']);
    });
  });

  test(
    'elsewhere (Android): unsupported, and the channel is never used',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final service = ChannelLiveActivityService();
      expect(
        await service.availability(),
        LiveActivityAvailability.unsupported,
      );
      expect(await service.current(), isNull);
      await service.start(content);
      await service.update(content);
      await service.end();
      expect(calls, isEmpty);
    },
  );
}
