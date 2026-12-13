import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/app_info.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/photo/server_meal_recognizer.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 0xFF, 0xD9]);

/// An answer of the server as in docs/KI-FOTO.md.
const okBody = {
  'items': [
    {
      'name': 'Chicken-Burger',
      'kind': 'dish',
      'grams': 220,
      'min_grams': 180,
      'max_grams': 260,
      'confidence': 'medium',
      'is_liquid': false,
      'per_100': {
        'kcal': 245,
        'protein': 13,
        'carbs': 22,
        'sugar': 4,
        'fat': 11,
        'salt': 1.1,
      },
      'x': 0.4,
      'y': 0.62,
    },
    {
      'name': 'Eistee',
      'kind': 'food',
      'grams': 330,
      'min_grams': 300,
      'max_grams': 400,
      'confidence': 'high',
      'is_liquid': true,
      'per_100': {
        'kcal': 27,
        'protein': 0,
        'carbs': 6.5,
        'sugar': 6.4,
        'fat': 0,
        'salt': 0.01,
      },
    },
  ],
  'remaining_today': 4,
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

  ServerMealRecognizer recognizer(
    FutureOr<http.Response> Function(http.Request request) answer, {
    String? appKey,
    Duration timeout = ServerMealRecognizer.totalTimeout,
  }) => ServerMealRecognizer(
    MealAiServer(
      client: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
      config: MealAiServerConfig.from(
        url: 'https://meal-ai.example.workers.dev',
        appKey: appKey ?? '',
      )!,
      installId: MealAiInstallId(preferences, random: Random(7)),
      appVersion: '0.2.0',
      platform: 'ios',
    ),
    timeout: timeout,
  );

  group('configuration', () {
    test('MEAL_AI=server turns the server on (exactly that word)', () {
      expect(mealAiModeFrom('server'), MealAiMode.server);
      expect(mealAiModeFrom('Server'), MealAiMode.off);
    });

    test('needs an https address; the path is always the endpoint', () {
      expect(MealAiServerConfig.from(url: ''), isNull);
      expect(MealAiServerConfig.from(url: 'meal-ai.example'), isNull);
      expect(MealAiServerConfig.from(url: 'http://meal-ai.example'), isNull);
      expect(
        MealAiServerConfig.from(url: ' https://meal-ai.example/ ')!.endpoint,
        Uri.parse('https://meal-ai.example/v1/meal-recognition'),
      );
      expect(
        MealAiServerConfig.from(
          url: 'https://meal-ai.example/v1/meal-recognition?x=1',
        )!.endpoint.toString(),
        'https://meal-ai.example/v1/meal-recognition',
      );
      expect(
        MealAiServerConfig.from(url: 'https://a.example', appKey: ' ')!.appKey,
        isNull,
      );
      // "Mit KI schätzen" in the search uses the same server.
      expect(
        MealAiServerConfig.from(url: 'https://meal-ai.example:8443/x')!
            .foodEstimateEndpoint
            .toString(),
        'https://meal-ai.example:8443/v1/food-estimate',
      );
    });

    test('the provider builds the server recognizer only with a URL', () {
      final withUrl = ProviderContainer(
        overrides: [
          mealAiModeProvider.overrideWithValue(MealAiMode.server),
          mealAiServerConfigProvider.overrideWithValue(
            MealAiServerConfig.from(url: 'https://meal-ai.example'),
          ),
          httpClientProvider.overrideWithValue(offlineClient()),
          sharedPreferencesProvider.overrideWithValue(preferences),
        ],
      );
      addTearDown(withUrl.dispose);
      final server = withUrl.read(mealRecognizerProvider);
      expect(server, isA<ServerMealRecognizer>());
      expect(server.isAvailable, isTrue);
      expect(server.isDemo, isFalse);

      final withoutUrl = ProviderContainer(
        overrides: [mealAiModeProvider.overrideWithValue(MealAiMode.server)],
      );
      addTearDown(withoutUrl.dispose);
      // Built without --dart-define=MEAL_AI_URL: no AI, no "Foto" button.
      expect(
        withoutUrl.read(mealRecognizerProvider),
        isA<NotConfiguredMealRecognizer>(),
      );
    });
  });

  group('a successful answer', () {
    test('sends exactly the contract: JPEG body and the headers', () async {
      await recognizer((_) => json(okBody, 200))
          .recognize(photo, languageCode: 'de');

      final request = requests.single;
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://meal-ai.example.workers.dev/v1/meal-recognition',
      );
      expect(request.bodyBytes, photo);
      expect(request.headers['Content-Type'], 'image/jpeg');
      expect(request.headers['Accept-Language'], 'de');
      expect(request.headers['X-App-Version'], '0.2.0');
      expect(request.headers['X-Platform'], 'ios');
      expect(isUuid(request.headers['X-Install-Id']!), isTrue);
      expect(request.headers.containsKey('X-App-Key'), isFalse);
      expect(request.headers.containsKey('X-Attestation'), isFalse);
    });

    test('reads items with kind and estimate, and the photos left', () async {
      final result = await recognizer((_) => json(okBody, 200))
          .recognize(photo, languageCode: 'de');

      expect(result.remainingToday, 4);
      final [burger, tea] = result.items;
      expect(burger.name, 'Chicken-Burger');
      expect(burger.kind, RecognizedKind.dish);
      expect((burger.grams, burger.minGrams, burger.maxGrams), (220, 180, 260));
      expect(burger.confidence, RecognitionConfidence.medium);
      expect(burger.isLiquid, isFalse);
      expect(
        burger.per100,
        const Nutrients(
          kcal: 245,
          protein: 13,
          carbs: 22,
          sugars: 4,
          fat: 11,
          salt: 1.1,
        ),
      );
      // Not part of the estimate: unknown, not 0.
      expect(burger.per100!.saturatedFat, isNull);
      expect(burger.per100!.fibre, isNull);
      expect(tea.kind, RecognizedKind.food);
      expect(tea.isLiquid, isTrue);
      expect(tea.confidence, RecognitionConfidence.high);
      // Where on the photo: for a label on the food; none from an older
      // server.
      expect(burger.position, const Offset(0.4, 0.62));
      expect(tea.position, isNull);
    });

    test('a position needs both numbers and stays on the photo', () async {
      // The burger of [okBody] without its place, then [extra].
      Map<String, Object?> item(Map<String, Object?> extra) {
        final burger =
            {...(okBody['items']! as List).first as Map<String, Object?>}
              ..remove('x')
              ..remove('y');
        return {...burger, ...extra};
      }

      final result = await recognizer(
        (_) => json({
          'items': [
            item({'x': 1.5, 'y': -0.1}),
            item({'x': 0.3}),
            item({'x': 'links', 'y': 0.5}),
          ],
        }, 200),
      ).recognize(photo, languageCode: 'de');
      expect(result.items.map((i) => i.position), [
        const Offset(1, 0),
        null,
        null,
      ]);
    });

    test('keeps one install id, sends English and the app key', () async {
      final ai = recognizer((_) => json(okBody, 200), appKey: 'key-123');
      await ai.recognize(photo, languageCode: 'en');
      await ai.recognize(photo, languageCode: 'en');

      expect(requests[0].headers['Accept-Language'], 'en');
      expect(requests[0].headers['X-App-Key'], 'key-123');
      final id = requests[0].headers['X-Install-Id'];
      expect(requests[1].headers['X-Install-Id'], id);
      expect(await preferences.getString(MealAiInstallId.key), id);

      // "Alle Daten löschen" clears the settings: the next photo gets a new id.
      await preferences.clear();
      await ai.recognize(photo, languageCode: 'en');
      expect(requests[2].headers['X-Install-Id'], isNot(id));
    });

    test('puts amounts in order and skips unreadable items', () async {
      final result = await recognizer(
        (_) => json({
          'items': [
            {'name': 'Apfel', 'grams': 150, 'min_grams': 200, 'max_grams': 90},
            {'name': '', 'grams': 100},
            {'name': 'Brot', 'grams': 'viel'},
            'Wasser',
          ],
        }, 200),
      ).recognize(photo, languageCode: 'de');

      final apple = result.items.single;
      expect((apple.minGrams, apple.grams, apple.maxGrams), (150, 150, 150));
      expect(apple.confidence, RecognitionConfidence.low);
      expect(apple.kind, RecognizedKind.food);
      expect(apple.per100, isNull);
      expect(result.remainingToday, isNull);
    });
  });

  group('errors', () {
    Future<MealPhotoFailure> failureFor(http.Response response) async {
      try {
        await recognizer((_) => response).recognize(photo, languageCode: 'de');
      } on MealPhotoFailure catch (failure) {
        return failure;
      }
      fail('no failure');
    }

    test('every error code of the contract', () async {
      final expected = <(http.Response, Matcher)>[
        (error(400, 'bad_request'), isA<UnreadablePhoto>()),
        (error(401, 'attestation_failed'), isA<MealAiServerError>()),
        (error(402, 'budget_exhausted'), isA<MonthlyBudgetExhausted>()),
        (error(402, 'pro_required'), isA<MealAiProRequired>()),
        (error(413, 'too_large'), isA<UnreadablePhoto>()),
        (error(422, 'not_food'), isA<NoFoodOnPhoto>()),
        (error(422, 'refused'), isA<NoFoodOnPhoto>()),
        (error(503, 'unavailable'), isA<MealAiServerError>()),
        (error(504, 'upstream_timeout'), isA<MealAiTimeout>()),
        (error(500, 'server_error'), isA<MealAiServerError>()),
        (error(502, 'server_error'), isA<MealAiServerError>()),
      ];
      for (final (response, matcher) in expected) {
        expect(await failureFor(response), matcher, reason: response.body);
      }
    });

    test('the daily limit uses the number of the server', () async {
      final seven = await failureFor(error(429, 'daily_limit', {'limit': 7}));
      expect(seven, isA<DailyPhotoLimitReached>());
      expect((seven as DailyPhotoLimitReached).limit, 7);

      final network = await failureFor(error(429, 'ip_limit'));
      expect((network as DailyPhotoLimitReached).limit, 5);
    });

    test('without a known code the HTTP status decides', () async {
      http.Response html(int status) => http.Response(
        '<html>Bad gateway</html>',
        status,
        headers: {'content-type': 'text/html'},
      );
      expect(await failureFor(html(502)), isA<MealAiServerError>());
      expect(await failureFor(html(504)), isA<MealAiTimeout>());
      expect(await failureFor(html(404)), isA<MealAiServerError>());
      expect(await failureFor(html(413)), isA<UnreadablePhoto>());
      expect(
        await failureFor(error(429, 'new_code')),
        isA<DailyPhotoLimitReached>(),
      );
      expect(await failureFor(error(302, 'moved')), isA<MealAiServerError>());
    });

    test('an answer that does not fit the contract', () async {
      expect(
        await failureFor(http.Response('not json', 200)),
        isA<MealAiServerError>(),
      );
      expect(
        await failureFor(json({'items': 'Burger'}, 200)),
        isA<MealAiServerError>(),
      );
      expect(await failureFor(json(['Burger'], 200)), isA<MealAiServerError>());
      expect(
        await failureFor(
          json({
            'items': [
              {'name': 'Burger'},
            ],
          }, 200),
        ),
        isA<MealAiServerError>(),
      );
      // An empty list means "no food".
      expect(
        await failureFor(json({'items': <Object>[]}, 200)),
        isA<NoFoodOnPhoto>(),
      );
    });

    test('no connection → offline', () async {
      for (final exception in [
        http.ClientException('Connection refused'),
        const SocketException('Network is unreachable'),
        const HandshakeException('Wi-Fi login page'),
      ]) {
        await expectLater(
          recognizer((_) => throw exception)
              .recognize(photo, languageCode: 'de'),
          throwsA(isA<MealAiOffline>()),
        );
      }
    });

    test('no answer in time → timeout, without a retry', () async {
      final never = Completer<http.Response>();
      await expectLater(
        recognizer(
          (_) => never.future,
          timeout: const Duration(milliseconds: 20),
        ).recognize(photo, languageCode: 'de'),
        throwsA(isA<MealAiTimeout>()),
      );
      expect(requests, hasLength(1));
    });

    test('the contract times', () {
      expect(ServerMealRecognizer.totalTimeout, const Duration(seconds: 30));
      expect(connectTimeout, const Duration(seconds: 10));
    });
  });

  test('install ids are random UUIDs of version 4', () {
    final random = Random(1);
    final ids = {for (var i = 0; i < 50; i++) randomUuidV4(random)};
    expect(ids, hasLength(50));
    for (final id in ids) {
      expect(isUuid(id), isTrue, reason: id);
      expect(id[14], '4');
      expect('89ab'.contains(id[19]), isTrue, reason: id);
    }
  });
}
