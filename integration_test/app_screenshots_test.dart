// Runs the real app on a simulator or device with example data and takes a
// screenshot of every main screen. Used to check the layout on a real screen
// and for the README pictures.
//
// Run (iOS simulator or Android emulator must be running):
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/app_screenshots_test.dart
// The pictures land in screenshots/ (see test_driver/integration_test.dart).
//
// On the iOS simulator, allow the camera first, otherwise the permission
// dialog covers the app and the pictures stay white:
//   xcrun simctl privacy booted grant camera com.diyarkaymaz.foodTracker
//
// Everything is offline and repeatable: an in-memory database with example
// foods, a fixed "today" and no internet (Open Food Facts is never called).

import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/diary/widgets/streak.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/onboarding/onboarding_page.dart'
    show welcomePhotoAsset;
import 'package:food_tracker/features/photo/label_reader.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
import 'package:food_tracker/router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/pump_app.dart';

/// Example foods: name, values per 100 g/ml, OFF data for the rating.
FoodsCompanion _food(
  String name, {
  String? brand,
  required double kcal,
  required double fat,
  required double saturatedFat,
  required double carbs,
  required double sugars,
  double? fibre,
  required double protein,
  required double salt,
  String? categories,
  bool isLiquid = false,
  String? quantityLabel,
  double? servingSize,
  String? servingLabel,
  bool isFavourite = false,
  FoodSource source = FoodSource.openFoodFacts,
}) {
  return FoodsCompanion.insert(
    source: source,
    name: name,
    brand: Value(brand),
    kcal: Value(kcal),
    fat: Value(fat),
    saturatedFat: Value(saturatedFat),
    carbs: Value(carbs),
    sugars: Value(sugars),
    fibre: Value(fibre),
    protein: Value(protein),
    salt: Value(salt),
    categories: Value(categories),
    isLiquid: Value(isLiquid),
    quantityLabel: Value(quantityLabel),
    servingSize: Value(servingSize),
    servingLabel: Value(servingLabel),
    isFavourite: Value(isFavourite),
    fetchedAt: Value(testNow),
    createdAt: testNow,
  );
}

/// Fills [db] with a realistic week and returns the id of the crisps.
/// [english]: the foods get English names (for the English store pictures).
Future<int> _seed(AppDatabase db, {bool english = false}) async {
  String n(String de, String en) => english ? en : de;

  Future<Food> add(FoodsCompanion food) async {
    final id = await db.into(db.foods).insert(food);
    return (db.select(db.foods)..where((f) => f.id.equals(id))).getSingle();
  }

  final oats = await add(
    _food(
      n('Haferflocken, zart', 'Rolled oats'),
      kcal: 372,
      fat: 7,
      saturatedFat: 1.3,
      carbs: 58.7,
      sugars: 0.7,
      fibre: 10,
      protein: 13.5,
      salt: 0.02,
      categories: 'en:cereals-and-potatoes,en:breakfast-cereals',
      isFavourite: true,
    ),
  );
  final milk = await add(
    _food(
      n('Fettarme Milch 1,5 %', 'Semi-skimmed milk 1.5%'),
      kcal: 47,
      fat: 1.5,
      saturatedFat: 1.0,
      carbs: 4.9,
      sugars: 4.9,
      protein: 3.4,
      salt: 0.13,
      categories: 'en:beverages,en:dairies,en:milks',
      isLiquid: true,
    ),
  );
  final banana = await add(
    _food(
      n('Banane', 'Banana'),
      kcal: 93,
      fat: 0.2,
      saturatedFat: 0.1,
      carbs: 20,
      sugars: 17,
      fibre: 1.7,
      protein: 1.1,
      salt: 0,
      source: FoodSource.user,
      servingSize: 120,
      servingLabel: n('1 Stück (120 g)', '1 piece (120 g)'),
    ),
  );
  final pasta = await add(
    _food(
      n('Vollkorn-Spaghetti', 'Wholewheat spaghetti'),
      kcal: 352,
      fat: 2.5,
      saturatedFat: 0.5,
      carbs: 64,
      sugars: 3.5,
      fibre: 8,
      protein: 13,
      salt: 0.01,
      categories: 'en:pastas',
    ),
  );
  final sauce = await add(
    _food(
      n('Tomatensoße Basilikum', 'Tomato & basil sauce'),
      kcal: 45,
      fat: 1.2,
      saturatedFat: 0.2,
      carbs: 6.5,
      sugars: 5.6,
      fibre: 1.5,
      protein: 1.6,
      salt: 0.9,
      categories: 'en:sauces,en:tomato-sauces',
    ),
  );
  final crisps = await add(
    _food(
      n('Kartoffelchips Paprika', 'Paprika crisps'),
      brand: n('Beispielmarke', 'Sample brand'),
      kcal: 536,
      fat: 32,
      saturatedFat: 3.1,
      carbs: 53,
      sugars: 2.5,
      fibre: 4.4,
      protein: 6.3,
      salt: 1.6,
      categories: 'en:snacks,en:salty-snacks,en:crisps',
      quantityLabel: '175 g',
      servingSize: 30,
      servingLabel: n('1 Handvoll (30 g)', '1 handful (30 g)'),
      isFavourite: true,
    ),
  );

  // Default meals: 1 breakfast, 2 lunch, 3 dinner, 4 snacks. Today's
  // entries are logged at different times, so the day ring shows them
  // spread over the morning ("now" is testNow, 12:00).
  Future<void> eat(
    Food food,
    double amount,
    String day,
    int meal, {
    DateTime? at,
  }) => DiaryRepository(
    db,
    Clock.fixed(at ?? testNow),
  ).addEntry(food: food, amount: amount, day: day, mealSlotId: meal);

  const today = '2026-11-14';
  final breakfast = DateTime(2026, 11, 14, 7, 45);
  final snack = DateTime(2026, 11, 14, 10, 15);
  final lunch = DateTime(2026, 11, 14, 11, 50);
  await eat(oats, 60, today, 1, at: breakfast);
  await eat(milk, 200, today, 1, at: breakfast);
  await eat(banana, 120, today, 1, at: breakfast);
  await eat(pasta, 125, today, 2, at: lunch);
  await eat(sauce, 150, today, 2, at: lunch);
  await eat(crisps, 30, today, 4, at: snack);

  // Monday to Friday of this week.
  const week = [
    ('2026-11-09', 1.0),
    ('2026-11-10', 1.25),
    ('2026-11-11', 0.9),
    ('2026-11-12', 1.4),
    ('2026-11-13', 1.1),
  ];
  for (final (day, factor) in week) {
    await eat(oats, 70 * factor, day, 1);
    await eat(milk, 250, day, 1);
    await eat(pasta, 140 * factor, day, 2);
    await eat(sauce, 180, day, 2);
    await eat(pasta, 100 * factor, day, 3);
    await eat(crisps, 40 * factor, day, 4);
  }

  await GoalsRepository(db, Clock.fixed(testNow)).saveGoal(
    kcal: 2300,
    protein: 75,
    carbs: 300,
    fat: 77,
    sex: Sex.male,
    age: 24,
    heightCm: 178,
    weightKg: 75,
    activity: ActivityLevel.light,
    goalType: GoalType.maintain,
  );
  // A few weights for the weight card, falling a little.
  final weights = WeightRepository(db, Clock.fixed(testNow));
  for (final (day, kg) in [
    ('2026-11-02', 80.1),
    ('2026-11-05', 79.6),
    ('2026-11-09', 79.3),
    ('2026-11-11', 78.9),
    ('2026-11-14', 78.4),
  ]) {
    await weights.save(day, kg);
  }
  return crisps.id;
}

/// What a real AI answers for the salad bowl of the welcome screen
/// (assets/images/README.md). The test AI always answers spaghetti, which
/// would not match the photo. Positions are on the square photo, as in the
/// onboarding. Holds its answer until [release], so the scan can be shot.
class _BowlRecognizer extends MealRecognizer {
  final _gate = Completer<void>();

  void release() => _gate.complete();

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    await _gate.future;
    final en = languageCode == 'en';
    return MealRecognition(
      items: [
        RecognizedFood(
          name: en ? 'Cherry tomatoes' : 'Cherrytomaten',
          grams: 100,
          minGrams: 80,
          maxGrams: 120,
          confidence: RecognitionConfidence.high,
          position: Offset(0.49, 0.24),
        ),
        RecognizedFood(
          name: en ? 'Chickpeas' : 'Kichererbsen',
          grams: 80,
          minGrams: 60,
          maxGrams: 100,
          position: Offset(0.57, 0.5),
        ),
        RecognizedFood(
          name: en ? 'Sweet potato' : 'Süßkartoffel',
          grams: 120,
          minGrams: 90,
          maxGrams: 150,
          position: Offset(0.87, 0.63),
        ),
        RecognizedFood(
          name: 'Avocado',
          grams: 70,
          minGrams: 50,
          maxGrams: 90,
          confidence: RecognitionConfidence.high,
          position: Offset(0.41, 0.79),
        ),
        RecognizedFood(
          name: en ? 'Bell pepper' : 'Paprika',
          grams: 60,
          minGrams: 40,
          maxGrams: 80,
          // Lower in English: "Bell pepper" is wider and would cover the tomatoes.
          position: en ? const Offset(0.22, 0.4) : const Offset(0.24, 0.26),
        ),
        RecognizedFood(
          name: en ? 'Yoghurt dressing' : 'Joghurt-Dressing',
          grams: 30,
          minGrams: 20,
          maxGrams: 45,
          confidence: RecognitionConfidence.low,
          kind: RecognizedKind.dish,
          per100: Nutrients(
            kcal: 180,
            protein: 3,
            carbs: 6,
            sugars: 5,
            fat: 16,
            salt: 0.9,
          ),
        ),
      ],
    );
  }
}

/// Returns the salad bowl as if it was just taken with the camera.
class _BowlPicker extends MealPhotoPicker {
  _BowlPicker(this.photo);
  final Uint8List photo;

  @override
  Future<Uint8List?> pick(MealPhotoSource source) async => photo;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name) async {
    // Shows in the log which screen was reached (helps when a step fails).
    debugPrint('screenshot: $name');
    await tester.pumpAndSettle();
    // On a real device the database answers asynchronously and tab changes
    // animate: wait a moment so the picture shows the finished screen.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  Future<GoRouterLike> startApp(
    WidgetTester tester, {
    required AppDatabase db,
    String locale = 'de',
    String theme = 'light',
    List<Override> extra = const [],
  }) async {
    final overrides =
        testOverrides(
            db: db,
            now: testNow,
            // Load the real bundled food lists, so the search shows real
            // results.
            realFoodLists: true,
          )
          ..add(
            // The test AI, so "Essen hinzufügen" shows the "Foto machen" tile.
            mealAiModeProvider.overrideWithValue(MealAiMode.demo),
          )
          ..addAll(extra);
    final prefs = SharedPreferencesAsync();
    await prefs.setString('locale', locale);
    await prefs.setString('theme_mode', theme);
    await prefs.setBool('goal_card_dismissed', true);
    // Store pictures: no "Erinnerungen einschalten?" card on "Heute".
    await prefs.setBool('reminder_card_dismissed', true);
    // AI features already allowed: no consent page in the screenshots.
    await prefs.setInt('meal_ai_consent_version', mealAiConsentVersion);
    // Remove a previous app first, so its settings are read again.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: overrides,
        // Twinkling stars and the pulsing "+" never stop: without this,
        // pumpAndSettle waits forever (as in the widget tests).
        child: const AmbientMotion(enabled: false, child: FoodTrackerApp()),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    );
    return GoRouterLike(container);
  }

  Future<void> scrollDown(WidgetTester tester, double by) async {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
    await tester.pumpAndSettle();
  }

  testWidgets('screenshots, German, light', (tester) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    final crispsId = await _seed(db);
    final bowl = (await rootBundle.load(welcomePhotoAsset)).buffer
        .asUint8List();
    final bowlAi = _BowlRecognizer();
    final app = await startApp(
      tester,
      db: db,
      extra: [
        mealRecognizerProvider.overrideWithValue(bowlAi),
        mealPhotoPickerProvider.overrideWithValue(_BowlPicker(bowl)),
      ],
    );

    await shot(tester, '01-today');
    // The streak behind the flame.
    await tester.tap(find.byType(StreakChip));
    await shot(tester, '01b-streak');
    await tester.tapAt(const Offset(20, 60)); // outside the sheet: close it
    await tester.pumpAndSettle();
    await scrollDown(tester, 500);
    await shot(tester, '02-today-meals');

    // Tapping a meal tile opens its entries in a sheet.
    await tester.ensureVisible(find.text('Frühstück'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Frühstück'));
    await shot(tester, '02b-today-meal-sheet');
    await tester.tapAt(const Offset(20, 60)); // outside the sheet: close it
    await tester.pumpAndSettle();

    // Every nutrient of the day (from "Alle Nährwerte" below the macros).
    app.go(Routes.dayNutrients('2026-11-14'));
    await shot(tester, '02c-nutrients');
    await scrollDown(tester, 700);
    await shot(tester, '02d-nutrients-end');

    app.go(Routes.food(crispsId));
    await shot(tester, '03-product');
    await scrollDown(tester, 600);
    await shot(tester, '04-product-portion');

    app.go(Routes.addFood('2026-11-14', 3));
    await shot(tester, '05-add-food');
    // The simple food list while typing (offline: no brand products here).
    await tester.enterText(find.byType(TextField).first, 'skyr');
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '05b-search-skyr');
    await tester.enterText(find.byType(TextField).first, 'reis');
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '05c-search-reis');
    // Close the keyboard again: a text field that is still focused when the
    // test tears the app down crashes Flutter's semantics update on iOS.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    // KI-Foto with the salad bowl: the start, the scan, the suggestions.
    app.go(Routes.addFoodPhoto('2026-11-14', 2));
    await shot(tester, '05d-photo-choose');
    await tester.tap(find.text('Foto aufnehmen'));
    // The scan line moves for as long as the AI works: no pumpAndSettle.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    debugPrint('screenshot: 05e-photo-analysing');
    await binding.takeScreenshot('05e-photo-analysing');
    bowlAi.release();
    await shot(tester, '05f-photo-review');
    await scrollDown(tester, 700);
    await shot(tester, '05g-photo-review-foods');

    // Rezepte: what is open, then the test AI's three ideas and one recipe.
    app.go(Routes.recipes);
    await shot(tester, '06-recipes');
    await tester.tap(find.text('Eiweißreich'));
    await tester.ensureVisible(find.text('3 Rezepte vorschlagen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 Rezepte vorschlagen'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Rote-Linsen-Bowl'));
    await shot(tester, '06b-recipes-ideas');
    await tester.tap(find.text('Hähnchen-Brokkoli-Pfanne'));
    await shot(tester, '06c-recipe');
    await scrollDown(tester, 600);
    await shot(tester, '06d-recipe-steps');

    app.go(Routes.stats);
    await shot(tester, '07-stats');
    await scrollDown(tester, 900);
    await shot(tester, '07a-stats-weight');
    await scrollDown(tester, 500);
    await shot(tester, '07b-stats-health');
    await scrollDown(tester, 1100);
    await shot(tester, '07c-stats-meals');
    await scrollDown(tester, 1100);
    await shot(tester, '07d-stats-top');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 6000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monat'));
    await shot(tester, '07e-stats-month');
    await tester.tap(find.text('3 Monate'));
    await shot(tester, '07f-stats-quarter');
    await tester.tap(find.text('Woche'));
    await tester.pumpAndSettle();

    app.go(Routes.profile);
    await shot(tester, '08-profile');

    app.go(Routes.goal);
    await shot(tester, '09-goal');
    // 60 → 55 kg, keeping muscle with strength training.
    await tester.enterText(find.widgetWithText(TextFormField, 'Gewicht'), '60');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Zielgewicht (optional)'),
      '55',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ja, mit Krafttraining'));
    await tester.tap(find.text('Ja, mit Krafttraining'));
    await tester.pumpAndSettle();
    Future<void> scrollToTop(String text) async {
      await Scrollable.ensureVisible(
        tester.element(find.text(text)),
        alignment: 0.02,
      );
      await tester.pumpAndSettle();
    }

    await scrollToTop('Dein Ziel');
    await shot(tester, '09b-goal-target');
    await scrollToTop('Dein Ergebnis');
    await shot(tester, '09c-goal-result');

    app.go(Routes.meals);
    await shot(tester, '10-meals');
  });

  testWidgets('screenshots, dark and English', (tester) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    final crispsId = await _seed(db);
    final app = await startApp(tester, db: db, theme: 'dark');

    await shot(tester, '11-today-dark');
    app.go(Routes.dayNutrients('2026-11-14'));
    await shot(tester, '11b-nutrients-dark');
    app.go(Routes.food(crispsId));
    await shot(tester, '12-product-dark');
    app.go(Routes.addFood('2026-11-14', 3));
    await shot(tester, '12b-add-food-dark');
    // What "Foto vom Etikett" fills in (the camera is not on the simulator).
    final label = await const DemoLabelReader(delay: Duration.zero)
        .read(Uint8List(0), languageCode: 'de');
    app.go(Routes.newFood(day: '2026-11-14', mealId: 3), extra: label);
    await shot(tester, '12c-label-form-dark');
    app.go(Routes.stats);
    await shot(tester, '13-stats-dark');
    app.go(Routes.recipes);
    await shot(tester, '13b-recipes-dark');

    final appEn = await startApp(tester, db: db, locale: 'en');
    appEn.go(Routes.today);
    await shot(tester, '14-today-english');
  });

  // The screens of the English store pictures (UK App Store), with English
  // example foods – the same screens as the German store pictures.
  testWidgets('store screenshots, English', (tester) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    final crispsId = await _seed(db, english: true);
    final bowl = (await rootBundle.load(welcomePhotoAsset)).buffer
        .asUint8List();
    final bowlAi = _BowlRecognizer();
    final app = await startApp(
      tester,
      db: db,
      locale: 'en',
      extra: [
        mealRecognizerProvider.overrideWithValue(bowlAi),
        mealPhotoPickerProvider.overrideWithValue(_BowlPicker(bowl)),
      ],
    );

    await shot(tester, 'en-01-today');
    app.go(Routes.food(crispsId));
    await shot(tester, 'en-03-product');
    app.go(Routes.addFood('2026-11-14', 3));
    await shot(tester, 'en-05-add-food');

    app.go(Routes.addFoodPhoto('2026-11-14', 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take photo'));
    await tester.pump(const Duration(milliseconds: 300));
    bowlAi.release();
    await shot(tester, 'en-05f-photo-review');

    app.go(Routes.recipes);
    await tester.pumpAndSettle();
    await tester.tap(find.text('High protein'));
    await tester.ensureVisible(find.text('Suggest 3 recipes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suggest 3 recipes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Chicken and broccoli pan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chicken and broccoli pan'));
    await shot(tester, 'en-06c-recipe');

    app.go(Routes.stats);
    await shot(tester, 'en-07-stats');

    // 60 → 55 kg, keeping muscle with strength training (as in German).
    app.go(Routes.goal);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Weight'), '60');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Target weight (optional)'),
      '55',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Yes, with strength training'));
    await tester.tap(find.text('Yes, with strength training'));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.text('Your result')),
      alignment: 0.02,
    );
    await shot(tester, 'en-09c-goal-result');

    final dark = await startApp(tester, db: db, locale: 'en', theme: 'dark');
    dark.go(Routes.today);
    await shot(tester, 'en-11-today-dark');
  });
}

/// Small wrapper so the test can navigate like a user who knows the address.
class GoRouterLike {
  GoRouterLike(this._container);
  final ProviderContainer _container;

  void go(String location, {Object? extra}) =>
      _container.read(routerProvider).go(location, extra: extra);
}
