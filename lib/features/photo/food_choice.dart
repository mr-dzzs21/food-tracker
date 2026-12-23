import '../../data/database.dart';
import '../products/basic_foods.dart';
import '../products/food_source.dart';
import '../products/nutrients.dart';
import '../products/product_repository.dart';
import '../products/search_text.dart';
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

/// Suggestions must match a whole name. Search ranking is for interactive
/// search only: a token like 'milk' also appears in 'milk bun'.
String _key(String name) =>
    foldSearchText(name).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

// Search synonyms deliberately include broad terms (for example
// "Erbsen" on "Erbsen und Möhren"). Only these reviewed equivalents
// may be preselected on a photograph. Keys refer to the bundled catalogue.
const _photoNames = <String, Set<String>>{
  'nudeln-gekocht': {
    'nudel',
    'nudeln',
    'spaghetti',
    'pasta',
    'penne',
    'fusilli',
    'farfalle',
    'makkaroni',
    'noodles',
    'cooked pasta',
  },
  'reis-gekocht': {
    'reis',
    'reis weiss',
    'weisser reis',
    'basmatireis',
    'jasminreis',
    'rice',
    'white rice',
    'cooked rice',
  },
  'kartoffeln-gekocht': {
    'kartoffel',
    'kartoffeln',
    'potatoes',
    'potato',
    'boiled potatoes',
    'salzkartoffeln',
    'pellkartoffeln',
  },
  'milch-15': {
    'milch',
    'milk',
    'fettarme milch',
    'low fat milk',
    'semi skimmed milk',
  },
  'milch-35': {'milch', 'milk', 'vollmilch', 'whole milk'},
  'tomate': {
    'tomaten',
    'cherrytomaten',
    'kirschtomaten',
    'tomatoes',
    'cherry tomatoes',
  },
  'tomatensauce': {'tomatensosse'},
  'haferdrink': {'hafermilch', 'oat milk'},
  'mandeldrink': {'mandelmilch', 'almond milk'},
  'wasser': {'leitungswasser', 'mineralwasser', 'mineral water', 'tap water'},
  'kartoffelpueree': {'kartoffelbrei', 'kartoffelstampf'},
  'brezel': {'breze', 'brezn'},
  'apfel': {'apfel', 'apples'},
  'speck': {'bacon'},
  'hummus': {'houmous', 'kichererbsenpuree'},
};

FoodChoice? matchRecognizedFood(
  RecognizedFood food, {
  required String languageCode,
  SimpleFoodIndex? simpleFoods,
  BasicFoodIndex? basicFoods,
}) {
  final query = _key(food.name);
  final fallback = AiEstimateChoice.of(food);
  if (query.isEmpty) return fallback;
  bool plausible(FoodChoice choice) {
    final kcal = choice.kcal;
    if (choice.isLiquid != food.isLiquid || kcal == null) return false;
    final estimate = food.per100?.kcal;
    // Large discrepancies should remain explicitly labelled estimates.
    return estimate == null || (kcal - estimate).abs() <= estimate * .25;
  }

  final exact = <FoodChoice>[];
  final aliases = <FoodChoice>[];
  for (final item in simpleFoods?.foods ?? const <SimpleFood>[]) {
    final choice = SimpleFoodChoice(item);
    if (!plausible(choice)) continue;
    final name = _key(item.nameFor(languageCode));
    if (name == query) {
      exact.add(choice);
      continue;
    }
    // Never infer raw/dry weights from an unqualified dish name.
    if (RegExp(r'\b(roh|raw|trocken|dry|uncooked)\b').hasMatch(name)) continue;
    if ((_photoNames[item.key]?.contains(query) ?? false) ||
        name == '$query gekocht' ||
        name == '$query cooked') {
      aliases.add(choice);
    }
  }
  final matches = exact.isEmpty ? aliases : exact;
  if (matches.isNotEmpty) {
    return matches.length == 1 ? matches.single : fallback;
  }
  if (food.kind == RecognizedKind.food && basicFoods != null) {
    // Candidate retrieval can be fuzzy. Acceptance cannot.
    final basic = basicFoods
        .search(food.name, languageCode: languageCode)
        .where((b) {
          final name = _key(b.nameFor(languageCode));
          // Official cheese names can end with a minimum fat-in-dry-matter
          // declaration. It is not an ingredient or a preparation method.
          final base = name.replaceFirst(
            RegExp(r' (mind [0-9]+ fett i tr|min [0-9]+ fat in dry matter)$'),
            '',
          );
          return name == query || base == query;
        })
        .map(BasicFoodChoice.new)
        .where(plausible)
        .toList();
    if (basic.length == 1) return basic.single;
  }
  return fallback;
}
