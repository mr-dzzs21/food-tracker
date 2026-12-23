import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/fasting/fasting.dart';
import 'package:food_tracker/features/fasting/fasting_repository.dart';
import 'package:food_tracker/features/goals/calculator.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/onboarding/onboarding_controller.dart';
import 'package:food_tracker/features/photo/food_choice.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/products/off_client.dart';
import 'package:food_tracker/features/products/product_repository.dart';
import 'package:food_tracker/features/products/simple_foods.dart';
import 'package:food_tracker/features/recipes/recipe.dart';
import 'package:food_tracker/features/recipes/recipe_generator.dart';
import 'package:food_tracker/features/recipes/recipe_repository.dart';
import 'package:food_tracker/router.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_pro_store.dart';
import 'helpers/off_fixtures.dart';
import 'helpers/photo_helpers.dart';
import 'helpers/pro_helpers.dart';
import 'helpers/pump_app.dart';
import 'helpers/recipe_helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = newTestDatabase());
  tearDown(() => db.close().timeout(const Duration(seconds: 10)));
  void tall(WidgetTester t) {
    t.view.physicalSize = const Size(800, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> tab(WidgetTester t, IconData icon) async {
    await t.tap(
      find.descendant(of: find.byType(AppNavBar), matching: find.byIcon(icon)),
    );
    await t.pumpAndSettle();
  }

  Future<void> erase(WidgetTester t) async {
    await tab(t, Icons.person_rounded);
    await t.tap(find.text('Alle Daten löschen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Alles löschen'));
    await t.pumpAndSettle();
    expect(await SharedPreferencesAsync().getKeys(), isEmpty);
  }

  ProviderContainer scope(WidgetTester t) => ProviderScope.containerOf(
    t.element(find.byType(FoodTrackerApp)),
    listen: false,
  );

  test('01 Übersprungene Körperangaben erzeugen kein Ziel', () async {
    final c = ProviderContainer(overrides: testOverrides(db: db))
      ..listen(onboardingControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    final controller = c.read(onboardingControllerProvider.notifier);
    controller.next();
    while (c.read(onboardingControllerProvider).step !=
        OnboardingStep.building) {
      controller.skipStep();
    }
    controller.next();
    await controller.finish();
    final g = await c.read(goalsRepositoryProvider).getGoal();
    expect(g, isNull);
  });
  test('02 Ein übersprungener Wert bleibt ungespeichert', () async {
    final c = ProviderContainer(overrides: testOverrides(db: db))
      ..listen(onboardingControllerProvider, (_, _) {});
    addTearDown(c.dispose);
    final controller = c.read(onboardingControllerProvider.notifier);
    controller.next();
    while (c.read(onboardingControllerProvider).step != OnboardingStep.weight) {
      controller.skipStep();
    }
    controller.update((a) => a.copyWith(weightKg: 91.5));
    while (c.read(onboardingControllerProvider).step !=
        OnboardingStep.building) {
      controller.skipStep();
    }
    controller.next();
    await controller.finish();
    expect(await db.select(db.weightEntries).get(), isEmpty);
    expect(await c.read(goalsRepositoryProvider).getGoal(), isNull);
  });
  testWidgets('04 Ein gespeichertes Alter von 15 verhindert den Fastenstart', (
    t,
  ) async {
    tall(t);
    await GoalsRepository(db, Clock.fixed(testNow)).saveGoal(
      kcal: 2000,
      age: 15,
      sex: Sex.unspecified,
      weightKg: 60,
      heightCm: 170,
      activity: ActivityLevel.low,
      goalType: GoalType.maintain,
    );
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(startedAt: testNow, fastHours: 16),
        );
    await pumpFoodTrackerApp(t, db: db);
    expect(find.text('Fasten starten'), findsNothing);
    expect(await db.select(db.fastingSessions).get(), isEmpty);
    await scope(t).read(fastingRepositoryProvider).start(defaultFastingPlan);
    expect(await db.select(db.fastingSessions).get(), isEmpty);
  });
  testWidgets('05 Nach Löschen verschwinden Rezeptnotiz und Vorschläge', (
    t,
  ) async {
    tall(t);
    final ai = FakeRecipeGenerator();
    await pumpFoodTrackerApp(
      t,
      db: db,
      extraOverrides: [ai.override],
      intPreferences: {'meal_ai_consent_version': mealAiConsentVersion},
    );
    await tab(t, Icons.restaurant_menu_rounded);
    await t.enterText(find.byType(TextField), 'Meine private Testnotiz');
    await t.tap(find.text('3 Rezepte vorschlagen'));
    await t.pumpAndSettle();
    expect(ai.requests, hasLength(1));
    expect(scope(t).read(recipeSuggestionsProvider)?.hasValue, isTrue);
    await erase(t);
    await tab(t, Icons.restaurant_menu_rounded);
    final note = t.widget<TextField>(find.byType(TextField)).controller?.text;
    final ideas = scope(t).read(recipeSuggestionsProvider)?.hasValue;
    expect([note, ideas == true], ['', false]);
  });
  testWidgets(
    '06 Der alte Fastenplan und der bestätigte Hinweis werden zurückgesetzt',
    (t) async {
      tall(t);
      await pumpFoodTrackerApp(
        t,
        db: db,
        intPreferences: {'fasting_plan_hours': 20},
        boolPreferences: {FastingHintSetting.key: true},
      );
      final c = scope(t);
      expect(await c.read(fastingHintSeenProvider.future), true);
      expect((await c.read(fastingPlanProvider.future)).fastHours, 20);
      await erase(t);
      expect(
        [
          await c.read(fastingHintSeenProvider.future),
          (await c.read(fastingPlanProvider.future)).fastHours,
        ],
        [false, 16],
      );
    },
  );
  testWidgets(
    '07 Kontingent bei drei Rezeptanfragen pro Tag nennt nur bekannte Restmenge',
    (t) async {
      tall(t);
      final ai = FakeRecipeGenerator(
        ideas: RecipeIdeas(
          recipes: demoRecipes('de'),
          remainingToday: proDailyRecipes - 1,
        ),
      );
      final store = FakeProStore();
      await pumpFoodTrackerApp(
        t,
        db: db,
        extraOverrides: [
          ai.override,
          ...proOverrides(
            store: store,
            status: FakeProStatus(const ProStatus(pro: true)),
          ),
        ],
        intPreferences: {'meal_ai_consent_version': mealAiConsentVersion},
      );
      await tab(t, Icons.restaurant_menu_rounded);
      await t.tap(find.text('3 Rezepte vorschlagen'));
      await t.pumpAndSettle();
      expect(ai.requests, hasLength(1));
      expect(
        find.textContaining('Heute verbleibende Anfragen · 2'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    '07b Serverzeit und Tarifwechsel entfernen das alte Rezeptlimit',
    (t) async {
      tall(t);
      var now = testNow;
      final reset = now.add(const Duration(seconds: 30));
      final ai = FakeRecipeGenerator(
        ideas: RecipeIdeas(
          recipes: demoRecipes('de'),
          remainingToday: 2,
          limitToday: 3,
          resetAt: reset.toUtc(),
        ),
      );
      final status = FakeProStatus(const ProStatus(pro: true));
      await pumpFoodTrackerApp(
        t,
        db: db,
        clock: Clock(() => now),
        extraOverrides: [
          ai.override,
          ...proOverrides(store: FakeProStore(), status: status),
        ],
        intPreferences: photoConsentGiven,
      );
      await tab(t, Icons.restaurant_menu_rounded);
      await t.tap(find.text('3 Rezepte vorschlagen'));
      await t.pumpAndSettle();
      final count = find.textContaining('Heute noch 2 von 3 Anfragen');
      expect(count, findsOneWidget);
      status.set(const ProStatus(pro: false));
      await t.pumpAndSettle();
      expect(count, findsNothing);
      status.set(const ProStatus(pro: true));
      await t.pumpAndSettle();
      expect(count, findsOneWidget);
      now = reset;
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      expect(count, findsNothing);
      expect(ai.requests, hasLength(1));
    },
  );
  test('09 Späte Barcode-Antwort wird nach Reset verworfen', () async {
    final started = Completer<void>();
    final reply = Completer<void>();
    var now = testNow;
    final clock = Clock(() => now);
    var n = 0;
    final client = OpenFoodFactsClient(
      MockClient((_) async {
        if (++n == 2) {
          started.complete();
          await reply.future;
        }
        return jsonResponse(fixtureText('crisps.json'));
      }),
      userAgent: 'test',
      clock: clock,
    );
    final repo = ProductRepository(db, client, clock);
    const code = '4003586100313';
    await repo.lookupBarcode(code);
    now = now.add(const Duration(days: 31));
    await repo.lookupBarcode(code);
    await started.future;
    await db.deleteAllData();
    expect(await db.select(db.foods).get(), isEmpty);
    reply.complete();
    await Future<void>.delayed(Duration.zero);
    await db.transaction(() async {
      expect(await db.select(db.foods).get(), isEmpty);
    });
  });

  testWidgets(
    '10 Bei lokalem Treffer wird der Begriff erst auf Wunsch online gesucht',
    (t) async {
      tall(t);
      final requests = <Uri>[];
      final slot = (await db.select(db.mealSlots).get()).first.id;
      final client = MockClient((request) async {
        requests.add(request.url);
        return jsonResponse(fixtureText('search_haferflocken.json'));
      });
      await pumpFoodTrackerApp(
        t,
        db: db,
        client: client,
        simpleFoods: const [
          SimpleFood(
            key: 'skyr-natur',
            nameDe: 'Skyr natur',
            nameEn: 'Plain skyr',
            nutrients: Nutrients(kcal: 64),
          ),
        ],
      );
      unawaited(
        scope(t).read(routerProvider).push(Routes.addFood('2026-11-14', slot)),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'skyr');
      await t.pump(const Duration(milliseconds: 300));
      await t.pump();
      expect(find.text('Skyr natur'), findsOneWidget);
      expect(requests, isEmpty);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(requests, isEmpty);
      await t.tap(find.text('Marken online bei Open Food Facts suchen'));
      await t.pumpAndSettle();
      expect(requests.map((u) => u.queryParameters['q']).toList(), [
        'skyr countries:"en:germany"',
      ]);
    },
  );

  test('11 Die Untergrenze verhindert das gewählte Tempo', () {
    const a = OnboardingAnswers(
      direction: WeightDirection.lose,
      sex: Sex.female,
      age: 65,
      heightCm: 155,
      weightKg: 60,
      targetKg: 55,
      pace: GoalType.lose,
      activity: ActivityLevel.low,
    );
    final r = a.result;
    expect(r.wasClamped, isTrue);
    expect(projectedWeeks(a.input, a.targetKg), isNull);
  });

  testWidgets('12 Pro bietet bei negativem Abgleich eine erneute Prüfung an', (
    t,
  ) async {
    tall(t);
    final store = FakeProStore();
    final status = FakeProStatus();
    await pumpFoodTrackerApp(
      t,
      db: db,
      extraOverrides: proOverrides(store: store, status: status),
    );
    await tab(t, Icons.person_rounded);
    await t.tap(find.text('Mealtrack AI Pro'));
    await t.pumpAndSettle();
    await t.tap(find.byType(CtaButton));
    await t.pump();
    store.emit(const ProPurchased('test'));
    await t.pumpAndSettle();
    // Ein veralteter Beleg kann eine reguläre 200-Antwort ohne aktives Abo ergeben.
    status.set(const ProStatus(pro: false, freeLeft: 8));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 60));
    expect(find.text('Pro wird freigeschaltet …'), findsNothing);
    expect(find.text('Kauf erneut prüfen'), findsOneWidget);
  });

  final foods = [
    for (final key in ['bls', 'usda', 'off'])
      ...parseSimpleFoods(
        File('assets/data/simple_foods_$key.tsv').readAsStringSync(),
      ),
  ];
  final bls = parseBasicFoods(
    File('assets/data/bls_4_0.tsv').readAsStringSync(),
  );

  testWidgets(
    '13 Die Fotoansicht bucht 250 ml milk als Getränk, wenn die Auswahl bestätigt wird',
    (t) async {
      tall(t);
      const milk = RecognizedFood(
        name: 'milk',
        grams: 250,
        minGrams: 230,
        maxGrams: 270,
        isLiquid: true,
        per100: Nutrients(kcal: 62),
        confidence: RecognitionConfidence.high,
      );
      final ai = FakeMealRecognizer(
        result: const MealRecognition(items: [milk]),
      );
      final slot = (await db.select(db.mealSlots).get()).first.id;
      await pumpFoodTrackerApp(
        t,
        db: db,
        locale: const Locale('en'),
        simpleFoods: foods,
        basicFoods: bls,
        intPreferences: photoConsentGiven,
        extraOverrides: photoOverrides(
          recognizer: ai,
          picker: FakeMealPhotoPicker(),
        ),
      );
      unawaited(
        scope(t).read(routerProvider).push(Routes.addFood('2026-11-14', slot)),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Take a photo'));
      await t.pumpAndSettle();
      await t.tap(find.text('Take photo'));
      await t.pumpAndSettle();
      expect(find.text('Milk bun'), findsNothing);
      expect(await db.select(db.diaryEntries).get(), isEmpty);
      await t.tap(find.text('Add 1 entry'));
      await t.pumpAndSettle();
      final entry = (await db.select(db.diaryEntries).get()).single;
      expect(
        [entry.name, entry.isLiquid, entry.amount, entry.kcal],
        ['Milk 3.5 %', true, 250, 62],
      );
    },
  );

  test(
    '14 Zuordnung von 135 Beispielnamen mit den gebündelten Lebensmitteln',
    () {
      final simple = SimpleFoodIndex(foods);
      final basic = BasicFoodIndex(bls);
      final rows = File('test/fixtures/photo_catalog.tsv')
          .readAsLinesSync()
          .skip(1);
      expect(rows, hasLength(135));
      final differences = <String>[];
      for (final line in rows) {
        final [lang, name, unit, expected] = line.split('\t');
        final match = matchRecognizedFood(
          RecognizedFood(
            name: name,
            grams: 100,
            minGrams: 80,
            maxGrams: 120,
            isLiquid: unit == 'ml',
          ),
          languageCode: lang,
          simpleFoods: simple,
          basicFoods: basic,
        );
        if ((match?.nameFor(lang) ?? '-') != expected) {
          differences.add(
            '$lang / $name / $expected / ${match?.nameFor(lang)}',
          );
        }
        if (match != null) {
          expect(match.isLiquid, unit == 'ml', reason: '$lang / $name');
        }
      }
      expect(differences, isEmpty);
    },
  );
}
