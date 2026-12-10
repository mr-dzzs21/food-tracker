import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/estimate/restaurant_chains.dart';

void main() {
  group('restaurantChainIn', () {
    test('finds a chain in the many ways people type it', () {
      for (final query in [
        "McDonald's",
        'mcdonalds',
        'Mc Donalds Hamburger',
        'hamburger mc',
        'Mäces',
        "MCDONALD'S big mac",
      ]) {
        expect(restaurantChainIn(query), "McDonald's", reason: query);
      }
      expect(restaurantChainIn('Burger King Whopper'), 'Burger King');
      expect(restaurantChainIn('bk pommes'), 'Burger King');
      expect(restaurantChainIn('KFC'), 'KFC');
      expect(restaurantChainIn('subway chicken teriyaki'), 'Subway');
      expect(restaurantChainIn('Starbucks Caramel Macchiato'), 'Starbucks');
      expect(restaurantChainIn("Domino's Pizza"), "Domino's");
      expect(restaurantChainIn('dean & david'), 'dean&david');
      expect(restaurantChainIn('Hans im Glück'), 'Hans im Glück');
      expect(restaurantChainIn("L'Osteria"), "L'Osteria");
    });

    test('whole words only, no chain in ordinary food', () {
      for (final query in [
        'Hamburger',
        'Burger',
        'Pizza',
        'Döner',
        'Mcflurry', // a product, not the chain
        'Macchiato',
        'Kingfisher',
        '',
        '   ',
      ]) {
        expect(restaurantChainIn(query), isNull, reason: query);
      }
    });
  });
}
