import '../../data/database.dart';
import '../products/basic_foods.dart';
import '../products/product_repository.dart';
import '../products/simple_foods.dart';

/// A food the photo review can log: from the simple list, from the BLS, or
/// one already stored on the device. The values always come from these
/// checked lists – the AI only says *what* and *how much*.
sealed class FoodChoice {
  const FoodChoice();

  /// The name in the UI language.
  String nameFor(String languageCode);

  /// kcal per 100 g (or 100 ml), `null` when unknown.
  double? get kcal;

  /// True for drinks: amounts in ml.
  bool get isLiquid;

  /// A typical portion in g (or ml), `null` when unknown.
  double? get portionGrams;

  /// The food as a row of the database, stored first if it is not yet –
  /// exactly as when it is opened from the search.
  Future<Food> store(ProductRepository products, String languageCode);
}

/// A simple food ("Spaghetti Bolognese").
final class SimpleFoodChoice extends FoodChoice {
  const SimpleFoodChoice(this.food);

  final SimpleFood food;

  @override
  String nameFor(String languageCode) => food.nameFor(languageCode);

  @override
  double? get kcal => food.nutrients.kcal;

  @override
  bool get isLiquid => food.isLiquid;

  @override
  double? get portionGrams => food.portionGrams;

  @override
  Future<Food> store(ProductRepository products, String languageCode) async =>
      _stored(
        products,
        await products.saveSimpleFood(food, languageCode: languageCode),
      );
}

/// A basic food from the BLS ("Parmesan mind. 30 % Fett i. Tr.").
final class BasicFoodChoice extends FoodChoice {
  const BasicFoodChoice(this.food);

  final BasicFood food;

  @override
  String nameFor(String languageCode) => food.nameFor(languageCode);

  @override
  double? get kcal => food.nutrients.kcal;

  @override
  bool get isLiquid => food.isLiquid;

  @override
  double? get portionGrams => null;

  @override
  Future<Food> store(ProductRepository products, String languageCode) async =>
      _stored(
        products,
        await products.saveBasicFood(food, languageCode: languageCode),
      );
}

/// A food stored on the device (chosen in the search sheet).
final class StoredFoodChoice extends FoodChoice {
  const StoredFoodChoice(this.food);

  final Food food;

  @override
  String nameFor(String languageCode) => food.name;

  @override
  double? get kcal => food.kcal;

  @override
  bool get isLiquid => food.isLiquid;

  @override
  double? get portionGrams => food.servingSize;

  @override
  Future<Food> store(ProductRepository products, String languageCode) async =>
      food;
}

Future<Food> _stored(ProductRepository products, int id) async =>
    await products.getFood(id) ?? (throw StateError('Food $id was not stored'));

/// The food of the app's lists that fits the AI's [name] best: the best hit
/// of the simple list first (short everyday names, like the AI uses), else
/// the best hit of the BLS, else `null` (the user chooses one).
///
/// The same search as the search field, so the user can predict it: every
/// word of [name] must be found.
FoodChoice? matchRecognizedFood(
  String name, {
  required String languageCode,
  SimpleFoodIndex? simpleFoods,
  BasicFoodIndex? basicFoods,
}) {
  final simple = simpleFoods?.search(
    name,
    languageCode: languageCode,
    limit: 1,
  );
  if (simple != null && simple.isNotEmpty) {
    return SimpleFoodChoice(simple.first);
  }
  final basic = basicFoods?.search(name, languageCode: languageCode, limit: 1);
  if (basic != null && basic.isNotEmpty) return BasicFoodChoice(basic.first);
  return null;
}
