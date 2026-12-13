import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/app_info.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/estimate/food_estimate.dart';
import 'package:food_tracker/features/estimate/food_estimator.dart';
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/estimate_helpers.dart';
import '../../helpers/pump_app.dart';

/// An answer of the server as in docs/KI-FOTO.md.
const okBody = {
  'foods': [
    {
      'name': 'Börekstange mit Käse',
      'portion_name': '1 Stück',
      'grams': 90,
      'is_liquid': false,
      'per_100': {
        'kcal': 280,
        'protein': 9.0,
        'carbs': 27.0,
        'sugar': 2.0,
        'fat': 15.0,
        'salt': 1.1,
      },
    },
    {
      'name': 'Ayran',
      'portion_name': '1 Glas',
      'grams': 250,
      'is_liquid': true,
      'per_100': {'kcal': 35},
    },
  ],
  'cached': false,
  'remaining_today': 19,
};

http.Response json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response error(int status, String code, [Map<String, Object?>? extra]) =>
    json({
      'error': {'code': code, 'message': 'test', ...?extra},
    }, status);

void main() {
  late SharedPreferencesAsync preferences;
  late List<http.Request> requests;

  setUp(() {
    useInMemoryPreferences();
    preferences = SharedPreferencesAsync();
    requests = [];
  });

  MealAiServer server(
    FutureOr<http.Response> Function(http.Request request) answer, {
    String appKey = '',
  }) => MealAiServer(
    client: MockClient((request) async {
      requests.add(request);
      return answer(request);
    }),
    config: MealAiServerConfig.from(
      url: 'https://meal-ai.example.workers.dev',
      appKey: appKey,
    )!,
    installId: MealAiInstallId(preferences, random: Random(7)),
    appVersion: '0.2.0',
    platform: 'ios',
  );

  ServerFoodEstimator estimator(
    FutureOr<http.Response> Function(http.Request request) answer, {
    String appKey = '',
    Duration timeout = ServerFoodEstimator.totalTimeout,
  }) => ServerFoodEstimator(server(answer, appKey: appKey), timeout: timeout);

  group('search term', () {
    test('cleaned, 2–60 characters (code points, like the server)', () {
      expect(estimateQueryText('  Börek \t stange '), 'Börek stange');
      expect(estimateQueryText(' Ei '), 'Ei');
      expect(estimateQueryText('E'), isNull);
      expect(estimateQueryText('   '), isNull);
      expect(estimateQueryText('ä' * 60), 'ä' * 60);
      expect(estimateQueryText('a' * 61), isNull);
      // An emoji is one character for the server, two UTF-16 units in Dart.
      expect(estimateQueryText('🥐' * 30), isNotNull);
    });
  });

  group('configuration', () {
    test('only MEAL_AI=server with a URL has an estimator (no test mode)', () {
      ProviderContainer container(List<Override> overrides) =>
          ProviderContainer.test(
            overrides: [
              httpClientProvider.overrideWithValue(offlineClient()),
              sharedPreferencesProvider.overrideWithValue(preferences),
              ...overrides,
            ],
          );

      final server = container([
        mealAiModeProvider.overrideWithValue(MealAiMode.server),
        mealAiServerConfigProvider.overrideWithValue(
          MealAiServerConfig.from(url: 'https://meal-ai.example'),
        ),
      ]);
      expect(server.read(foodEstimatorProvider), isA<ServerFoodEstimator>());

      // A normal build: no define at all.
      expect(container([]).read(foodEstimatorProvider), isNull);
      // The test AI of KI-Foto has no estimate mode.
      expect(
        container([mealAiModeProvider.overrideWithValue(MealAiMode.demo)])
            .read(foodEstimatorProvider),
        isNull,
      );
      // MEAL_AI=server without a valid URL.
      expect(
        container([mealAiModeProvider.overrideWithValue(MealAiMode.server)])
            .read(foodEstimatorProvider),
        isNull,
      );
    });
  });

  group('a successful answer', () {
    test('sends exactly the contract: JSON body and the headers', () async {
      await estimator((_) => json(okBody, 200))
          .estimate('  Börekstange ', languageCode: 'de');

      final request = requests.single;
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://meal-ai.example.workers.dev/v1/food-estimate',
      );
      expect(jsonDecode(request.body), {'query': 'Börekstange'});
      expect(request.headers['Content-Type'], 'application/json');
      expect(request.headers['Accept-Language'], 'de');
      expect(request.headers['X-App-Version'], '0.2.0');
      expect(request.headers['X-Platform'], 'ios');
      expect(isUuid(request.headers['X-Install-Id']!), isTrue);
      expect(request.headers.containsKey('X-App-Key'), isFalse);
    });

    test('English, the app key and the same install id as KI-Foto', () async {
      await estimator(
        (_) => json(okBody, 200),
        appKey: 'key-123',
      ).estimate('Börek', languageCode: 'en');

      final request = requests.single;
      expect(request.headers['Accept-Language'], 'en');
      expect(request.headers['X-App-Key'], 'key-123');
      expect(
        request.headers['X-Install-Id'],
        await preferences.getString(MealAiInstallId.key),
      );
    });

    test('reads names, portions, drinks and the estimate per 100', () async {
      final result = await estimator((_) => json(okBody, 200))
          .estimate('Börekstange', languageCode: 'de');

      expect(result.cached, isFalse);
      expect(result.remainingToday, 19);
      final [borek, ayran] = result.foods;
      expect(borek.name, 'Börekstange mit Käse');
      expect(borek.portionName, '1 Stück');
      expect(borek.portionGrams, 90);
      expect(borek.isLiquid, isFalse);
      expect(
        borek.per100,
        const Nutrients(
          kcal: 280,
          protein: 9,
          carbs: 27,
          sugars: 2,
          fat: 15,
          salt: 1.1,
        ),
      );
      // Not part of the estimate: unknown, not 0.
      expect(borek.per100.saturatedFat, isNull);
      expect(borek.per100.fibre, isNull);
      expect(ayran.isLiquid, isTrue);
      expect((ayran.portionName, ayran.portionGrams), ('1 Glas', 250));
      expect(ayran.per100.protein, isNull);
    });

    test('a cached answer has no count', () async {
      final result = await estimator(
        (_) => json({'foods': okBody['foods'], 'cached': true}, 200),
      ).estimate('Börekstange', languageCode: 'de');
      expect(result.cached, isTrue);
      expect(result.remainingToday, isNull);
    });

    test('skips unreadable foods and doubles, keeps at most 6', () async {
      Map<String, Object?> food(String name, {Object? kcal = 100}) => {
        'name': name,
        'per_100': {'kcal': kcal},
      };
      final result = await estimator(
        (_) => json({
          'foods': [
            food('Brezel'),
            {'name': 'Ohne Werte'},
            food('Ohne kcal', kcal: null),
            food(''),
            'Croissant',
            food('BREZEL'), // the same row on the device
            for (var i = 1; i <= 7; i++) food('Brötchen $i'),
          ],
        }, 200),
      ).estimate('Brezel', languageCode: 'de');

      expect(
        [for (final f in result.foods) f.name],
        [
          'Brezel',
          'Brötchen 1',
          'Brötchen 2',
          'Brötchen 3',
          'Brötchen 4',
          'Brötchen 5',
        ],
      );
      // No portion given.
      expect(result.foods.first.portionName, isNull);
      expect(result.foods.first.portionGrams, isNull);
    });

    test('"100 g" with 100 means: no usable portion', () async {
      final result = await estimator(
        (_) => json({
          'foods': [
            {
              'name': 'Grießbrei',
              'portion_name': '100 g',
              'grams': 100,
              'per_100': {'kcal': 110},
            },
            {
              'name': 'Saft',
              'portion_name': '250 ml',
              'grams': 250,
              'is_liquid': true,
              'per_100': {'kcal': 45},
            },
          ],
        }, 200),
      ).estimate('Grießbrei', languageCode: 'de');

      final [porridge, juice] = result.foods;
      expect((porridge.portionName, porridge.portionGrams), (null, null));
      expect((juice.portionName, juice.portionGrams), (null, 250));
    });
  });

  group('errors', () {
    Future<FoodEstimateFailure> failureFor(http.Response response) async {
      try {
        await estimator((_) => response)
            .estimate('Börekstange', languageCode: 'de');
      } on FoodEstimateFailure catch (failure) {
        return failure;
      }
      fail('no failure');
    }

    test('every error code of the contract', () async {
      final expected = <(http.Response, Matcher)>[
        (error(400, 'bad_request'), isA<EstimateServerError>()),
        (error(401, 'attestation_failed'), isA<EstimateServerError>()),
        (error(402, 'budget_exhausted'), isA<EstimateBudgetExhausted>()),
        (error(402, 'pro_required'), isA<EstimateProRequired>()),
        (error(422, 'not_food'), isA<EstimateNotFood>()),
        (error(422, 'refused'), isA<EstimateNotFood>()),
        (error(429, 'ip_limit'), isA<EstimateNetworkLimit>()),
        (error(503, 'unavailable'), isA<EstimateServerError>()),
        (error(504, 'upstream_timeout'), isA<EstimateServerError>()),
        (error(500, 'server_error'), isA<EstimateServerError>()),
        (error(502, 'server_error'), isA<EstimateServerError>()),
      ];
      for (final (response, matcher) in expected) {
        expect(await failureFor(response), matcher, reason: response.body);
      }
    });

    test('the daily limit uses the number of the server', () async {
      final limit = await failureFor(error(429, 'daily_limit', {'limit': 20}));
      expect((limit as EstimateDailyLimit).limit, 20);
      expect(limit.canRetry, isFalse);

      final other = await failureFor(error(429, 'daily_limit', {'limit': 7}));
      expect((other as EstimateDailyLimit).limit, 7);
    });

    test('which failures offer "Nochmal versuchen"', () {
      expect(const EstimateOffline().canRetry, isTrue);
      expect(const EstimateServerError().canRetry, isTrue);
      // Another network (mobile data) can help.
      expect(const EstimateNetworkLimit().canRetry, isTrue);
      expect(const EstimateDailyLimit().canRetry, isFalse);
      expect(const EstimateBudgetExhausted().canRetry, isFalse);
      expect(const EstimateNotFood().canRetry, isFalse);
    });

    test('without a known code the HTTP status decides', () async {
      http.Response html(int status) => http.Response(
        '<html>Bad gateway</html>',
        status,
        headers: {'content-type': 'text/html'},
      );
      expect(await failureFor(html(502)), isA<EstimateServerError>());
      expect(await failureFor(html(413)), isA<EstimateServerError>());
      expect(await failureFor(html(402)), isA<EstimateBudgetExhausted>());
      expect(await failureFor(error(422, 'new_code')), isA<EstimateNotFood>());
      expect(
        await failureFor(error(429, 'new_code')),
        isA<EstimateDailyLimit>(),
      );
    });

    test('an answer that does not fit the contract', () async {
      expect(
        await failureFor(http.Response('not json', 200)),
        isA<EstimateServerError>(),
      );
      expect(
        await failureFor(json({'foods': 'Börek'}, 200)),
        isA<EstimateServerError>(),
      );
      expect(
        await failureFor(
          json({
            'foods': [
              {'name': 'Börek'},
            ],
          }, 200),
        ),
        isA<EstimateServerError>(),
      );
      // An empty list means "nothing to estimate".
      expect(
        await failureFor(json({'foods': <Object>[]}, 200)),
        isA<EstimateNotFood>(),
      );
    });

    test('no connection → offline', () async {
      for (final exception in [
        http.ClientException('Connection refused'),
        const SocketException('Network is unreachable'),
        const HandshakeException('Wi-Fi login page'),
      ]) {
        await expectLater(
          estimator((_) => throw exception)
              .estimate('Börekstange', languageCode: 'de'),
          throwsA(isA<EstimateOffline>()),
        );
      }
    });

    test('no answer in time → server error, without a retry', () async {
      final never = Completer<http.Response>();
      await expectLater(
        estimator(
          (_) => never.future,
          timeout: const Duration(milliseconds: 20),
        ).estimate('Börekstange', languageCode: 'de'),
        throwsA(isA<EstimateServerError>()),
      );
      expect(requests, hasLength(1));
    });

    test('an invalid term is never sent', () async {
      await expectLater(
        estimator((_) => json(okBody, 200)).estimate('B', languageCode: 'de'),
        throwsArgumentError,
      );
      expect(requests, isEmpty);
    });
  });

  group('foodEstimateProvider', () {
    const key = (query: 'Börekstange', languageCode: 'de');

    ProviderContainer containerWith(FakeFoodEstimator fake) =>
        ProviderContainer.test(
          overrides: [foodEstimatorProvider.overrideWithValue(fake)],
        );

    test('asks only on start, once, and keeps the answer', () async {
      final fake = FakeFoodEstimator(result: exampleEstimate);
      final container = containerWith(fake);
      final subscription = container.listen(
        foodEstimateProvider(key),
        (_, _) {},
      );

      expect(subscription.read(), isNull);
      expect(fake.calls, isEmpty);

      await container.read(foodEstimateProvider(key).notifier).start();
      expect(subscription.read()?.value, exampleEstimate);
      expect(fake.calls, [key]);

      // Again: no second request.
      await container.read(foodEstimateProvider(key).notifier).start();
      expect(fake.calls, hasLength(1));

      // Nobody shows it any more: still kept (it was paid for).
      subscription.close();
      await Future<void>.delayed(Duration.zero);
      expect(container.read(foodEstimateProvider(key))?.value, exampleEstimate);
    });

    test('a failure can be retried and is forgotten when not shown', () async {
      final fake = FakeFoodEstimator(failure: const EstimateOffline());
      final container = containerWith(fake);
      final subscription = container.listen(
        foodEstimateProvider(key),
        (_, _) {},
      );

      await container.read(foodEstimateProvider(key).notifier).start();
      expect(subscription.read()?.error, isA<EstimateOffline>());

      fake.failure = null;
      await container.read(foodEstimateProvider(key).notifier).start();
      expect(subscription.read()?.value, exampleEstimate);
      expect(fake.calls, hasLength(2));

      fake.failure = const EstimateNotFood();
      const other = (query: 'Stein', languageCode: 'de');
      final second = container.listen(foodEstimateProvider(other), (_, _) {});
      await container.read(foodEstimateProvider(other).notifier).start();
      expect(second.read()?.error, isA<EstimateNotFood>());
      second.close();
      await Future<void>.delayed(Duration.zero);
      // Shown again later: the button is back.
      expect(container.read(foodEstimateProvider(other)), isNull);
    });
  });
}
