import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../data/database.dart';
import '../pro/pro_status.dart';
import 'recipe.dart';
import 'recipe_generator.dart';

/// A recipe the user saved, with its row id.
typedef SavedRecipe = ({int id, Recipe recipe});

/// The saved recipes of the "Rezepte" tab (table [SavedRecipes]).
class RecipeRepository {
  RecipeRepository(this._db, this._clock);

  final AppDatabase _db;
  final Clock _clock;

  /// All saved recipes, newest first. Rows that cannot be read (should not
  /// happen) are left out.
  Stream<List<SavedRecipe>> watchSaved() {
    final query = _db.select(_db.savedRecipes)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          if (_read(row) case final recipe?) (id: row.id, recipe: recipe),
      ],
    );
  }

  /// One saved recipe; `null` when it was removed (or cannot be read).
  Stream<Recipe?> watchRecipe(int id) {
    final query = _db.select(_db.savedRecipes)..where((t) => t.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _read(row),
    );
  }

  /// The id of the saved copy of [recipe] (same name and content), or
  /// `null` when it is not saved.
  Stream<int?> watchSavedId(Recipe recipe) =>
      _savedCopy(recipe).watchSingleOrNull().map((row) => row?.id);

  SimpleSelectStatement<$SavedRecipesTable, SavedRecipeRow> _savedCopy(
    Recipe recipe,
  ) {
    final json = jsonEncode(recipe.toJson());
    return _db.select(_db.savedRecipes)
      ..where((t) => t.name.equals(recipe.name) & t.json.equals(json))
      ..limit(1);
  }

  /// Saves [recipe]; an identical one that is already saved is kept
  /// instead of adding it twice. Returns the row id.
  Future<int> save(Recipe recipe) {
    return _db.transaction(() async {
      // A plain read: a watched query would wait for the transaction.
      final existing = await _savedCopy(recipe).getSingleOrNull();
      if (existing != null) return existing.id;
      return _db
          .into(_db.savedRecipes)
          .insert(
            SavedRecipesCompanion.insert(
              name: recipe.name,
              json: jsonEncode(recipe.toJson()),
              createdAt: _clock.now(),
            ),
          );
    });
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.savedRecipes)..where((t) => t.id.equals(id))).go();

  Recipe? _read(SavedRecipeRow row) {
    try {
      return Recipe.fromJson(jsonDecode(row.json));
    } on FormatException {
      return null;
    }
  }
}

final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) =>
      RecipeRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

final savedRecipesProvider = StreamProvider.autoDispose<List<SavedRecipe>>(
  (ref) => ref.watch(recipeRepositoryProvider).watchSaved(),
);

final savedRecipeProvider = StreamProvider.autoDispose.family<Recipe?, int>(
  (ref, id) => ref.watch(recipeRepositoryProvider).watchRecipe(id),
);

final savedRecipeIdProvider = StreamProvider.autoDispose.family<int?, Recipe>(
  (ref, recipe) => ref.watch(recipeRepositoryProvider).watchSavedId(recipe),
);

/// The latest suggestions of the AI, for the rest of the session.
///
/// `null` until the user asks; then loading, the recipes, or a failure (a
/// [RecipeFailure]). They are paid for, so they stay while the app runs –
/// also when the tab is left – until the user asks again. The detail page of
/// a suggestion reads it from here.
class RecipeSuggestions extends Notifier<AsyncValue<RecipeIdeas>?> {
  @override
  AsyncValue<RecipeIdeas>? build() {
    remainingToday = null;
    resetAt = null;
    ref.onDispose(() => _generation++);
    return null;
  }

  int _generation = 0;
  DateTime? resetAt;
  bool? wasPro;

  /// How many requests are left today, as far as known (from the last
  /// answer, or 0 after the daily limit).
  int? remainingToday;

  /// Asks the AI for [request]. Does nothing while a request runs.
  Future<void> request(
    RecipeRequest request, {
    required String languageCode,
  }) async {
    if (state is AsyncLoading) return;
    final generation = _generation;
    final db = ref.read(databaseProvider);
    final epoch = db.session;
    final now = ref.read(clockProvider).now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final pro = ref.read(proStatusProvider).value?.pro;
    if (wasPro != pro) {
      remainingToday = null;
      resetAt = null;
    }
    wasPro = pro;
    final generator = ref.read(recipeGeneratorProvider);
    state = const AsyncLoading();
    try {
      final ideas = await generator.suggest(
        request,
        languageCode: languageCode,
      );
      if (!ref.mounted || generation != _generation || db.session != epoch) {
        return;
      }
      remainingToday = ideas.remainingToday;
      resetAt = ideas.resetAt ?? tomorrow;
      state = AsyncData(ideas);
    } on Object catch (error, stack) {
      if (!ref.mounted || generation != _generation || db.session != epoch) {
        return;
      }
      if (error is RecipeDailyLimit) {
        remainingToday = 0;
        resetAt = error.resetAt ?? tomorrow;
      }
      state = AsyncError(
        error is RecipeFailure ? error : const RecipeServerError(),
        stack,
      );
    }
  }
}

final recipeSuggestionsProvider =
    NotifierProvider<RecipeSuggestions, AsyncValue<RecipeIdeas>?>(
      RecipeSuggestions.new,
    );
