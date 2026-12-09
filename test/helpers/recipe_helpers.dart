import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:food_tracker/features/recipes/recipe.dart';
import 'package:food_tracker/features/recipes/recipe_generator.dart';

/// A recipe AI for tests: records every request and answers with [ideas]
/// (by default the test AI's three examples and 4 requests left), or throws
/// [failure]. While [gate] is set, the answer waits for it.
class FakeRecipeGenerator extends RecipeGenerator {
  FakeRecipeGenerator({this.ideas, this.failure, this.demo = false});

  RecipeIdeas? ideas;
  RecipeFailure? failure;
  Completer<void>? gate;
  final bool demo;

  final requests = <RecipeRequest>[];
  final languages = <String>[];

  @override
  bool get isDemo => demo;

  @override
  Future<RecipeIdeas> suggest(
    RecipeRequest request, {
    required String languageCode,
  }) async {
    requests.add(request);
    languages.add(languageCode);
    final gate = this.gate;
    if (gate != null) await gate.future;
    final failure = this.failure;
    if (failure != null) throw failure;
    return ideas ??
        RecipeIdeas(recipes: demoRecipes(languageCode), remainingToday: 4);
  }
}

/// Outside the class: a member called `override` would hide the
/// `@override` annotation inside it.
extension FakeRecipeGeneratorOverride on FakeRecipeGenerator {
  Override get override => recipeGeneratorProvider.overrideWithValue(this);
}
