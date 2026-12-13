import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_pro_store.dart';
import '../../helpers/pump_app.dart';

http.Response json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

const freeBody = {'pro': false, 'expires_at': null, 'free_left': 7};
const proBody = {
  'pro': true,
  'expires_at': '2027-12-13T10:00:00.000Z',
  'free_left': 10,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferencesAsync preferences;
  late List<http.Request> requests;
  late FakeProStore store;
  late FutureOr<http.Response> Function(http.Request request) answer;

  setUp(() async {
    useInMemoryPreferences();
    preferences = SharedPreferencesAsync();
    // The user allowed the AI features (most tests).
    await preferences.setInt('meal_ai_consent_version', mealAiConsentVersion);
    requests = [];
    store = FakeProStore();
    answer = (_) => json(freeBody, 200);
  });

  ProviderContainer container() {
    final server = MealAiServer(
      client: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
      config: MealAiServerConfig.from(url: 'https://meal-ai.example')!,
      installId: MealAiInstallId(preferences, random: Random(3)),
      appVersion: '0.2.0',
      platform: 'ios',
    );
    final container = ProviderContainer(
      overrides: [
        mealAiServerProvider.overrideWithValue(server),
        proStoreProvider.overrideWithValue(store),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
    );
    addTearDown(container.dispose);
    // Keep it alive like the app does.
    container.listen(proStatusProvider, (_, _) {});
    return container;
  }

  List<Object?> sentTransactions(http.Request request) =>
      (jsonDecode(request.body) as Map<String, Object?>)['transactions']!
          as List<Object?>;

  test('syncs the current entitlements on start', () async {
    store.entitlements = ['jws-1'];
    answer = (_) => json(proBody, 200);
    final status = await container().read(proStatusProvider.future);
    expect(requests.single.url.path, '/v1/pro');
    expect(
      requests.single.headers['Content-Type'],
      startsWith('application/json'),
    );
    expect(sentTransactions(requests.single), ['jws-1']);
    expect(status.pro, isTrue);
    expect(status.expiresAt, DateTime.utc(2027, 12, 13, 10));
    expect(status.failure, isNull);
  });

  test('a purchase syncs and turns Pro on', () async {
    final c = container();
    expect((await c.read(proStatusProvider.future)).pro, isFalse);
    answer = (_) => json(proBody, 200);
    store.emit(const ProPurchased('jws-new'));
    await pumpEventQueue();
    expect(sentTransactions(requests.last), contains('jws-new'));
    expect(c.read(proStatusProvider).value!.pro, isTrue);
  });

  test('a restored purchase syncs too', () async {
    final c = container();
    await c.read(proStatusProvider.future);
    answer = (_) => json(proBody, 200);
    store.emit(const ProRestored('jws-old'));
    await pumpEventQueue();
    expect(sentTransactions(requests.last), contains('jws-old'));
    expect(c.read(proStatusProvider).value!.pro, isTrue);
  });

  test('retries the sync after a failure', () async {
    answer = (_) => throw http.ClientException('offline');
    final c = container();
    final first = await c.read(proStatusProvider.future);
    expect(first.failure, isA<ProSyncOffline>());
    expect(first.pro, isFalse);
    expect(first.freeLeft, isNull);

    // Back in the foreground (app.dart calls sync on resume).
    answer = (_) => json(proBody, 200);
    await c.read(proStatusProvider.notifier).sync();
    final second = c.read(proStatusProvider).value!;
    expect(second.pro, isTrue);
    expect(second.failure, isNull);
  });

  test('a server error keeps the last status and notes the failure', () async {
    answer = (_) => json(proBody, 200);
    final c = container();
    await c.read(proStatusProvider.future);
    answer = (_) => json({
      'error': {'code': 'server_error'},
    }, 500);
    await c.read(proStatusProvider.notifier).sync();
    final status = c.read(proStatusProvider).value!;
    expect(status.pro, isTrue);
    expect(status.failure, isA<ProSyncOffline>());
  });

  test('too many devices becomes TooManyDevices', () async {
    store.entitlements = ['jws-1'];
    answer = (_) => json({
      'error': {'code': 'too_many_devices', 'message': 'x'},
    }, 403);
    final status = await container().read(proStatusProvider.future);
    expect(status.failure, isA<TooManyDevices>());
    expect(status.pro, isFalse);
  });

  test('free users see free_left and updateFreeLeft lowers it', () async {
    final c = container();
    final status = await c.read(proStatusProvider.future);
    expect(status.pro, isFalse);
    expect(status.freeLeft, 7);
    c.read(proStatusProvider.notifier).updateFreeLeft(6);
    expect(c.read(proStatusProvider).value!.freeLeft, 6);
    // null (Pro or a product photo) changes nothing.
    c.read(proStatusProvider.notifier).updateFreeLeft(null);
    expect(c.read(proStatusProvider).value!.freeLeft, 6);
  });

  test(
    'without AI permission and without a subscription nothing is sent',
    () async {
      await preferences.remove('meal_ai_consent_version');
      final c = container();
      final status = await c.read(proStatusProvider.future);
      expect(requests, isEmpty);
      expect(status.pro, isFalse);
      expect(status.freeLeft, isNull);
      await c.read(proStatusProvider.notifier).sync();
      expect(requests, isEmpty);

      // A subscription is reason enough (the user bought it).
      store.entitlements = ['jws-1'];
      answer = (_) => json(proBody, 200);
      await c.read(proStatusProvider.notifier).sync();
      expect(sentTransactions(requests.single), ['jws-1']);
      expect(c.read(proStatusProvider).value!.pro, isTrue);
    },
  );

  test('allowing the AI features later asks the server', () async {
    await preferences.remove('meal_ai_consent_version');
    final c = container();
    await c.read(proStatusProvider.future);
    expect(requests, isEmpty);
    await c.read(mealAiConsentProvider.notifier).allow();
    final status = await c.read(proStatusProvider.future);
    expect(requests, hasLength(1));
    expect(status.freeLeft, 7);
  });

  test('without an AI server there is nothing to sync', () async {
    final c = ProviderContainer(
      overrides: [
        mealAiServerProvider.overrideWithValue(null),
        proStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(c.dispose);
    final status = await c.read(proStatusProvider.future);
    expect(status.pro, isFalse);
    expect(status.freeLeft, isNull);
  });
}
