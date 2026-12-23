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
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/core/widgets/eating_disorder_help.dart';
import 'package:food_tracker/core/widgets/notice_page.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/diary_backup.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/diary/widgets/streak.dart';
import 'package:food_tracker/features/estimate/food_estimator.dart';
import 'package:food_tracker/features/fasting/fasting_card.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/onboarding/onboarding_page.dart'
    show welcomePhotoAsset;
import 'package:food_tracker/features/photo/label_reader.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/profile/appearance_sheet.dart';
import 'package:food_tracker/features/profile/backup_page.dart';
import 'package:food_tracker/features/profile/health_page.dart';
import 'package:food_tracker/features/profile/restore_preview.dart';
import 'package:food_tracker/features/water/water_card.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
import 'package:food_tracker/features/weight/weight_sheet.dart';
import 'package:food_tracker/router.dart';
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/estimate_helpers.dart';
import '../test/helpers/fake_pro_store.dart';
import '../test/helpers/off_fixtures.dart';
import '../test/helpers/pro_helpers.dart';
import '../test/helpers/pump_app.dart';
import '../test/helpers/scan_helpers.dart';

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

/// `--dart-define=LIGHT_REVIEW=true` runs only the light-mode review below
/// (every page, sheet and dialog in the light design, pictures `h…`);
/// without it only the README and store pictures are taken.
const _lightReview = bool.fromEnvironment('LIGHT_REVIEW');

/// Recheck just the English flow after a translation or layout change.
const _englishOnly = bool.fromEnvironment('ENGLISH_ONLY');

/// `--dart-define=REVIEW_THEME=dark` runs the same review in the dark
/// design (pictures `d…` instead of `h…`).
const _reviewTheme = String.fromEnvironment(
  'REVIEW_THEME',
  defaultValue: 'light',
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  var converted = false;
  List<int>? previousShot;
  var identicalShots = 0;
  Future<void> shot(WidgetTester tester, String name) async {
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
      addTearDown(() => converted = false);
      await tester.pumpAndSettle();
    }
    // Shows in the log which screen was reached (helps when a step fails).
    debugPrint('screenshot: $name');
    await tester.pumpAndSettle();
    // On a real device the database answers asynchronously and tab changes
    // animate: wait a moment so the picture shows the finished screen.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    final image = await binding.takeScreenshot(name);
    // A native permission alert can obscure all captures even while Flutter
    // tests keep passing. Two views may coincide at the end of a scroll.
    expect(image, isNotEmpty);
    identicalShots = listEquals(previousShot, image) ? identicalShots + 1 : 1;
    previousShot = image;
    expect(
      identicalShots,
      lessThan(3),
      reason: 'Three identical screenshots at $name. Check system dialogs.',
    );
  }

  Future<GoRouterLike> startApp(
    WidgetTester tester, {
    required AppDatabase db,
    String locale = 'de',
    String theme = 'light',
    bool hideCards = true,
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
    await prefs.setBool('goal_card_dismissed', hideCards);
    // Store pictures: no "Erinnerungen einschalten?" card on "Heute".
    await prefs.setBool('reminder_card_dismissed', hideCards);
    // No onboarding over the pictures (an empty diary counts as a new
    // install); the review opens it on purpose.
    await prefs.setString('onboarding', 'done');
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

  Future<void> waitForReview(WidgetTester tester, String title) async {
    // The local catalogue loads asynchronously. A settled animation alone
    // can still leave the scan on screen, especially on Android.
    final review = find.text(title);
    for (var i = 0; i < 100 && review.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(review, findsOneWidget);
    await tester.pumpAndSettle();
  }

  Future<void> scrollDown(WidgetTester tester, double by) async {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, String label) async {
    await tester.pumpAndSettle();
    final finder = find.text(label);
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 10,
      );
    }
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'screenshots, German, light',
    skip: _lightReview || _englishOnly,
    (tester) async {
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
      await waitForReview(tester, 'Vorschläge prüfen');
      await shot(tester, '05f-photo-review');
      await scrollDown(tester, 700);
      await shot(tester, '05g-photo-review-foods');

      // Rezepte: what is open, then the test AI's three ideas and one recipe.
      app.go(Routes.recipes);
      await shot(tester, '06-recipes');
      await reveal(tester, 'Eiweißreich');
      await tester.tap(find.text('Eiweißreich'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 Rezepte vorschlagen'));
      await tester.pumpAndSettle();
      await reveal(tester, 'Rote-Linsen-Bowl');
      await shot(tester, '06b-recipes-ideas');
      await reveal(tester, 'Hähnchen-Brokkoli-Pfanne');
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
      // 60 → 59 kg, keeping muscle with strength training.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Gewicht'),
        '60',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Zielgewicht (optional)'),
        '59',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await reveal(tester, 'Ja, mit Krafttraining');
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
    },
  );

  testWidgets(
    'screenshots, dark and English',
    skip: _lightReview || _englishOnly,
    (tester) async {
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
    },
  );

  // The screens of the English store pictures (UK App Store), with English
  // example foods – the same screens as the German store pictures.
  testWidgets('store screenshots, English', skip: _lightReview, (tester) async {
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
    await waitForReview(tester, 'Check the suggestions');
    await shot(tester, 'en-05f-photo-review');

    app.go(Routes.recipes);
    await tester.pumpAndSettle();
    await reveal(tester, 'High protein');
    await tester.tap(find.text('High protein'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suggest 3 recipes'));
    await tester.pumpAndSettle();
    await reveal(tester, 'Chicken and broccoli pan');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chicken and broccoli pan'));
    await shot(tester, 'en-06c-recipe');

    app.go(Routes.stats);
    await shot(tester, 'en-07-stats');

    // 60 → 59 kg, keeping muscle with strength training (as in German).
    app.go(Routes.goal);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Weight'), '60');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Target weight (optional)'),
      '59',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await reveal(tester, 'Yes, with strength training');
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
  // Light-mode review (Release-Liste Punkt 6): every page, sheet and dialog
  // in the light design, so a person can look at all of them in one go.
  // A step that fails is logged and skipped; the others still run.
  testWidgets(
    'light review: every page, sheet and dialog',
    skip: !_lightReview,
    (tester) async {
      final failed = <String>[];
      Future<void> rshot(String name) =>
          shot(tester, _reviewTheme == 'dark' ? 'd${name.substring(1)}' : name);
      Future<void> step(String name, Future<void> Function() body) async {
        try {
          await body();
        } catch (error) {
          failed.add('$name: $error');
          debugPrint('REVIEW STEP FAILED $name: $error');
        }
        await tester.pumpAndSettle();
      }

      BuildContext ctx() => tester.element(find.byType(Scaffold).first);
      // Closes the sheet, dialog or page that [inside] is part of.
      Future<void> close(Finder inside) async {
        Navigator.of(tester.element(inside.last)).pop();
        await tester.pumpAndSettle();
      }

      Future<void> tapText(String text) async {
        final label = find.text(text);
        if (label.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            label,
            240,
            scrollable: find.byType(Scrollable).first,
            maxScrolls: 15,
          );
        }
        await Scrollable.ensureVisible(
          tester.element(label.first),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(label.first);
        await tester.pumpAndSettle();
      }

      // A new user: empty diary, no goal, the hint cards still there.
      final empty = newTestDatabase();
      addTearDown(empty.close);
      final fresh = await startApp(
        tester,
        db: empty,
        hideCards: false,
        theme: _reviewTheme,
      );
      await step('empty today', () async {
        await rshot('h01-heute-leer');
        await scrollDown(tester, 700);
        await rshot('h02-heute-leer-unten');
      });
      await step('empty stats', () async {
        fresh.go(Routes.stats);
        await rshot('h03-statistik-leer');
      });
      await step('empty recipes', () async {
        fresh.go(Routes.recipes);
        await rshot('h04-rezepte-leer');
      });
      await step('empty profile', () async {
        fresh.go(Routes.profile);
        await rshot('h05-profil-leer');
      });
      await step('empty own foods', () async {
        fresh.go(Routes.myFoods);
        await rshot('h06-eigene-leer');
      });

      // Reuse the isolated, empty database after unmounting the first app.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final db = empty;
      final crispsId = await _seed(db);
      final app = await startApp(
        tester,
        db: db,
        theme: _reviewTheme,
        extra: [
          proStoreProvider.overrideWithValue(FakeProStore()),
          proStatusProvider.overrideWith(
            () => FakeProStatus(const ProStatus(pro: false, freeLeft: 3)),
          ),
          // Open Food Facts finds nothing, so "Mit KI schätzen" shows; the
          // test estimate answers for "Börekstange".
          offClientWithoutDelays(
            MockClient(
              (_) async => jsonResponse(
                '{"hits": [], "count": 0, "page": 1, "page_count": 0}',
              ),
            ),
          ),
          foodEstimatorProvider.overrideWithValue(FakeFoodEstimator()),
        ],
      );
      const day = '2026-11-14';

      await step('profile', () async {
        app.go(Routes.profile);
        await rshot('h10-profil');
        await scrollDown(tester, 900);
        await rshot('h10b-profil-unten');
      });
      await step('health without permission request', () async {
        await tapText(healthName());
        expect(find.byType(HealthPage), findsOneWidget);
        await rshot('h10c-health');
        await close(find.byType(HealthPage));
      });
      await step('backup without creating a file', () async {
        await tapText('Datensicherung');
        expect(find.byType(BackupPage), findsOneWidget);
        await rshot('h10d-sicherung');
        await close(find.byType(BackupPage));
      });
      await step('restore preview and cancel without writing', () async {
        final before = await currentDiarySummary(db);
        unawaited(
          Navigator.of(ctx(), rootNavigator: true).push<RestoreAction>(
            MaterialPageRoute(
              fullscreenDialog: true,
              builder: (_) => RestorePreview(
                current: before,
                incoming: (
                  entries: 18,
                  foods: 7,
                  weights: 3,
                  recipes: 2,
                  waterDays: 3,
                  fasts: 0,
                  goal: 2100,
                  first: '2026-11-08',
                  last: '2026-11-12',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await rshot('h10e-vergleich');
        final cancel = find.descendant(
          of: find.byType(RestorePreview),
          matching: find.text('Abbrechen'),
        );
        await tester.ensureVisible(cancel);
        await tester.pumpAndSettle();
        await rshot('h10f-bestaetigen');
        await tester.tap(cancel.hitTestable());
        await tester.pumpAndSettle();
        expect(await currentDiarySummary(db), before);
      });
      await step('appearance sheet', () async {
        unawaited(showAppearanceSheet(ctx()));
        await rshot('h11-darstellung');
        await close(find.byType(BottomSheet));
      });
      await step('reminders', () async {
        app.go(Routes.reminders);
        await rshot('h12-erinnerungen');
      });
      await step('about', () async {
        app.go(Routes.about);
        await rshot('h13-ueber');
        await tapText('Datenschutzerklärung');
        expect(find.byType(NoticePage), findsOneWidget);
        await rshot('h13c-datenschutz');
        await close(find.byType(NoticePage));
        await scrollDown(tester, 900);
        await rshot('h13b-ueber-unten');
      });
      await step('ai consent', () async {
        app.go(Routes.photoConsent);
        await rshot('h14-ki-erlaubnis');
        await scrollDown(tester, 800);
        await rshot('h14b-ki-erlaubnis-unten');
      });
      await step('own foods', () async {
        app.go(Routes.myFoods);
        await rshot('h15-eigene');
      });
      await step('meal dialog', () async {
        app.go(Routes.meals);
        await tester.pumpAndSettle();
        await tapText('Mahlzeit hinzufügen');
        await rshot('h16-mahlzeit-dialog');
        await close(find.byType(Dialog));
      });
      await step('paywall', () async {
        app.go(Routes.profile);
        await tester.pumpAndSettle();
        unawaited(openPaywall(ctx()));
        await rshot('h17-pro');
        await scrollDown(tester, 900);
        await rshot('h17b-pro-unten');
        await close(find.byType(PaywallPage));
      });
      await step('eating disorder help', () async {
        unawaited(showEatingDisorderHelp(ctx()));
        await rshot('h18-hilfe');
        await close(find.byType(Dialog));
      });
      await step('delete all dialog', () async {
        app.go(Routes.profile);
        await tester.pumpAndSettle();
        await tapText('Alle Daten löschen');
        await rshot('h19-loeschen-dialog');
        // "Abbrechen": nothing is deleted.
        await tapText('Abbrechen');
      });

      await step('water sheet', () async {
        app.go(Routes.today);
        await tester.pumpAndSettle();
        unawaited(showWaterSettingsSheet(ctx()));
        await rshot('h20-wasser');
        await close(find.byType(BottomSheet));
      });
      await step('fasting plan sheet', () async {
        unawaited(showFastingSettingsSheet(ctx()));
        await rshot('h21-fasten-plan');
        await close(find.byType(BottomSheet));
      });
      await step('fasting hint sheet', () async {
        unawaited(showFastingHintSheet(ctx(), canStart: true));
        await rshot('h22-fasten-hinweis');
        await close(find.byType(BottomSheet));
      });
      await step('weight sheet', () async {
        unawaited(showWeightSheet(ctx()));
        await rshot('h23-gewicht');
        await close(find.byType(BottomSheet));
      });
      await step('target weight sheet', () async {
        unawaited(showTargetWeightSheet(ctx()));
        await rshot('h23b-zielgewicht');
        await close(find.byType(BottomSheet));
      });
      await step('entry sheet', () async {
        app.go(Routes.today);
        await tester.pumpAndSettle();
        await tapText('Frühstück');
        await tester.tap(find.text('Banane').last);
        await rshot('h24-eintrag');
        await close(find.byType(BottomSheet));
        await close(find.byType(BottomSheet));
      });
      await step('manual goal and floor dialog', () async {
        app.go(Routes.goal);
        await tester.pumpAndSettle();
        await tapText('Selbst eingeben');
        await rshot('h25-ziel-selbst');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kalorien pro Tag'),
          '1000',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tapText('Speichern');
        await rshot('h25b-ziel-unter-1200');
        await tapText('Ändern');
      });
      await step('stats day and goal', () async {
        app.go(Routes.statsDay(day));
        await rshot('h26-tag');
        app.go(Routes.statsGoal);
        await rshot('h27-statistik-ziel');
      });
      await step('food photo', () async {
        app.go(Routes.foodPhoto(crispsId));
        await rshot('h28-foto-vollbild');
      });
      await step('label form', () async {
        final label = await const DemoLabelReader(delay: Duration.zero)
            .read(Uint8List(0), languageCode: 'de');
        app.go(Routes.newFood(day: day, mealId: 3), extra: label);
        await rshot('h29-etikett-formular');
        await scrollDown(tester, 800);
        await rshot('h29b-etikett-formular-unten');
      });
      await step('edit food', () async {
        app.go(Routes.editFood(crispsId));
        await rshot('h30-bearbeiten');
      });
      await step('barcode scan', () async {
        app.go(Routes.addFoodScan(day, 1));
        await rshot('h31-scan');
      });
      await step('label photo', () async {
        app.go(Routes.addFoodLabel(day, 1));
        await rshot('h32-etikett-foto');
      });
      await step('ai estimate', () async {
        app.go(Routes.addFood(day, 1));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'Börekstange');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_forward_rounded).first);
        await tester.pump(const Duration(seconds: 2));
        await rshot('h33-suche-ki');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tapText('Mit KI schätzen');
        await tester.pump(const Duration(seconds: 3));
        await rshot('h34-ki-schaetzung');
      });
      await step('onboarding', () async {
        app.go(Routes.onboarding);
        await tester.pumpAndSettle();
        bool shows(String text) =>
            find.text(text).hitTestable().evaluate().isNotEmpty;
        for (var i = 1; i <= 16; i++) {
          await rshot('h40-onboarding-${i.toString().padLeft(2, '0')}');
          // "Los geht's" starts on the first screen and saves on the last
          // one: stop there, nothing is saved.
          if (i > 1 && shows("Los geht's")) break;
          final next = [
            'Überspringen',
            'Weiter',
            "Los geht's",
          ].where(shows).firstOrNull;
          if (next == null) {
            // A step without buttons (the plan being built) moves on alone.
            await tester.pump(const Duration(seconds: 3));
            await tester.pumpAndSettle();
            continue;
          }
          await tester.tap(find.text(next).hitTestable().last);
          await tester.pumpAndSettle();
        }
      });

      // "Heute" with the goal and reminder cards of a new user.
      await step('today with cards', () async {
        final withCards = await startApp(
          tester,
          db: db,
          hideCards: false,
          theme: _reviewTheme,
        );
        withCards.go(Routes.today);
        await rshot('h50-heute-karten');
      });
      await step('copy a historical meal and cancel', () async {
        final scope = ProviderScope.containerOf(
          tester.element(find.byType(FoodTrackerApp)),
        );
        scope.read(selectedDayProvider.notifier).set('2026-11-15');
        await tester.pumpAndSettle();
        await tapText('Frühstück vom Vortag übernehmen');
        await rshot('h51-mahlzeit-uebernehmen');
        expect(find.byType(CheckboxListTile), findsNWidgets(3));
        await tester.tap(find.byType(CheckboxListTile).first.hitTestable());
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNWidgets(2));
        await rshot('h52-portionen');
        await close(find.byType(AlertDialog));
        expect(
          await scope
              .read(diaryRepositoryProvider)
              .watchDay('2026-11-15')
              .first,
          isEmpty,
        );
      });

      debugPrint('REVIEW DONE, failed steps: ${failed.length}');
      for (final line in failed) {
        debugPrint('REVIEW FAILED: $line');
      }
      expect(failed, isEmpty);
    },
  );
}

/// Small wrapper so the test can navigate like a user who knows the address.
class GoRouterLike {
  GoRouterLike(this._container);
  final ProviderContainer _container;

  void go(String location, {Object? extra}) =>
      _container.read(routerProvider).go(location, extra: extra);
}
