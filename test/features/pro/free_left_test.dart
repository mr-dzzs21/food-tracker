import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/app_info.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferencesAsync preferences;
  late http.Response Function(http.Request request) answer;

  setUp(() {
    useInMemoryPreferences();
    preferences = SharedPreferencesAsync();
    answer = (_) => json({'foods': <Object>[], 'free_left': 6}, 200);
  });

  final config = MealAiServerConfig.from(url: 'https://meal-ai.example')!;

  Future<List<int>> reported(Uri endpoint) async {
    final seen = <int>[];
    final server = MealAiServer(
      client: MockClient((request) async => answer(request)),
      config: config,
      installId: MealAiInstallId(preferences, random: Random(1)),
      appVersion: '0.2.0',
      platform: 'ios',
      onFreeLeft: seen.add,
    );
    await server.post(
      endpoint,
      contentType: 'application/json',
      body: utf8.encode('{}'),
      languageCode: 'de',
      timeout: const Duration(seconds: 5),
    );
    return seen;
  }

  test('reports free_left of an AI answer', () async {
    expect(await reported(config.foodEstimateEndpoint), [6]);
  });

  test('pro_required means none left', () async {
    answer = (_) => json({
      'error': {'code': 'pro_required', 'message': 'x'},
    }, 402);
    expect(await reported(config.endpoint), [0]);
  });

  test(
    'nothing for Pro (null), a cached answer, other errors or /v1/pro',
    () async {
      answer = (_) => json({'foods': <Object>[], 'free_left': null}, 200);
      expect(await reported(config.foodEstimateEndpoint), isEmpty);
      answer = (_) => json({'foods': <Object>[], 'cached': true}, 200);
      expect(await reported(config.foodEstimateEndpoint), isEmpty);
      answer = (_) => json({
        'error': {'code': 'budget_exhausted', 'message': 'x'},
      }, 402);
      expect(await reported(config.endpoint), isEmpty);
      // The status answer has its own free_left; ProStatusNotifier reads it.
      answer = (_) =>
          json({'pro': true, 'expires_at': null, 'free_left': 10}, 200);
      expect(await reported(config.proEndpoint), isEmpty);
    },
  );

  test('the app server hands free_left to the Pro status', () async {
    await preferences.setInt('meal_ai_consent_version', mealAiConsentVersion);
    answer = (request) => request.url.path == '/v1/pro'
        ? json({'pro': false, 'expires_at': null, 'free_left': 9}, 200)
        : json({'foods': <Object>[], 'free_left': 3}, 200);
    final container = ProviderContainer(
      overrides: [
        mealAiModeProvider.overrideWithValue(MealAiMode.server),
        mealAiServerConfigProvider.overrideWithValue(config),
        httpClientProvider.overrideWithValue(
          MockClient((request) async => answer(request)),
        ),
        sharedPreferencesProvider.overrideWithValue(preferences),
        appVersionProvider.overrideWithValue('0.2.0'),
        proStoreProvider.overrideWithValue(FakeProStore()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(proStatusProvider, (_, _) {});
    expect((await container.read(proStatusProvider.future)).freeLeft, 9);

    await container
        .read(mealAiServerProvider)!
        .post(
          config.foodEstimateEndpoint,
          contentType: 'application/json',
          body: utf8.encode('{}'),
          languageCode: 'de',
          timeout: const Duration(seconds: 5),
        );
    await pumpEventQueue();
    expect(container.read(proStatusProvider).value!.freeLeft, 3);
  });
}
