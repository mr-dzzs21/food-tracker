import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/photo/food_choice.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/products/off_client.dart';
import 'package:food_tracker/features/products/product_repository.dart';
import 'package:food_tracker/features/products/simple_foods.dart';

import '../../helpers/pump_app.dart';

final simpleFoods = SimpleFoodIndex(const [
  SimpleFood(
    order: 1,
    key: 'nudeln-gekocht',
    nameDe: 'Nudeln gekocht',
    nameEn: 'Pasta, cooked',
    synonymsDe: ['Spaghetti', 'Pasta'],
    nutrients: Nutrients(kcal: 146),
    blsCode: 'E480032',
  ),
  SimpleFood(
    order: 2,
    key: 'spaghetti-bolognese',
    nameDe: 'Spaghetti Bolognese',
    nameEn: 'Spaghetti bolognese',
    nutrients: Nutrients(kcal: 156),
    portionGrams: 350,
    portionDe: '1 Teller',
    portionEn: '1 plate',
    blsCode: 'X740433',
  ),
  SimpleFood(
    order: 3,
    key: 'wasser',
    nameDe: 'Wasser',
    nameEn: 'Water',
    nutrients: Nutrients(kcal: 0),
    isLiquid: true,
    blsCode: 'N110000',
  ),
]);

final basicFoods = BasicFoodIndex(const [
  BasicFood(
    code: 'M306400',
    nameDe: 'Parmesan mind. 30 % Fett i. Tr.',
    nameEn: 'Parmesan cheese min. 30 % fat in dry matter',
    nutrients: Nutrients(kcal: 391),
  ),
  BasicFood(
    code: 'X740433',
    nameDe: 'Eierteigwaren mit Bologneser Sauce',
    nameEn: 'Egg pasta with Bolognese (minced meat sauce)',
    nutrients: Nutrients(kcal: 164),
  ),
]);

/// The AI's estimate for a bruschetta-like dish.
const estimate = Nutrients(
  kcal: 190,
  protein: 5.5,
  carbs: 26,
  sugars: 3,
  fat: 7,
  salt: 0.9,
);

void main() {
  FoodChoice? match(
    String name, {
    String language = 'de',
    RecognizedKind kind = RecognizedKind.food,
    Nutrients? per100,
    bool isLiquid = false,
  }) => matchRecognizedFood(
    RecognizedFood(
      name: name,
      grams: 100,
      minGrams: 80,
      maxGrams: 120,
      kind: kind,
      per100: per100,
      isLiquid: isLiquid,
    ),
    languageCode: language,
    simpleFoods: simpleFoods,
    basicFoods: basicFoods,
  );

  test('the simple list comes first: the whole dish, not just "Spaghetti"', () {
    final choice = match('Spaghetti Bolognese');
    expect(choice, isA<SimpleFoodChoice>());
    expect(choice!.nameFor('de'), 'Spaghetti Bolognese');
    expect(choice.kcal, 156);
    expect(choice.portionGrams, 350);
  });

  test('not in the simple list → the BLS', () {
    final choice = match('Parmesan mind. 30 % Fett i. Tr.');
    expect(choice, isA<BasicFoodChoice>());
    expect(choice!.nameFor('de'), 'Parmesan mind. 30 % Fett i. Tr.');
    expect(choice.portionGrams, isNull);
  });

  test('nothing fits and no estimate → null (the user chooses)', () {
    expect(match('Gemischter Salat'), isNull);
    expect(match(''), isNull);
    // An estimate without calories is no estimate.
    expect(match('Gemischter Salat', per100: const Nutrients(fat: 3)), isNull);
  });

  test('nothing fits → the AI estimate, marked as such', () {
    final choice = match('Bruschetta', per100: estimate, isLiquid: false);
    expect(choice, isA<AiEstimateChoice>());
    expect(choice!.nameFor('de'), 'Bruschetta');
    expect(choice.kcal, 190);
    expect(choice.isEstimate, isTrue);
    expect(choice.portionGrams, isNull);
    // An incomplete name or a conflicting energy value cannot select cheese.
    expect(match('Parmesan', per100: estimate)!.isEstimate, isTrue);
    expect(
      match('Parmesan mind. 30 % Fett i. Tr.', per100: estimate)!.isEstimate,
      isTrue,
    );
  });

  test('a dish uses the simple list, then the estimate – never the BLS', () {
    expect(
      match('Spaghetti Bolognese', kind: RecognizedKind.dish),
      isA<SimpleFoodChoice>(),
    );
    // The BLS knows "Eierteigwaren mit Bologneser Sauce" – fine for the
    // single food, but a dish should not become another dish of the BLS.
    expect(match('Eierteigwaren'), isNull);
    expect(match('Eierteigwaren mit Bologneser Sauce'), isA<BasicFoodChoice>());
    expect(
      match('Eierteigwaren', kind: RecognizedKind.dish, per100: estimate),
      isA<AiEstimateChoice>(),
    );
    expect(match('Eierteigwaren', kind: RecognizedKind.dish), isNull);
  });

  test('drinks keep their unit', () {
    expect(match('Wasser'), isNull);
    expect(match('Wasser', isLiquid: true)!.isLiquid, isTrue);
  });

  test('English names find the English list', () {
    expect(
      match('Water', language: 'en', isLiquid: true)!.nameFor('en'),
      'Water',
    );
    expect(
      match('Spaghetti bolognese', language: 'en')!.nameFor('en'),
      'Spaghetti bolognese',
    );
  });

  test('without lists (still loading or broken): only the estimate', () {
    const water = RecognizedFood(
      name: 'Wasser',
      grams: 250,
      minGrams: 200,
      maxGrams: 300,
      isLiquid: true,
    );
    expect(matchRecognizedFood(water, languageCode: 'de'), isNull);
    const withEstimate = RecognizedFood(
      name: 'Wasser',
      grams: 250,
      minGrams: 200,
      maxGrams: 300,
      isLiquid: true,
      per100: Nutrients(kcal: 0),
    );
    final choice = matchRecognizedFood(withEstimate, languageCode: 'de');
    expect(choice, isA<AiEstimateChoice>());
    expect(choice!.isLiquid, isTrue);
  });

  group('store', () {
    late AppDatabase db;
    late ProductRepository products;

    setUp(() {
      db = newTestDatabase();
      products = ProductRepository(
        db,
        OpenFoodFactsClient(offlineClient(), userAgent: 'test'),
        Clock.fixed(testNow),
      );
    });

    tearDown(() => db.close());

    test('simple and BLS foods are stored like when opened from the search; '
        'stored foods stay as they are', () async {
      final spaghetti = await match('Spaghetti Bolognese')!
          .store(products, 'de');
      expect(spaghetti.source, FoodSource.simpleBls);
      expect(spaghetti.externalId, 'spaghetti-bolognese');
      expect(spaghetti.servingLabel, '1 Teller');

      final parmesan = await match('Parmesan mind. 30 % Fett i. Tr.')!
          .store(products, 'de');
      expect(parmesan.source, FoodSource.bls);
      expect(parmesan.externalId, 'M306400');

      // Again: the same rows, not new ones.
      expect(
        (await match('Spaghetti Bolognese')!.store(products, 'de')).id,
        spaghetti.id,
      );
      expect(await StoredFoodChoice(parmesan).store(products, 'de'), parmesan);
      expect(await db.select(db.foods).get(), hasLength(2));
    });

    test('an AI estimate is stored as such, one row per name', () async {
      final bruschetta = await match(
        'Bruschetta',
        per100: estimate,
      )!.store(products, 'de');
      expect(bruschetta.source, FoodSource.aiEstimate);
      expect(bruschetta.externalId, 'bruschetta');
      expect(bruschetta.name, 'Bruschetta');
      expect(bruschetta.isLiquid, isFalse);
      expect(bruschetta.nutrients, estimate);
      expect(StoredFoodChoice(bruschetta).isEstimate, isTrue);

      // A later photo of the same dish updates the row.
      final again = await match(
        '  BRUSCHETTA ',
        per100: const Nutrients(kcal: 200),
      )!.store(products, 'de');
      expect(again.id, bruschetta.id);
      expect(again.kcal, 200);
      expect(again.fat, isNull);
      expect(await db.select(db.foods).get(), hasLength(1));
    });
  });
}
