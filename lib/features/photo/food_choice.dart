import '../../data/database.dart';
import '../products/basic_foods.dart';
import '../products/food_source.dart';
import '../products/nutrients.dart';
import '../products/product_repository.dart';
import '../products/simple_foods.dart';
import 'meal_recognition.dart';

/// A food the photo review can log: from the simple list, from the BLS, one
/// already stored on the device – or, when none of these fits, the AI's own
/// estimate ([AiEstimateChoice], marked "KI-Schätzung").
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

  /// True when the values are the AI's estimate, not checked data.
  bool get isEstimate => false;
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

  @override
  bool get isEstimate => food.source == FoodSource.aiEstimate;
}

/// The AI's own estimate for a dish (or food) none of the lists knows, for
/// example "Bruschetta": its name and its nutrients per 100 g. Stored as
/// [FoodSource.aiEstimate] when the user adds it.
final class AiEstimateChoice extends FoodChoice {
  /// Only for suggestions with an estimate (`per100` with kcal), see
  /// [AiEstimateChoice.of].
  const AiEstimateChoice._(this.food, this.nutrients);

  /// The estimate of [food], or `null` when the AI gave no calories.
  static AiEstimateChoice? of(RecognizedFood food) {
    final nutrients = food.per100;
    if (nutrients == null || nutrients.kcal == null) return null;
    return AiEstimateChoice._(food, nutrients);
  }

  final RecognizedFood food;
  final Nutrients nutrients;

  @override
  String nameFor(String languageCode) => food.name;

  @override
  double? get kcal => nutrients.kcal;

  @override
  bool get isLiquid => food.isLiquid;

  @override
  double? get portionGrams => null;

  @override
  Future<Food> store(ProductRepository products, String languageCode) async =>
      _stored(
        products,
        await products.saveAiEstimateFood(
          name: food.name,
          isLiquid: food.isLiquid,
          nutrients: nutrients,
        ),
      );

  @override
  bool get isEstimate => true;
}

Future<Food> _stored(ProductRepository products, int id) async =>
    await products.getFood(id) ?? (throw StateError('Food $id was not stored'));

/// What the review screen logs for a suggestion of the AI:
///
/// 1. the best hit of the simple foods (short everyday names, like the AI
///    uses – they also include dishes such as "Chickenburger" or "Lasagne"),
/// 2. for a single food ([RecognizedKind.food]) the best hit of the BLS,
/// 3. otherwise the AI's own estimate ([AiEstimateChoice], "KI-Schätzung"),
/// 4. `null` when the AI gave no estimate either: the user chooses.
///
/// Dishes skip the BLS: its search finds a different dish for many dish
/// names ("Nudelsalat" → "Glasnudelsalat mit Putenbrust …", "Bowl" →
/// "Bowle"), so the AI's estimate of the dish on the photo fits better.
///
/// The same search as the search field, so the user can predict it: every
/// word of the name must be found.
FoodChoice? matchRecognizedFood(
  RecognizedFood food, {
  required String languageCode,
  SimpleFoodIndex? simpleFoods,
  BasicFoodIndex? basicFoods,
}) {
  final simple = simpleFoods?.search(
    food.name,
    languageCode: languageCode,
    limit: 1,
  );
  if (simple != null && simple.isNotEmpty) {
    return SimpleFoodChoice(simple.first);
  }
  if (food.kind == RecognizedKind.food) {
    final basic = basicFoods?.search(
      food.name,
      languageCode: languageCode,
      limit: 1,
    );
    if (basic != null && basic.isNotEmpty) return BasicFoodChoice(basic.first);
  }
  return AiEstimateChoice.of(food);
}
