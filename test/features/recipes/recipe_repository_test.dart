import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/recipes/recipe_generator.dart';
import 'package:food_tracker/features/recipes/recipe_repository.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late RecipeRepository repository;

  setUp(() {
    db = newTestDatabase();
    now = testNow;
    repository = RecipeRepository(db, Clock(() => now));
  });
  tearDown(() => db.close());

  final [rice, chicken, lentils] = demoRecipes('de');

  test('saves a recipe once and reads it back unchanged', () async {
    final id = await repository.save(rice);
    expect(await repository.save(rice), id);
    expect(await db.select(db.savedRecipes).get(), hasLength(1));
    expect(await repository.watchRecipe(id).first, rice);
    expect(await repository.watchSavedId(rice).first, id);
    expect(await repository.watchSavedId(chicken).first, isNull);
  });

  test('the list: newest first; removing one leaves the others', () async {
    await repository.save(rice);
    now = now.add(const Duration(minutes: 1));
    final second = await repository.save(chicken);
    now = now.add(const Duration(minutes: 1));
    await repository.save(lentils);

    List<String> names(List<SavedRecipe> saved) => [
      for (final item in saved) item.recipe.name,
    ];
    expect(names(await repository.watchSaved().first), [
      lentils.name,
      chicken.name,
      rice.name,
    ]);

    await repository.delete(second);
    expect(names(await repository.watchSaved().first), [
      lentils.name,
      rice.name,
    ]);
    expect(await repository.watchRecipe(second).first, isNull);
  });

  test('a row that cannot be read is left out', () async {
    await db
        .into(db.savedRecipes)
        .insert(
          SavedRecipesCompanion.insert(
            name: 'Kaputt',
            json: 'kein JSON',
            createdAt: testNow,
          ),
        );
    await repository.save(rice);
    expect(await repository.watchSaved().first, hasLength(1));
  });
}
