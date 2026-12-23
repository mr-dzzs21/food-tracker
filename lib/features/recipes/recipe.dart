import 'package:flutter/foundation.dart';

import '../products/nutrients.dart';

/// One ingredient of a recipe: the amount for one portion.
@immutable
class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.grams,
    this.measure = '',
  });

  final String name;

  /// Weight as it goes into the pan (ml for liquids).
  final double grams;

  /// A household amount ("2 Eier", "1 EL"), or empty.
  final String measure;

  Map<String, Object?> toJson() => {
    'name': name,
    'grams': grams,
    'measure': measure,
  };

  /// `null` without a name or a positive weight.
  static RecipeIngredient? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final name = json['name'];
    final grams = json['grams'];
    if (name is! String || name.trim().isEmpty) return null;
    if (grams is! num || !grams.isFinite || grams <= 0) return null;
    final measure = json['measure'];
    return RecipeIngredient(
      name: name.trim(),
      grams: grams.toDouble(),
      measure: measure is String ? measure.trim() : '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecipeIngredient &&
      other.name == name &&
      other.grams == grams &&
      other.measure == measure;

  @override
  int get hashCode => Object.hash(name, grams, measure);
}

/// A recipe for one portion, from the AI ("Rezepte").
///
/// The server adds up [nutrients] from the ingredients (the AI only gives
/// values per 100 g of each ingredient), so they are an estimate: the app
/// says "KI-Schätzung". Only kcal, protein, carbs and fat are known; the
/// other nutrients stay `null` (unknown), never 0.
///
/// The JSON is the server's (docs/KI-FOTO.md, "Rezepte"); saved recipes
/// are stored in the same shape.
@immutable
class Recipe {
  const Recipe({
    required this.name,
    required this.minutes,
    required this.grams,
    required this.ingredients,
    required this.steps,
    required this.nutrients,
  });

  final String name;

  /// Total time in minutes; 0 when unknown.
  final int minutes;

  /// The weight of the portion: all ingredients together.
  final double grams;

  final List<RecipeIngredient> ingredients;
  final List<String> steps;

  /// The whole portion.
  final Nutrients nutrients;

  /// [nutrients] per 100 g, to store the recipe as a food when it is
  /// logged ("Gekocht – eintragen").
  Nutrients get per100 {
    double? per100g(double? value) => value == null || grams <= 0
        ? null
        : (value * 100 / grams * 10).roundToDouble() / 10;
    return Nutrients(
      kcal: per100g(nutrients.kcal),
      protein: per100g(nutrients.protein),
      carbs: per100g(nutrients.carbs),
      fat: per100g(nutrients.fat),
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'minutes': minutes,
    'grams': grams,
    'ingredients': [for (final item in ingredients) item.toJson()],
    'steps': steps,
    'nutrients': {
      'kcal': nutrients.kcal,
      'protein': nutrients.protein,
      'carbs': nutrients.carbs,
      'fat': nutrients.fat,
    },
  };

  /// `null` when the JSON is not a usable recipe: no name, no kcal, no
  /// readable ingredient or no step. Unreadable ingredients and steps are
  /// left out.
  static Recipe? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final name = json['name'];
    final values = json['nutrients'];
    if (name is! String || name.trim().isEmpty) return null;
    if (values is! Map<String, Object?>) return null;
    double? value(String key) => switch (values[key]) {
      final num number when number.isFinite && number >= 0 => number.toDouble(),
      _ => null,
    };
    final kcal = value('kcal');
    if (kcal == null) return null;
    final ingredients = [
      if (json['ingredients'] case final List<Object?> list)
        for (final item in list) ?RecipeIngredient.fromJson(item),
    ];
    final steps = [
      if (json['steps'] case final List<Object?> list)
        for (final step in list)
          if (step is String && step.trim().isNotEmpty) step.trim(),
    ];
    if (ingredients.isEmpty || steps.isEmpty) return null;
    final grams = switch (json['grams']) {
      final num number when number.isFinite && number > 0 => number.toDouble(),
      _ => ingredients.fold<double>(0, (sum, item) => sum + item.grams),
    };
    final minutes = switch (json['minutes']) {
      final num number when number.isFinite && number > 0 => number.round(),
      _ => 0,
    };
    return Recipe(
      name: name.trim(),
      minutes: minutes,
      grams: grams,
      ingredients: ingredients,
      steps: steps,
      nutrients: Nutrients(
        kcal: kcal,
        protein: value('protein'),
        carbs: value('carbs'),
        fat: value('fat'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Recipe &&
      other.name == name &&
      other.minutes == minutes &&
      other.grams == grams &&
      listEquals(other.ingredients, ingredients) &&
      listEquals(other.steps, steps) &&
      other.nutrients == nutrients;

  @override
  int get hashCode => Object.hash(
    name,
    minutes,
    grams,
    Object.hashAll(ingredients),
    Object.hashAll(steps),
    nutrients,
  );
}

/// The kind of meal a recipe is for. The app's own meal names never leave
/// the phone: own meals are sent as the kind that fits their time.
enum RecipeMeal { breakfast, lunch, dinner, snack }

/// The user's goal, coarse.
enum RecipeGoal { lose, maintain, gain }

/// The wishes offered as chips, in this order.
enum RecipeWish {
  vegetarian('vegetarian'),
  quick('quick'),
  highProtein('high_protein');

  const RecipeWish(this.wireName);

  /// The name in the request.
  final String wireName;
}

/// Longest note ("Ich hab noch Reis und Eier"), in characters.
const maxRecipeNoteLength = 120;

/// Fallback for older servers without a limit in a quota failure.
const recipeDailyLimit = 3;

/// What the app asks the server for: everything the AI gets.
@immutable
class RecipeRequest {
  const RecipeRequest({
    required this.meal,
    required this.kcal,
    required this.protein,
    required this.goal,
    this.wishes = const {},
    this.note = '',
  });

  final RecipeMeal meal;

  /// Target for one portion (the server allows 100–1500).
  final int kcal;

  /// Protein target for one portion in g; 0 = none (the server allows
  /// 0–200).
  final int protein;

  final RecipeGoal goal;
  final Set<RecipeWish> wishes;

  /// Trimmed, at most [maxRecipeNoteLength] characters; may be empty.
  final String note;

  Map<String, Object?> toJson() => {
    'meal': meal.name,
    'kcal': kcal,
    'protein': protein,
    'goal': goal.name,
    'wishes': [
      for (final wish in RecipeWish.values)
        if (wishes.contains(wish)) wish.wireName,
    ],
    'note': note,
  };

  @override
  bool operator ==(Object other) =>
      other is RecipeRequest &&
      other.meal == meal &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.goal == goal &&
      setEquals(other.wishes, wishes) &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
    meal,
    kcal,
    protein,
    goal,
    Object.hashAllUnordered(wishes),
    note,
  );
}

/// The answer to a [RecipeRequest].
@immutable
class RecipeIdeas {
  const RecipeIdeas({
    required this.recipes,
    this.remainingToday,
    this.resetAt,
    this.limitToday,
  });
  final DateTime? resetAt;
  final int? limitToday;

  /// 1–3 recipes.
  final List<Recipe> recipes;

  /// Requests left today, if the server said so.
  final int? remainingToday;
}

/// Why no recipes came. The page shows a text for each.
sealed class RecipeFailure implements Exception {
  const RecipeFailure();
}

/// No connection.
class RecipeOffline extends RecipeFailure {
  const RecipeOffline();
}

/// The server or the AI failed, or took too long: try again.
class RecipeServerError extends RecipeFailure {
  const RecipeServerError();
}

/// Today's recipe requests of this phone are used up.
class RecipeDailyLimit extends RecipeFailure {
  const RecipeDailyLimit({required this.limit, this.resetAt});

  final DateTime? resetAt;

  final int limit;
}

/// Today's recipe requests of this network are used up.
class RecipeNetworkLimit extends RecipeFailure {
  const RecipeNetworkLimit();
}

/// The monthly budget of the AI is spent.
class RecipeBudgetExhausted extends RecipeFailure {
  const RecipeBudgetExhausted();
}

/// The free AI actions of this device are used up: Mealtrack AI Pro is needed.
class RecipeProRequired extends RecipeFailure {
  const RecipeProRequired();
}

/// No recipe fits (the note asked for something that is no food).
class RecipeNotPossible extends RecipeFailure {
  const RecipeNotPossible();
}

/// This build has no AI.
class RecipeNotConfigured extends RecipeFailure {
  const RecipeNotConfigured();
}
