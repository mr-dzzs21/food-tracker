import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/recipes/recipe.dart';
import 'package:food_tracker/features/recipes/recipe_page.dart';
import 'package:food_tracker/router.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/recipe_helpers.dart';

void main() {
  late AppDatabase db;
  late FakeRecipeGenerator ai;

  setUp(() {
    db = newTestDatabase();
    ai = FakeRecipeGenerator();
  });
  tearDown(() => db.close());

  Future<int> slotId(String builtIn) async => (await (db.select(
    db.mealSlots,
  )..where((s) => s.builtIn.equals(builtIn))).getSingle()).id;

  /// Starts the app on a tall screen (testNow: 14 Nov, 12:00) and opens the
  /// "Rezepte" tab.
  Future<GoRouter> openRecipes(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
    FakeRecipeGenerator? generator,
    int? aiConsentVersion = mealAiConsentVersion,
  }) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      extraOverrides: [(generator ?? ai).override],
      intPreferences: {'meal_ai_consent_version': ?aiConsentVersion},
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.bySemanticsLabel(
          locale.languageCode == 'en' ? 'Recipes' : 'Rezepte',
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
  }

  Future<void> suggest(WidgetTester tester) async {
    await tester.tap(find.text('3 Rezepte vorschlagen'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows what is open today and the target of the meal of the '
      'time', (tester) async {
    await openRecipes(tester);

    // No goal: the reference intakes.
    expect(find.text('2.000 kcal · 50 g Eiweiß'), findsOneWidget);
    expect(find.textContaining('Richtwert'), findsOneWidget);
    // 12:00 → lunch; lunch, snacks and dinner share what is open.
    expect(
      find.text('Ein Rezept mit etwa 800 kcal und mindestens 20 g Eiweiß.'),
      findsOneWidget,
    );
    expect(find.text('5 Vorschläge pro Tag', findRichText: true), findsNothing);
    expect(
      find.textContaining('Eine Anfrage liefert bis zu drei Rezepte'),
      findsOneWidget,
    );
    expect(find.textContaining('an den KI-Server'), findsOneWidget);
    // Nothing is sent before the tap.
    expect(ai.requests, isEmpty);
    expect(
      find.textContaining('Noch keine Rezepte gespeichert'),
      findsOneWidget,
    );
  });

  testWidgets('another meal changes the target', (tester) async {
    await openRecipes(tester);
    await tester.tap(find.text('Abendessen'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ein Rezept mit etwa 1.200 kcal und mindestens 50 g Eiweiß.'),
      findsOneWidget,
    );
  });

  testWidgets('asks the AI with meal, targets, goal, wishes and note; shows '
      'the suggestions', (tester) async {
    await db
        .into(db.userGoal)
        .insert(
          UserGoalCompanion.insert(
            id: const Value(1),
            kcal: 1800,
            protein: const Value(120),
            goalType: const Value(GoalType.lose),
            updatedAt: testNow,
          ),
        );
    await db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            day: '2026-11-14',
            mealSlotId: await slotId('breakfast'),
            name: 'Haferflocken',
            amount: 100,
            isLiquid: const Value(false),
            kcal: const Value(500),
            protein: const Value(30),
            createdAt: testNow,
          ),
        );
    ai.gate = Completer<void>();
    await openRecipes(tester);
    expect(find.text('1.300 kcal · 90 g Eiweiß'), findsOneWidget);
    expect(find.textContaining('Richtwert'), findsNothing);

    await tester.tap(find.text('Schnell'));
    await tester.tap(find.text('Eiweißreich'));
    await tester.enterText(find.byType(TextField), '  Reis   und Eier ');
    await tester.pump();
    await tester.tap(find.text('3 Rezepte vorschlagen'));
    await tester.pump();
    expect(find.text('Die KI denkt sich Rezepte aus …'), findsOneWidget);

    ai.gate!.complete();
    await tester.pumpAndSettle();
    expect(
      ai.requests.single,
      const RecipeRequest(
        meal: RecipeMeal.lunch,
        // 1,300 kcal and 90 g open; lunch, snacks and dinner: 40 %.
        kcal: 520,
        protein: 36,
        goal: RecipeGoal.lose,
        wishes: {RecipeWish.quick, RecipeWish.highProtein},
        note: 'Reis und Eier',
      ),
    );
    expect(ai.languages.single, 'de');
    expect(find.text('Vorschläge'), findsOneWidget);
    expect(find.text('Gemüse-Eier-Reis'), findsOneWidget);
    expect(find.text('20 Min. · 566 kcal · 22 g Eiweiß'), findsOneWidget);
    expect(find.text('Rote-Linsen-Bowl'), findsOneWidget);
    expect(
      find.textContaining('Heute verbleibende Anfragen · 4'),
      findsOneWidget,
    );
    expect(find.text('3 neue Rezepte vorschlagen'), findsOneWidget);
  });

  testWidgets('a suggestion: ingredients, steps, values; "Speichern" keeps '
      'it on the tab, tapping again removes it', (tester) async {
    final router = await openRecipes(tester);
    await suggest(tester);
    await tester.tap(find.text('Gemüse-Eier-Reis'));
    await tester.pumpAndSettle();

    expect(find.byType(RecipePage), findsOneWidget);
    expect(
      router.state.uri.toString(),
      Routes.recipeIdea(0, mealId: await slotId('lunch')),
    );
    expect(find.text('1 Portion · 350 g · 20 Min.'), findsOneWidget);
    expect(find.textContaining('KI aus den Zutaten geschätzt'), findsOneWidget);
    expect(find.text('566'), findsOneWidget);
    expect(find.text('22 g'), findsOneWidget);
    expect(find.text('2 Eier · 120 g'), findsOneWidget);
    expect(find.text('70 g'), findsOneWidget);
    expect(find.text('Paprika würfeln und im Öl anbraten.'), findsOneWidget);
    // The page covers the tab bar.
    expect(find.byType(AppNavBar).hitTestable(), findsNothing);

    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Gespeichert'), findsOneWidget);
    expect(await db.select(db.savedRecipes).get(), hasLength(1));

    router.pop();
    await tester.pumpAndSettle();
    // Under "Gespeichert" on the tab (and as a suggestion above).
    expect(find.text('Gemüse-Eier-Reis'), findsNWidgets(2));
    expect(find.textContaining('Noch keine Rezepte gespeichert'), findsNothing);

    // A saved recipe opens from the list; removing it goes back.
    await tester.tap(find.text('Gemüse-Eier-Reis').last);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, startsWith('/recipes/saved/'));
    await tester.tap(find.text('Gespeichert'));
    await tester.pumpAndSettle();
    expect(find.text('Nicht mehr gespeichert'), findsOneWidget);
    expect(find.byType(RecipePage), findsNothing);
    expect(await db.select(db.savedRecipes).get(), isEmpty);
    expect(
      find.textContaining('Noch keine Rezepte gespeichert'),
      findsOneWidget,
    );
  });

  testWidgets('"Gekocht – eintragen" stores the recipe as a food and adds a '
      'portion to the chosen meal', (tester) async {
    final router = await openRecipes(tester);
    await tester.tap(find.text('Abendessen'));
    await tester.pumpAndSettle();
    await suggest(tester);
    await tester.tap(find.text('Gemüse-Eier-Reis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gekocht – eintragen'));
    await tester.pumpAndSettle();

    final food = (await db.select(db.foods).get()).single;
    expect(food.source, FoodSource.aiEstimate);
    expect(food.name, 'Gemüse-Eier-Reis');
    expect(food.servingSize, 350);
    expect(food.servingLabel, '1 Portion');
    // 566 kcal in 350 g.
    expect(food.kcal, closeTo(161.7, 0.01));
    final dinner = await slotId('dinner');
    expect(
      router.state.uri.toString(),
      Routes.food(food.id, day: '2026-11-14', mealId: dinner),
    );

    // The product page's button adds one portion.
    await tester.tap(find.byType(CtaButton));
    await tester.pumpAndSettle();
    final entry = (await db.select(db.diaryEntries).get()).single;
    expect(entry.name, 'Gemüse-Eier-Reis');
    expect(entry.mealSlotId, dinner);
    expect(entry.amount, 350);
    expect(entry.kcal! * entry.amount / 100, closeTo(566, 0.5));
    // Back on the recipe, with a note where it went.
    expect(find.byType(RecipePage), findsOneWidget);
    expect(find.text('Zum Abendessen hinzugefügt'), findsOneWidget);
  });

  testWidgets('failures: a text for each; retry only where it can help', (
    tester,
  ) async {
    ai.failure = const RecipeOffline();
    await openRecipes(tester);
    await suggest(tester);
    expect(find.textContaining('Du bist offline'), findsOneWidget);
    ai.failure = null;
    await tester.tap(find.text('Nochmal versuchen'));
    await tester.pumpAndSettle();
    expect(find.text('Gemüse-Eier-Reis'), findsOneWidget);
    expect(ai.requests, hasLength(2));

    ai.failure = const RecipeDailyLimit(limit: 5);
    await tester.tap(find.text('3 neue Rezepte vorschlagen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('alle 5 Vorschläge verbraucht'), findsOneWidget);
    expect(find.text('Nochmal versuchen'), findsNothing);
    expect(
      find.textContaining('Heute verbleibende Anfragen · 0'),
      findsOneWidget,
    );

    ai.failure = const RecipeNotPossible();
    await tester.tap(find.text('3 Rezepte vorschlagen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('keine Rezepte ein'), findsOneWidget);
  });

  testWidgets('free AI actions used up: „Mealtrack AI Pro holen“ opens the '
      'paywall', (tester) async {
    ai.failure = const RecipeProRequired();
    await openRecipes(tester);
    await suggest(tester);
    expect(
      find.textContaining('Gratis-KI-Aktionen sind aufgebraucht'),
      findsOneWidget,
    );
    expect(find.text('Nochmal versuchen'), findsNothing);
    await tester.tap(find.text('Mealtrack AI Pro holen'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  testWidgets('a suggestion that is gone (new session) says so', (
    tester,
  ) async {
    final router = await openRecipes(tester);
    unawaited(router.push(Routes.recipeIdea(2)));
    await tester.pumpAndSettle();
    expect(find.text('Dieses Rezept ist nicht mehr da.'), findsOneWidget);
  });

  testWidgets('without the AI permission: asks first; "Nicht jetzt" sends '
      'nothing, "Erlauben" asks the AI; a permission for an older text counts '
      'as none', (tester) async {
    await openRecipes(tester, aiConsentVersion: mealAiConsentVersion - 1);

    await suggest(tester);
    expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
    await tester.tap(find.text('Nicht jetzt'));
    await tester.pumpAndSettle();
    expect(ai.requests, isEmpty);

    await suggest(tester);
    await tester.tap(find.text('Erlauben'));
    await tester.pumpAndSettle();
    expect(ai.requests, hasLength(1));
  });

  testWidgets('a build without AI says so and sends nothing', (tester) async {
    await pumpFoodTrackerApp(
      tester,
      db: db,
      extraOverrides: [_Unavailable().override],
    );
    expect(find.text('Rezepte'), findsNothing);
    expect(find.text('3 Rezepte vorschlagen'), findsNothing);
  });

  testWidgets('the test AI is marked', (tester) async {
    await openRecipes(tester, generator: FakeRecipeGenerator(demo: true));
    expect(find.textContaining('Test-KI'), findsOneWidget);
  });

  testWidgets('English texts', (tester) async {
    await openRecipes(tester, locale: const Locale('en'));
    expect(find.text('2,000 kcal · 50 g protein'), findsOneWidget);
    expect(
      find.text('A recipe with about 800 kcal and at least 20 g protein.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Suggest 3 recipes'));
    await tester.pumpAndSettle();
    expect(ai.languages.single, 'en');
    expect(find.text('Vegetable egg fried rice'), findsOneWidget);
    expect(find.text('20 min · 566 kcal · 22 g protein'), findsOneWidget);
  });

  testWidgets('phone size at text scale 2.0: no overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = await openRecipes(tester);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('3 Rezepte vorschlagen'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('3 Rezepte vorschlagen'));
    await tester.pumpAndSettle();
    unawaited(router.push(Routes.recipeIdea(0)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _Unavailable extends FakeRecipeGenerator {
  @override
  bool get isAvailable => false;
}
