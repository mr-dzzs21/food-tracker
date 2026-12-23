import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../photo/meal_ai_server.dart';
import '../photo/meal_recognizer.dart';
import '../products/nutrients.dart';
import 'recipe.dart';

/// Thinks up recipes that fit the rest of the user's day ("Rezepte").
///
/// The real one is [ServerRecipeGenerator]; the test AI
/// ([DemoRecipeGenerator]) always answers the same three examples. A build
/// without AI has [NotConfiguredRecipeGenerator]: only saved recipes remain visible.
abstract class RecipeGenerator {
  const RecipeGenerator();

  /// False when this build has no AI.
  bool get isAvailable => true;

  /// The test AI: the tab says "Test-KI".
  bool get isDemo => false;

  /// Three recipes for [request], written in [languageCode] ("de" or
  /// "en"). Throws a [RecipeFailure].
  Future<RecipeIdeas> suggest(
    RecipeRequest request, {
    required String languageCode,
  });
}

/// A build without AI. Never sends anything.
class NotConfiguredRecipeGenerator extends RecipeGenerator {
  const NotConfiguredRecipeGenerator();

  @override
  bool get isAvailable => false;

  @override
  Future<RecipeIdeas> suggest(
    RecipeRequest request, {
    required String languageCode,
  }) => Future.error(const RecipeNotConfigured());
}

/// The test AI: ignores the request and always answers the same three
/// recipes (values added up from typical values per 100 g, like the server
/// does).
class DemoRecipeGenerator extends RecipeGenerator {
  const DemoRecipeGenerator({this.delay = const Duration(milliseconds: 1500)});

  final Duration delay;

  @override
  bool get isDemo => true;

  @override
  Future<RecipeIdeas> suggest(
    RecipeRequest request, {
    required String languageCode,
  }) async {
    await Future<void>.delayed(delay);
    return RecipeIdeas(recipes: demoRecipes(languageCode));
  }
}

/// The examples of [DemoRecipeGenerator] in [languageCode].
List<Recipe> demoRecipes(String languageCode) {
  final en = languageCode == 'en';
  return [
    Recipe(
      name: en ? 'Vegetable egg fried rice' : 'Gemüse-Eier-Reis',
      minutes: 20,
      grams: 350,
      ingredients: [
        RecipeIngredient(name: en ? 'Rice' : 'Reis', grams: 70),
        RecipeIngredient(
          name: en ? 'Eggs' : 'Eier',
          grams: 120,
          measure: en ? '2 eggs' : '2 Eier',
        ),
        RecipeIngredient(
          name: en ? 'Bell pepper' : 'Paprika',
          grams: 150,
          measure: en ? '1 pepper' : '1 Paprika',
        ),
        RecipeIngredient(
          name: en ? 'Rapeseed oil' : 'Rapsöl',
          grams: 10,
          measure: en ? '1 tbsp' : '1 EL',
        ),
      ],
      steps: en
          ? const [
              'Cook the rice.',
              'Dice the pepper and fry it in the oil.',
              'Add the eggs, let them set and mix with the rice.',
            ]
          : const [
              'Reis kochen.',
              'Paprika würfeln und im Öl anbraten.',
              'Eier dazugeben, stocken lassen und mit dem Reis mischen.',
            ],
      nutrients: const Nutrients(
        kcal: 566,
        protein: 22,
        carbs: 64.2,
        fat: 24.1,
      ),
    ),
    Recipe(
      name: en ? 'Chicken and broccoli pan' : 'Hähnchen-Brokkoli-Pfanne',
      minutes: 25,
      grams: 410,
      ingredients: [
        RecipeIngredient(
          name: en ? 'Chicken breast' : 'Hähnchenbrust',
          grams: 150,
        ),
        RecipeIngredient(name: en ? 'Broccoli' : 'Brokkoli', grams: 200),
        RecipeIngredient(
          name: en ? 'Wholegrain rice' : 'Vollkornreis',
          grams: 50,
        ),
        RecipeIngredient(
          name: en ? 'Olive oil' : 'Olivenöl',
          grams: 10,
          measure: en ? '1 tbsp' : '1 EL',
        ),
      ],
      steps: en
          ? const [
              'Cook the rice.',
              'Fry the chicken in the oil.',
              'Add the broccoli and cook until tender.',
            ]
          : const [
              'Reis kochen.',
              'Hähnchen im Öl anbraten.',
              'Brokkoli dazugeben und garen.',
            ],
      nutrients: const Nutrients(
        kcal: 498,
        protein: 44.3,
        carbs: 45,
        fat: 14.5,
      ),
    ),
    Recipe(
      name: en ? 'Red lentil bowl' : 'Rote-Linsen-Bowl',
      minutes: 15,
      grams: 330,
      ingredients: [
        RecipeIngredient(name: en ? 'Red lentils' : 'Rote Linsen', grams: 80),
        RecipeIngredient(
          name: en ? 'Tomatoes' : 'Tomaten',
          grams: 200,
          measure: en ? '2 tomatoes' : '2 Tomaten',
        ),
        RecipeIngredient(
          name: en ? 'Natural yoghurt' : 'Naturjoghurt',
          grams: 50,
        ),
      ],
      steps: en
          ? const [
              'Cook the lentils for 10 minutes.',
              'Dice the tomatoes.',
              'Serve everything with the yoghurt.',
            ]
          : const [
              'Linsen 10 Minuten kochen.',
              'Tomaten würfeln.',
              'Alles mit dem Joghurt anrichten.',
            ],
      nutrients: const Nutrients(kcal: 340, protein: 23.4, carbs: 49, fat: 3.4),
    ),
  ];
}

/// Asks the app's server (the same as KI-Foto, see [MealAiServer]), which
/// asks Claude. Contract: docs/KI-FOTO.md (`POST /v1/recipe-ideas`). No
/// automatic retry; every error becomes a [RecipeFailure].
class ServerRecipeGenerator extends RecipeGenerator {
  ServerRecipeGenerator(this.server, {this.timeout = totalTimeout});

  /// The whole request. Writing three recipes takes the AI much longer
  /// than a photo (the server waits up to 55 s for it).
  static const totalTimeout = Duration(seconds: 65);

  final MealAiServer server;
  final Duration timeout;

  @override
  Future<RecipeIdeas> suggest(
    RecipeRequest request, {
    required String languageCode,
  }) async {
    try {
      final response = await server.post(
        server.config.recipeEndpoint,
        contentType: 'application/json',
        body: utf8.encode(jsonEncode(request.toJson())),
        languageCode: languageCode,
        timeout: timeout,
      );
      return parseRecipeResponse(response.statusCode, response.bodyBytes);
    } on MealAiConnectionFailure catch (failure) {
      // Took too long: for the user "something went wrong, try again".
      throw failure.timedOut
          ? const RecipeServerError()
          : const RecipeOffline();
    }
  }
}

/// At most this many recipes are shown (the contract sends 1–3).
const maxRecipeIdeas = 3;

/// The recipes in a server answer, or the matching [RecipeFailure]
/// (thrown). Answers the app cannot read are a [RecipeServerError].
RecipeIdeas parseRecipeResponse(int status, List<int> body) {
  final json = decodeMealAiJson(body);
  if (status == 200) {
    final list = json?['recipes'];
    if (list is! List<Object?>) throw const RecipeServerError();
    final recipes = [for (final item in list) ?Recipe.fromJson(item)];
    if (recipes.isEmpty) throw const RecipeServerError();
    final remaining = json?['remaining_today'];
    return RecipeIdeas(
      recipes: recipes.take(maxRecipeIdeas).toList(),
      resetAt: switch (json?['reset_at']) {
        final String value => DateTime.tryParse(value),
        _ => null,
      },
      limitToday: switch (json?['limit_today']) {
        final int limit when limit > 0 => limit,
        _ => null,
      },
      remainingToday: remaining is num && remaining >= 0
          ? remaining.toInt()
          : null,
    );
  }
  final (:code, :limit, reason: _) = readMealAiError(json);
  final error = recipeFailureForError(status, code, limit: limit);
  if ((error, json?['error']) case (
    RecipeDailyLimit(:final limit),
    {'reset_at': final String date},
  )) {
    throw RecipeDailyLimit(limit: limit, resetAt: DateTime.tryParse(date));
  }
  throw error;
}

/// The failure for an error answer of the server: by its `code` (the
/// contract's table in docs/KI-FOTO.md), or by the HTTP status when there is
/// no known code (for example an HTML error page of Cloudflare).
RecipeFailure recipeFailureForError(int status, String? code, {int? limit}) {
  return switch (code) {
    'daily_limit' => RecipeDailyLimit(limit: limit ?? recipeDailyLimit),
    'ip_limit' => const RecipeNetworkLimit(),
    'budget_exhausted' => const RecipeBudgetExhausted(),
    'pro_required' => const RecipeProRequired(),
    'not_food' || 'refused' => const RecipeNotPossible(),
    'bad_request' ||
    'attestation_failed' ||
    'unavailable' ||
    'upstream_timeout' ||
    'server_error' => const RecipeServerError(),
    _ => switch (status) {
      402 => const RecipeBudgetExhausted(),
      422 => const RecipeNotPossible(),
      429 => RecipeDailyLimit(limit: limit ?? recipeDailyLimit),
      _ => const RecipeServerError(),
    },
  };
}

/// The generator of this build: follows the KI-Foto mode
/// ([mealAiModeProvider]). Tests override it.
final recipeGeneratorProvider = Provider<RecipeGenerator>(
  (ref) => switch (ref.watch(mealAiModeProvider)) {
    MealAiMode.off => const NotConfiguredRecipeGenerator(),
    MealAiMode.demo => const DemoRecipeGenerator(),
    MealAiMode.server => switch (ref.watch(mealAiServerProvider)) {
      null => const NotConfiguredRecipeGenerator(),
      final server => ServerRecipeGenerator(server),
    },
  },
);
