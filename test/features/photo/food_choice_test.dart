import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/photo/food_choice.dart';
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

void main() {
  FoodChoice? match(String name, {String language = 'de'}) =>
      matchRecognizedFood(
        name,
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
    final choice = match('Parmesan');
    expect(choice, isA<BasicFoodChoice>());
    expect(choice!.nameFor('de'), 'Parmesan mind. 30 % Fett i. Tr.');
    expect(choice.portionGrams, isNull);
  });

  test('nothing fits → null (the user chooses)', () {
    expect(match('Gemischter Salat'), isNull);
    expect(match(''), isNull);
  });

  test('drinks keep their unit', () {
    expect(match('Wasser')!.isLiquid, isTrue);
  });

  test('English names find the English list', () {
    expect(match('Water', language: 'en')!.nameFor('en'), 'Water');
    expect(
      match('Spaghetti bolognese', language: 'en')!.nameFor('en'),
      'Spaghetti bolognese',
    );
  });

  test('without lists (still loading or broken): no match', () {
    expect(matchRecognizedFood('Wasser', languageCode: 'de'), isNull);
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

      final parmesan = await match('Parmesan')!.store(products, 'de');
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
  });
}
