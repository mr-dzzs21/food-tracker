import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/products/food_picture.dart';
import 'package:food_tracker/features/products/food_source.dart';

import '../../helpers/pump_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OffPicture', () {
    const picture = OffPicture(
      'https://images.openfoodfacts.org/images/products/406/145/822/9326/front_de.39.200.jpg',
    );

    test('the other sizes come from the same address', () {
      expect(picture.thumbUrl, endsWith('/front_de.39.200.jpg'));
      expect(picture.mediumUrl, endsWith('/front_de.39.400.jpg'));
      expect(picture.fullUrl, endsWith('/front_de.39.full.jpg'));
      expect(
        const OffPicture('https://x/front_en.4.100.jpg').mediumUrl,
        'https://x/front_en.4.400.jpg',
      );
    });

    test('an address of another kind stays as it is', () {
      const other = OffPicture('https://x/t.jpg');
      expect(other.thumbUrl, 'https://x/t.jpg');
      expect(other.fullUrl, 'https://x/t.jpg');
    });
  });

  group('FoodPicture.ofFood', () {
    Food food(FoodSource source, {String? imageUrl, String? externalId}) =>
        Food(
          id: 1,
          source: source,
          externalId: externalId,
          name: 'X',
          isLiquid: false,
          imageUrl: imageUrl,
          isFavourite: false,
          createdAt: DateTime(2026, 12, 12),
        );

    test('the photo of a product, the picture of a simple food', () {
      expect(
        FoodPicture.ofFood(
          food(FoodSource.openFoodFacts, imageUrl: 'https://x/a.200.jpg'),
        ),
        const OffPicture('https://x/a.200.jpg'),
      );
      for (final source in [
        FoodSource.simpleBls,
        FoodSource.offAverage,
        FoodSource.simpleUsda,
      ]) {
        expect(
          FoodPicture.ofFood(food(source, externalId: 'broetchen')),
          const SimplePicture('broetchen'),
        );
      }
      expect(
        const SimplePicture('broetchen').asset,
        'assets/food_pictures/broetchen.jpg',
      );
    });

    test('nothing for own foods, estimates, basic foods and products '
        'without a photo', () {
      expect(FoodPicture.ofFood(food(FoodSource.user)), isNull);
      expect(
        FoodPicture.ofFood(food(FoodSource.aiEstimate, externalId: 'döner')),
        isNull,
      );
      expect(
        FoodPicture.ofFood(food(FoodSource.bls, externalId: 'B782100')),
        isNull,
      );
      expect(FoodPicture.ofFood(food(FoodSource.openFoodFacts)), isNull);
    });
  });

  test('simplePictureKeysProvider lists the bundled pictures', () async {
    final db = newTestDatabase();
    addTearDown(db.close);
    final container = ProviderContainer.test(overrides: testOverrides(db: db));
    final keys = await container.read(simplePictureKeysProvider.future);
    expect(keys, isA<Set<String>>());
    expect(keys.every((key) => !key.contains('/')), isTrue);
  });
}
