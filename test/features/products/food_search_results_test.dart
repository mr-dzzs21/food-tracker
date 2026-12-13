import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/estimate/food_estimate.dart';
import 'package:food_tracker/features/estimate/food_estimator.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/food_picture.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/products/simple_foods.dart';
import 'package:food_tracker/features/products/widgets/ai_estimate_pill.dart';
import 'package:food_tracker/features/products/widgets/food_picture_view.dart';
import 'package:food_tracker/features/products/widgets/food_result_row.dart';
import 'package:food_tracker/features/products/widgets/food_search_results.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/estimate_helpers.dart';
import '../../helpers/off_fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/scan_helpers.dart';

const _noHits = '{"hits": [], "count": 0, "page": 1, "page_count": 0}';

const _simpleFoods = [
  SimpleFood(
    order: 1,
    key: 'skyr-natur',
    nameDe: 'Skyr natur',
    nameEn: 'Skyr, plain',
    nutrients: Nutrients(kcal: 64),
    portionGrams: 150,
    portionDe: '1 Portion',
    portionEn: '1 serving',
    blsCode: 'M710100',
  ),
  SimpleFood(
    order: 2,
    key: 'skyr-vanille',
    nameDe: 'Skyr Vanille',
    nameEn: 'Skyr, vanilla',
    nutrients: Nutrients(kcal: 75),
    offProductCount: 23,
  ),
];

const _basicFoods = [
  BasicFood(
    code: 'M710100',
    nameDe: 'Skyr, Frischkäse < 10 % Fett i. Tr.',
    nameEn: 'Skyr, fresh cheese < 10 % fat in dry matter',
    nutrients: Nutrients(kcal: 64),
  ),
];

/// What the screen shows: the search text and the online search text.
typedef _Search = ({String query, String? online});

void main() {
  late AppDatabase db;
  late List<int> opened;
  late List<http.Request> offRequests;
  late String offAnswer;
  late ValueNotifier<_Search> search;

  setUp(() {
    db = newTestDatabase();
    opened = [];
    offRequests = [];
    offAnswer = _noHits;
    search = ValueNotifier((query: 'Börekstange', online: 'Börekstange'));
  });

  tearDown(() async {
    search.dispose();
    await db.close();
  });

  /// The search results on a tall screen; [estimator] `null` = a build
  /// without the AI server.
  Future<void> pumpResults(
    WidgetTester tester, {
    FoodEstimator? estimator,
    Locale locale = const Locale('de'),
    Size size = const Size(800, 3000),
    bool aiConsent = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      offRequests.add(request);
      return jsonResponse(offAnswer);
    });
    await pumpWidgetInApp(
      tester,
      Scaffold(
        body: ValueListenableBuilder(
          valueListenable: search,
          builder: (context, value, _) => ListView(
            children: [
              FoodSearchResults(
                query: value.query,
                onlineQuery: value.online,
                onOpenFood: opened.add,
                onOpenProduct: (_) {},
              ),
            ],
          ),
        ),
      ),
      db: db,
      locale: locale,
      simpleFoods: _simpleFoods,
      basicFoods: _basicFoods,
      extraOverrides: [
        offClientWithoutDelays(client),
        if (estimator != null)
          foodEstimatorProvider.overrideWithValue(estimator),
        if (aiConsent) mealAiConsentProvider.overrideWith(_AiAllowed.new),
      ],
    );
  }

  Future<void> show(WidgetTester tester, String query, {String? online}) async {
    search.value = (query: query, online: online);
    await tester.pumpAndSettle();
  }

  Finder button() => find.text('Mit KI schätzen');

  group('"Mit KI schätzen"', () {
    testWidgets('a build without the AI server has no button', (tester) async {
      await pumpResults(tester);

      expect(find.text('Markenprodukte (Deutschland)'), findsOneWidget);
      expect(find.text('Nicht das Richtige dabei?'), findsNothing);
      expect(button(), findsNothing);
    });

    testWidgets('shown at the end once the online search started; nothing is '
        'sent without a tap', (tester) async {
      final fake = FakeFoodEstimator();
      search.value = (query: 'Börekstange', online: null);
      await pumpResults(tester, estimator: fake);
      // Still typing: no online search yet, no button.
      expect(button(), findsNothing);

      await show(tester, 'Börekstange', online: 'Börekstange');
      expect(find.text('Nicht das Richtige dabei?'), findsOneWidget);
      expect(button(), findsOneWidget);
      expect(
        find.text('Dein Suchbegriff geht dafür an den KI-Server.'),
        findsOneWidget,
      );
      // At the end: below the brand products.
      expect(
        tester.getTopLeft(button()).dy,
        greaterThan(
          tester.getTopLeft(find.text('Markenprodukte (Deutschland)')).dy,
        ),
      );
      expect(fake.calls, isEmpty);

      // One character is too short for an estimate.
      await show(tester, 'B', online: 'B');
      expect(button(), findsNothing);
      expect(fake.calls, isEmpty);
    });

    testWidgets('a restaurant chain: the card comes first and asks about '
        'the chain; nothing is sent without a tap', (tester) async {
      final fake = FakeFoodEstimator();
      await pumpResults(tester, estimator: fake);

      await show(
        tester,
        "Hamburger McDonald's",
        online: "Hamburger McDonald's",
      );
      expect(find.text("Etwas von McDonald's?"), findsOneWidget);
      expect(
        find.text(
          'Die KI kennt viele Produkte der Kette. Die Werte sind '
          'Schätzungen, prüf sie kurz.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nicht das Richtige dabei?'), findsNothing);
      expect(button(), findsOneWidget);
      // First: above the brand products.
      expect(
        tester.getTopLeft(button()).dy,
        lessThan(
          tester.getTopLeft(find.text('Markenprodukte (Deutschland)')).dy,
        ),
      );
      expect(fake.calls, isEmpty);

      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(fake.calls.single.query, "Hamburger McDonald's");
    });

    testWidgets('tap: loading, then the variants marked "KI-Schätzung"; '
        'tapping one stores it and opens it', (tester) async {
      final fake = FakeFoodEstimator(hold: true);
      await pumpResults(tester, estimator: fake);

      await tester.tap(button());
      await tester.pump();
      expect(find.text('Die KI schätzt typische Varianten …'), findsOneWidget);
      expect(button(), findsNothing);
      expect(fake.calls, [(query: 'Börekstange', languageCode: 'de')]);

      fake.release();
      await tester.pumpAndSettle();

      expect(find.text('KI-Schätzung'), findsNWidgets(3)); // title + 2 pills
      expect(find.byType(AiEstimatePill), findsNWidgets(2));
      expect(find.text('Börekstange mit Käse'), findsOneWidget);
      expect(find.text('Börekstange mit Spinat'), findsOneWidget);
      expect(find.text('1 Stück (90 g)'), findsNWidgets(2));
      expect(find.text('280 kcal'), findsOneWidget);
      expect(find.textContaining('Von der KI geschätzt'), findsOneWidget);
      // No check mark: not checked data.
      expect(find.byIcon(Icons.verified_rounded), findsNothing);

      await tester.tap(find.text('Börekstange mit Käse'));
      await tester.pumpAndSettle();

      final food = (await db.select(db.foods).get()).single;
      expect(opened, [food.id]);
      expect(food.source, FoodSource.aiEstimate);
      expect(food.externalId, 'börekstange mit käse');
      expect(food.name, 'Börekstange mit Käse');
      expect((food.servingSize, food.servingLabel), (90, '1 Stück'));
      expect(food.isLiquid, isFalse);
      expect(food.kcal, 280);
      expect(food.saturatedFat, isNull);
      expect(fake.calls, hasLength(1));
    });

    testWidgets('without the AI permission: asks first; "Nicht jetzt" sends '
        'nothing, "Erlauben" starts the estimate', (tester) async {
      final fake = FakeFoodEstimator();
      await pumpResults(tester, estimator: fake, aiConsent: false);

      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
      await tester.tap(find.text('Nicht jetzt'));
      await tester.pumpAndSettle();
      expect(fake.calls, isEmpty);
      expect(button(), findsOneWidget);

      await tester.tap(button());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erlauben'));
      await tester.pumpAndSettle();
      expect(fake.calls, hasLength(1));
      expect(find.text('Börekstange mit Käse'), findsOneWidget);
    });

    testWidgets('kept per search term: a new term shows the button again, '
        'coming back shows the variants without asking again; the stored one '
        'is found on the device', (tester) async {
      final fake = FakeFoodEstimator();
      await pumpResults(tester, estimator: fake);
      await tester.tap(button());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Börekstange mit Spinat'));
      await tester.pumpAndSettle();

      await show(tester, 'Brezel', online: 'Brezel');
      expect(button(), findsOneWidget);
      expect(find.text('Börekstange mit Käse'), findsNothing);

      await show(tester, 'Börekstange', online: 'Börekstange');
      expect(button(), findsNothing);
      expect(find.text('Börekstange mit Käse'), findsOneWidget);
      expect(fake.calls, hasLength(1));

      // "Auf deinem Gerät": the stored estimate, with its pill.
      expect(find.text('Auf deinem Gerät'), findsOneWidget);
      final local = find.ancestor(
        of: find.text('Börekstange mit Spinat'),
        matching: find.byType(FoodResultRow),
      );
      expect(local, findsNWidgets(2)); // on the device and in the estimate
      expect(
        find.descendant(of: local.first, matching: find.byType(AiEstimatePill)),
        findsOneWidget,
      );
    });

    testWidgets('daily limit: says how many per day, no retry', (tester) async {
      final fake = FakeFoodEstimator(
        failure: const EstimateDailyLimit(limit: 20),
      );
      await pumpResults(tester, estimator: fake);
      await tester.tap(button());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Für heute sind die KI-Schätzungen aufgebraucht (20 pro Tag). '
          "Morgen geht's weiter.",
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
    });

    testWidgets('free AI actions used up: „Mealtrack AI Pro holen“ opens the '
        'paywall', (tester) async {
      final fake = FakeFoodEstimator(failure: const EstimateProRequired());
      await pumpResults(tester, estimator: fake);
      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Deine Gratis-KI-Aktionen sind aufgebraucht. Mit Mealtrack AI Pro geht's "
          'weiter.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
      await tester.tap(find.text('Mealtrack AI Pro holen'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    testWidgets('not food: friendly text', (tester) async {
      final fake = FakeFoodEstimator(failure: const EstimateNotFood());
      search.value = (query: 'Stein', online: 'Stein');
      await pumpResults(tester, estimator: fake);
      await tester.tap(button());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Dazu kann die KI nichts schätzen – ist das ein Lebensmittel oder '
          'Getränk?',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
    });

    testWidgets('offline: "Nochmal versuchen" asks again', (tester) async {
      final fake = FakeFoodEstimator(failure: const EstimateOffline());
      await pumpResults(tester, estimator: fake);
      await tester.tap(button());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Du bist offline. Für die KI-Schätzung brauchst du Internet.',
        ),
        findsOneWidget,
      );
      fake.failure = null;
      await tester.tap(find.text('Nochmal versuchen'));
      await tester.pumpAndSettle();

      expect(find.text('Börekstange mit Käse'), findsOneWidget);
      expect(fake.calls, hasLength(2));
    });

    testWidgets('English texts', (tester) async {
      final fake = FakeFoodEstimator(
        failure: const EstimateDailyLimit(limit: 20),
      );
      await pumpResults(tester, estimator: fake, locale: const Locale('en'));

      expect(find.text("Not what you're looking for?"), findsOneWidget);
      expect(
        find.text('For this, your search term is sent to the AI server.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Estimate with AI'));
      await tester.pumpAndSettle();
      expect(fake.calls.single.languageCode, 'en');
      expect(
        find.text(
          "You've used up today's AI estimates (20 per day). You can "
          'continue tomorrow.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('phone size at text scale 2.0: no overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      search.value = (query: 'Börekstange', online: 'Börekstange');
      await pumpResults(
        tester,
        estimator: FakeFoodEstimator(),
        size: const Size(390, 844),
      );
      // Very big text: no pictures, the words need the room.
      expect(find.byType(FoodThumb), findsNothing);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(button(), 200, scrollable: list);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(button());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Börekstange mit Spinat'),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('checked values', () {
    testWidgets('simple and BLS foods get the check, brand products and own '
        'foods do not', (tester) async {
      final semantics = tester.ensureSemantics();
      offAnswer = fixtureText('search_haferflocken.json');
      await db
          .into(db.foods)
          .insert(
            FoodsCompanion.insert(
              source: FoodSource.user,
              name: 'Skyr mit Honig',
              kcal: const Value(120),
              createdAt: testNow,
            ),
          );
      search.value = (query: 'skyr', online: 'skyr');
      await pumpResults(tester);
      await tester.tap(find.text('Weitere Lebensmittel (BLS)'));
      await tester.pumpAndSettle();

      Finder checkIn(String name) => find.descendant(
        of: find.ancestor(
          of: find.text(name),
          matching: find.byType(FoodResultRow),
        ),
        matching: find.byIcon(Icons.verified_rounded),
      );
      expect(checkIn('Skyr natur'), findsOneWidget); // BLS values
      expect(checkIn('Skyr Vanille'), findsOneWidget); // OFF average
      expect(checkIn('Skyr, Frischkäse < 10 % Fett i. Tr.'), findsOneWidget);
      expect(checkIn('Skyr mit Honig'), findsNothing); // own food
      expect(checkIn('Zarte Haferflocken'), findsNothing); // brand product
      expect(find.byIcon(Icons.verified_rounded), findsNWidgets(3));

      // Screen readers say it as part of the row.
      expect(
        find.bySemanticsLabel(
          RegExp('Skyr natur.*geprüfte Werte', dotAll: true),
        ),
        findsOneWidget,
      );
      // Only for the search ("Lebensmittel"): no estimate offered here.
      expect(button(), findsNothing);
      semantics.dispose();
    });

    testWidgets('every row starts with a small picture: the photo of a brand '
        'product, the picture of a simple food, a placeholder otherwise', (
      tester,
    ) async {
      offAnswer = fixtureText('search_haferflocken.json');
      search.value = (query: 'skyr', online: 'skyr');
      await pumpResults(tester);

      FoodPicture? pictureOf(String name) => tester
          .widget<FoodThumb>(
            find.descendant(
              of: find.ancestor(
                of: find.text(name),
                matching: find.byType(FoodResultRow),
              ),
              matching: find.byType(FoodThumb),
            ),
          )
          .picture;
      expect(pictureOf('Skyr natur'), const SimplePicture('skyr-natur'));
      expect(pictureOf('Zarte Haferflocken'), isA<OffPicture>());
      expect(
        find.byType(FoodThumb),
        findsNWidgets(find.byType(FoodResultRow).evaluate().length),
      );
    });

    testWidgets('English label for screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      search.value = (query: 'skyr', online: null);
      await pumpResults(tester, locale: const Locale('en'));

      expect(
        find.bySemanticsLabel(
          RegExp('Skyr, plain.*checked values', dotAll: true),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });
}

/// The AI permission as already given (the store of the test is empty).
class _AiAllowed extends MealAiConsent {
  @override
  Future<bool> build() async => true;
}
