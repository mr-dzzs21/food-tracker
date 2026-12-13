import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/app_info.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/recipes/recipe.dart';
import 'package:food_tracker/features/recipes/recipe_generator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

/// A recipe as the server sends it (docs/KI-FOTO.md, "Rezepte").
Map<String, Object?> serverRecipe({String name = 'Linsen-Bowl'}) => {
  'name': name,
  'minutes': 15,
  'grams': 330,
  'ingredients': [
    {'name': 'Rote Linsen', 'grams': 80, 'measure': ''},
    {'name': 'Tomaten', 'grams': 200, 'measure': '2 Tomaten'},
    {'name': 'Naturjoghurt', 'grams': 50, 'measure': ''},
  ],
  'steps': ['Linsen kochen.', 'Tomaten würfeln.', 'Anrichten.'],
  'nutrients': {'kcal': 340, 'protein': 23.4, 'carbs': 49, 'fat': 3.4},
};

List<int> body(Object json) => utf8.encode(jsonEncode(json));

void main() {
  setUp(useInMemoryPreferences);

  group('Recipe', () {
    test('reads the server shape and writes it back unchanged', () {
      final recipe = Recipe.fromJson(serverRecipe())!;
      expect(recipe.name, 'Linsen-Bowl');
      expect(recipe.minutes, 15);
      expect(recipe.grams, 330);
      expect(
        recipe.ingredients[1],
        const RecipeIngredient(
          name: 'Tomaten',
          grams: 200,
          measure: '2 Tomaten',
        ),
      );
      expect(recipe.steps, hasLength(3));
      // Only kcal and the macros are known; the rest stays unknown.
      expect(
        recipe.nutrients,
        const Nutrients(kcal: 340, protein: 23.4, carbs: 49, fat: 3.4),
      );
      final again = Recipe.fromJson(jsonDecode(jsonEncode(recipe.toJson())));
      expect(again, recipe);
    });

    test('per 100 g: the portion divided by its weight', () {
      final recipe = Recipe.fromJson(serverRecipe())!;
      // 340 kcal in 330 g → 103.03 → 103.0; 23.4 g → 7.09 → 7.1.
      expect(
        recipe.per100,
        const Nutrients(kcal: 103, protein: 7.1, carbs: 14.8, fat: 1),
      );
    });

    test('leaves out unreadable ingredients and steps; null without the '
        'essentials', () {
      final cleaned = Recipe.fromJson({
        ...serverRecipe(),
        'ingredients': [
          {'name': '', 'grams': 10},
          {'name': 'Linsen', 'grams': -1},
          {'name': 'Reis', 'grams': 70},
          'Salz',
        ],
        'steps': ['  ', 'Kochen.', 42],
        'minutes': null,
      })!;
      expect(cleaned.ingredients, [
        const RecipeIngredient(name: 'Reis', grams: 70),
      ]);
      expect(cleaned.steps, ['Kochen.']);
      expect(cleaned.minutes, 0);

      expect(Recipe.fromJson({...serverRecipe(), 'name': ' '}), isNull);
      expect(
        Recipe.fromJson({...serverRecipe(), 'nutrients': <String, Object?>{}}),
        isNull,
      );
      expect(
        Recipe.fromJson({...serverRecipe(), 'ingredients': <Object?>[]}),
        isNull,
      );
      expect(
        Recipe.fromJson({...serverRecipe(), 'steps': <Object?>[]}),
        isNull,
      );
      expect(Recipe.fromJson('Rezept'), isNull);
    });

    test('without a weight, the ingredients add up to it', () {
      final recipe = Recipe.fromJson({...serverRecipe(), 'grams': null})!;
      expect(recipe.grams, 330);
    });
  });

  group('RecipeRequest', () {
    test('as JSON: wishes in the order of the chips, by their wire names', () {
      const request = RecipeRequest(
        meal: RecipeMeal.dinner,
        kcal: 650,
        protein: 40,
        goal: RecipeGoal.lose,
        wishes: {RecipeWish.highProtein, RecipeWish.vegetarian},
        note: 'Reis und Eier',
      );
      expect(request.toJson(), {
        'meal': 'dinner',
        'kcal': 650,
        'protein': 40,
        'goal': 'lose',
        'wishes': ['vegetarian', 'high_protein'],
        'note': 'Reis und Eier',
      });
    });
  });

  group('parseRecipeResponse', () {
    test('200: up to three recipes and the requests left', () {
      final ideas = parseRecipeResponse(
        200,
        body({
          'recipes': [
            serverRecipe(name: 'A'),
            {'name': 'kaputt'},
            serverRecipe(name: 'B'),
            serverRecipe(name: 'C'),
            serverRecipe(name: 'D'),
          ],
          'remaining_today': 2,
        }),
      );
      expect(ideas.recipes.map((r) => r.name), ['A', 'B', 'C']);
      expect(ideas.remainingToday, 2);
    });

    test('200 without a usable recipe, or not JSON: server error', () {
      expect(
        () => parseRecipeResponse(200, body({'recipes': <Object?>[]})),
        throwsA(isA<RecipeServerError>()),
      );
      expect(
        () => parseRecipeResponse(200, utf8.encode('<html>')),
        throwsA(isA<RecipeServerError>()),
      );
    });

    test('errors by their code, otherwise by the status', () {
      Object failureOf(int status, Object json) {
        try {
          parseRecipeResponse(status, body(json));
        } on RecipeFailure catch (failure) {
          return failure;
        }
        fail('no failure');
      }

      Map<String, Object?> error(String code, [int? limit]) => {
        'error': {'code': code, 'message': 'x', 'limit': ?limit},
      };
      expect(
        failureOf(429, error('daily_limit', 5)),
        isA<RecipeDailyLimit>().having((f) => f.limit, 'limit', 5),
      );
      expect(failureOf(429, error('ip_limit')), isA<RecipeNetworkLimit>());
      expect(
        failureOf(402, error('budget_exhausted')),
        isA<RecipeBudgetExhausted>(),
      );
      expect(failureOf(402, error('pro_required')), isA<RecipeProRequired>());
      expect(failureOf(422, error('not_food')), isA<RecipeNotPossible>());
      expect(failureOf(422, error('refused')), isA<RecipeNotPossible>());
      expect(
        failureOf(504, error('upstream_timeout')),
        isA<RecipeServerError>(),
      );
      expect(failureOf(429, {'x': 1}), isA<RecipeDailyLimit>());
      expect(failureOf(502, {'x': 1}), isA<RecipeServerError>());
    });
  });

  group('ServerRecipeGenerator', () {
    MealAiServer server(MockClient client) => MealAiServer(
      client: client,
      config: MealAiServerConfig.from(url: 'https://ki.example')!,
      installId: MealAiInstallId(SharedPreferencesAsync(), random: Random(7)),
      appVersion: '0.2.0',
      platform: 'ios',
    );

    test('posts the request as JSON to /v1/recipe-ideas', () async {
      late http.Request sent;
      final generator = ServerRecipeGenerator(
        server(
          MockClient((request) async {
            sent = request;
            return http.Response.bytes(
              body({
                'recipes': [serverRecipe()],
                'remaining_today': 4,
              }),
              200,
            );
          }),
        ),
      );
      const request = RecipeRequest(
        meal: RecipeMeal.lunch,
        kcal: 800,
        protein: 20,
        goal: RecipeGoal.maintain,
      );
      final ideas = await generator.suggest(request, languageCode: 'en');
      expect(ideas.recipes.single.name, 'Linsen-Bowl');
      expect(sent.url.toString(), 'https://ki.example/v1/recipe-ideas');
      expect(sent.headers['Content-Type'], startsWith('application/json'));
      expect(sent.headers['Accept-Language'], 'en');
      expect(jsonDecode(sent.body), request.toJson());
    });

    test('no connection: offline', () async {
      final generator = ServerRecipeGenerator(
        server(MockClient((_) => throw http.ClientException('offline'))),
      );
      await expectLater(
        generator.suggest(
          const RecipeRequest(
            meal: RecipeMeal.lunch,
            kcal: 800,
            protein: 20,
            goal: RecipeGoal.maintain,
          ),
          languageCode: 'de',
        ),
        throwsA(isA<RecipeOffline>()),
      );
    });
  });

  test('the generator follows the AI mode of the build', () {
    ProviderContainer container(MealAiMode mode) => ProviderContainer.test(
      overrides: [
        httpClientProvider.overrideWithValue(offlineClient()),
        sharedPreferencesProvider.overrideWithValue(SharedPreferencesAsync()),
        mealAiModeProvider.overrideWithValue(mode),
        mealAiServerConfigProvider.overrideWithValue(
          MealAiServerConfig.from(url: 'https://ki.example'),
        ),
      ],
    );

    expect(
      container(MealAiMode.off).read(recipeGeneratorProvider).isAvailable,
      isFalse,
    );
    expect(
      container(MealAiMode.demo).read(recipeGeneratorProvider).isDemo,
      isTrue,
    );
    expect(
      container(MealAiMode.server).read(recipeGeneratorProvider),
      isA<ServerRecipeGenerator>(),
    );
  });
}
