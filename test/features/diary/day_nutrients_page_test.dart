import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/day_nutrients_page.dart';
import 'package:food_tracker/router.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  Future<int> slotId(String builtIn) async => (await (db.select(
    db.mealSlots,
  )..where((s) => s.builtIn.equals(builtIn))).getSingle()).id;

  /// Cola (lots of sugar), Müsli and a Brötchen whose label had no sugar,
  /// saturates or fibre value – on 14 Nov (testNow).
  Future<void> logDay() async {
    final lunch = await slotId('lunch');
    Future<void> add(
      String name,
      double amount, {
      required double kcal,
      required double carbs,
      double? sugars,
      required double protein,
      required double fat,
      double? saturatedFat,
      double? fibre,
      required double salt,
    }) => db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            day: '2026-11-14',
            mealSlotId: lunch,
            name: name,
            amount: amount,
            isLiquid: const Value(false),
            kcal: Value(kcal),
            carbs: Value(carbs),
            sugars: Value(sugars),
            protein: Value(protein),
            fat: Value(fat),
            saturatedFat: Value(saturatedFat),
            fibre: Value(fibre),
            salt: Value(salt),
            createdAt: testNow,
          ),
        );
    // 330 g: 35 g sugars.
    await add(
      'Cola',
      330,
      kcal: 42,
      carbs: 10.6,
      sugars: 10.6,
      protein: 0,
      fat: 0,
      saturatedFat: 0,
      fibre: 0,
      salt: 0.02,
    );
    // 80 g: 8 g sugars, 6.4 g fibre.
    await add(
      'Müsli',
      80,
      kcal: 370,
      carbs: 60,
      sugars: 10,
      protein: 10,
      fat: 6,
      saturatedFat: 1,
      fibre: 8,
      salt: 0.1,
    );
    // 60 g, sugars, saturates and fibre unknown.
    await add(
      'Brötchen',
      60,
      kcal: 270,
      carbs: 50,
      protein: 9,
      fat: 2,
      salt: 1.2,
    );
  }

  Future<GoRouter> start(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
  }) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db, locale: locale);
    return ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
  }

  testWidgets('"Heute": sugars, salt and fibre at a glance; tapping opens '
      'every nutrient of the day', (tester) async {
    await logDay();
    final router = await start(tester);

    expect(find.text('Alle Nährwerte'), findsOneWidget);
    expect(
      find.text('Zucker mind. 43 g · Salz 0,87 g · Ballaststoffe mind. 6,4 g'),
      findsOneWidget,
    );

    await tester.tap(find.text('Alle Nährwerte'));
    await tester.pumpAndSettle();
    expect(find.byType(DayNutrientsPage), findsOneWidget);
    expect(router.state.uri.toString(), Routes.dayNutrients('2026-11-14'));
    // A page of the tab: the bar stays.
    expect(find.byType(AppNavBar).hitTestable(), findsOneWidget);
  });

  testWidgets('the page: totals, reference values, where most came from and '
      'entries without a value', (tester) async {
    await logDay();
    final router = await start(tester);
    router.go(Routes.dayNutrients('2026-11-14'));
    await tester.pumpAndSettle();

    expect(find.text('Heute, 14. Nov.'), findsOneWidget);
    expect(find.text('Nährwerte'), findsOneWidget);
    // In this order, the parts indented as "davon …".
    final names = [
      'Energie',
      'Eiweiß',
      'Kohlenhydrate',
      'davon Zucker',
      'Fett',
      'davon gesättigte Fettsäuren',
      'Ballaststoffe',
      'Salz',
    ];
    final ys = [for (final name in names) tester.getCenter(find.text(name)).dy];
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i], greaterThan(ys[i - 1]), reason: names[i]);
    }
    expect(
      tester.getTopLeft(find.text('davon Zucker')).dx,
      greaterThan(tester.getTopLeft(find.text('Kohlenhydrate')).dx),
    );

    // 139 + 296 + 162 = 597 kcal; no goal: the reference intakes.
    expect(find.text('597 kcal'), findsOneWidget);
    expect(find.text('Richtwert 2.000 kcal'), findsOneWidget);
    expect(find.text('mind. 43 g'), findsOneWidget);
    expect(find.text('Richtwert 90 g'), findsOneWidget);
    expect(
      find.text('Am meisten: Cola 35\u00A0g · Müsli 8\u00A0g'),
      findsOneWidget,
    );
    expect(find.text('1 Eintrag ohne Angabe'), findsNWidgets(3));
    expect(find.text('Empfehlung 30 g'), findsOneWidget);
    expect(find.text('Richtwert 6 g'), findsOneWidget);
    // 0.066 + 0.08 + 0.72 g.
    expect(find.text('0,87 g'), findsOneWidget);
    expect(
      find.text('Am meisten: Brötchen 0,72\u00A0g · Müsli 0,08\u00A0g'),
      findsOneWidget,
    );
    expect(find.textContaining('EU-Referenzmengen'), findsOneWidget);
  });

  testWidgets('with a goal: kcal and macros compared with it', (tester) async {
    await logDay();
    await db
        .into(db.userGoal)
        .insert(
          UserGoalCompanion.insert(
            id: const Value(1),
            kcal: 2300,
            protein: const Value(120),
            updatedAt: testNow,
          ),
        );
    final router = await start(tester);
    router.go(Routes.dayNutrients('2026-11-14'));
    await tester.pumpAndSettle();
    expect(find.text('Ziel 2.300 kcal'), findsOneWidget);
    expect(find.text('Ziel 120 g'), findsOneWidget);
    // No carb goal: still the reference.
    expect(find.text('Richtwert 260 g'), findsOneWidget);
  });

  testWidgets('a day without entries: no row on "Heute", the page says so', (
    tester,
  ) async {
    final router = await start(tester);
    expect(find.text('Alle Nährwerte'), findsNothing);
    router.go(Routes.dayNutrients('2026-11-14'));
    await tester.pumpAndSettle();
    expect(
      find.text('Für diesen Tag ist noch nichts eingetragen.'),
      findsOneWidget,
    );
  });

  testWidgets('English texts', (tester) async {
    await logDay();
    final router = await start(tester, locale: const Locale('en'));
    expect(find.text('All nutrients'), findsOneWidget);
    router.go(Routes.dayNutrients('2026-11-14'));
    await tester.pumpAndSettle();
    expect(find.text('of which sugars'), findsOneWidget);
    expect(find.text('of which saturates'), findsOneWidget);
    expect(find.text('Reference 90 g'), findsOneWidget);
    expect(
      find.text('Most from: Cola 35\u00A0g · Müsli 8\u00A0g'),
      findsOneWidget,
    );
    expect(find.text('1 entry without a value'), findsNWidgets(3));
  });

  testWidgets('phone size at text scale 2.0: no overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await logDay();
    final router = await start(tester);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    router.go(Routes.dayNutrients('2026-11-14'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
