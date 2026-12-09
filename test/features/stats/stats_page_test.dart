import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/day_nutrients_page.dart';
import 'package:food_tracker/features/goals/goal_page.dart';
import 'package:food_tracker/features/stats/stats_page.dart';
import 'package:food_tracker/features/stats/widgets/stats_bars.dart';
import 'package:food_tracker/features/stats/widgets/stats_cards.dart';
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

  /// 100 g of a food with these values, so they are the entry's values.
  Future<void> log(
    String day,
    String meal,
    String name, {
    required double kcal,
    double protein = 0,
    double sugars = 0,
    double salt = 0,
    double saturatedFat = 0,
    double fibre = 0,
  }) async => db
      .into(db.diaryEntries)
      .insert(
        DiaryEntriesCompanion.insert(
          day: day,
          mealSlotId: await slotId(meal),
          name: name,
          amount: 100,
          isLiquid: const Value(false),
          kcal: Value(kcal),
          protein: Value(protein),
          carbs: const Value(50),
          fat: const Value(20),
          sugars: Value(sugars),
          salt: Value(salt),
          saturatedFat: Value(saturatedFat),
          fibre: Value(fibre),
          createdAt: testNow,
        ),
      );

  Future<void> muesli(String day) => log(
    day,
    'breakfast',
    'Müsli',
    kcal: 400,
    protein: 15,
    sugars: 20,
    salt: 0.3,
    saturatedFat: 2,
    fibre: 8,
  );
  Future<void> pasta(String day, String meal) => log(
    day,
    meal,
    'Nudeln',
    kcal: 700,
    protein: 25,
    sugars: 5,
    salt: 1.5,
    saturatedFat: 4,
    fibre: 6,
  );
  Future<void> pizza(String day, String meal) => log(
    day,
    meal,
    'Pizza',
    kcal: 900,
    protein: 35,
    sugars: 8,
    salt: 4,
    saturatedFat: 12,
    fibre: 4,
  );

  /// This week (testNow: Saturday, 14 Nov): Monday 2,000 kcal, Tuesday
  /// 1,240, Saturday 900 – Ø 1,380. The week before: one day with 2,000.
  Future<void> seed({bool goal = true}) async {
    await muesli('2026-11-09');
    await pasta('2026-11-09', 'lunch');
    await pizza('2026-11-09', 'dinner');
    await muesli('2026-11-10');
    await log('2026-11-10', 'snacks', 'Cola', kcal: 140, sugars: 35);
    await pasta('2026-11-10', 'dinner');
    await pizza('2026-11-14', 'lunch');
    await log('2026-11-02', 'lunch', 'Eintopf', kcal: 2000, protein: 80);
    if (goal) {
      await db
          .into(db.userGoal)
          .insert(
            UserGoalCompanion.insert(
              id: const Value(1),
              kcal: 2000,
              protein: const Value(100),
              updatedAt: testNow,
            ),
          );
    }
  }

  /// Starts the app on a tall screen and opens the "Statistik" tab.
  Future<GoRouter> openStats(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
  }) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db, locale: locale);
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.byIcon(Icons.bar_chart_rounded),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
  }

  testWidgets('a week: on track, bars with values, the check, meals, top '
      'foods and the streak', (tester) async {
    await seed();
    await openStats(tester);

    expect(find.text('Diese Woche'), findsOneWidget);
    // On track.
    expect(find.text('Ø 1.380 kcal pro Tag'), findsOneWidget);
    expect(find.text('620 kcal unter deinem Ziel'), findsOneWidget);
    expect(
      find.text('620 kcal weniger pro Tag als letzte Woche'),
      findsOneWidget,
    );
    // 4,140 eaten instead of 6,000: 1,860 kcal ≈ 0.24 kg.
    expect(find.text('≈ 0,2 kg weniger (geschätzt)'), findsOneWidget);
    expect(find.text('1 von 3 Tagen im Zielbereich (±10 %)'), findsOneWidget);
    expect(find.text('0 von 3 Tagen mit mind. 100 g Eiweiß'), findsOneWidget);

    // Bars: the kcal above the days with entries.
    expect(find.byType(StatsBars), findsOneWidget);
    expect(find.text('2.000'), findsOneWidget);
    expect(find.text('1.240'), findsOneWidget);
    expect(find.text('900'), findsOneWidget);
    expect(find.text('Linie: dein Tagesziel (2.000 kcal)'), findsOneWidget);

    // The check: sugars, salt, saturates fine; fibre and protein low, a
    // bit few meals (7 meals on 3 days).
    expect(find.text('3 von 6 Punkten im grünen Bereich'), findsOneWidget);
    expect(find.textContaining('Tipp: Vollkorn'), findsOneWidget);
    expect(find.text('gut'), findsNWidgets(3));
    expect(find.text('wenig'), findsNWidgets(2));
    expect(find.text('etwas wenig'), findsOneWidget);
    expect(find.text('Ø 12 g'), findsNWidgets(2)); // fibre and saturates
    expect(find.text('Ø 2,3 pro Tag'), findsOneWidget);
    expect(find.text('Ziel 100 g'), findsOneWidget);

    // Meals: lunch and dinner 1,600 kcal each of 4,140.
    expect(find.text('Wann du deine Kalorien isst'), findsOneWidget);
    // The split bar is drawn: four parts, 14 px high.
    final parts = find.descendant(
      of: find.byType(MealsCard),
      matching: find.byType(ColoredBox),
    );
    expect(parts, findsNWidgets(4));
    expect(tester.getSize(parts.first).height, 14);
    expect(find.text('39 %'), findsNWidgets(2));
    expect(find.text('19 %'), findsOneWidget);
    expect(find.text('3 %'), findsOneWidget);

    // Top 5: by count, then by kcal.
    expect(find.text('2×'), findsNWidgets(3));
    expect(find.text('1×'), findsOneWidget);
    await tester.tap(find.text('Meiste Kalorien'));
    await tester.pumpAndSettle();
    expect(find.text('1.800 kcal'), findsOneWidget);

    // Streak: today is logged, yesterday not.
    expect(find.text('1 Tag'), findsOneWidget);
    expect(find.text('3 von 6'), findsOneWidget);
  });

  testWidgets('without a goal: the reference and "Ziel festlegen"', (
    tester,
  ) async {
    await seed(goal: false);
    final router = await openStats(tester);
    expect(find.textContaining('Richtwert 2.000 kcal.'), findsOneWidget);
    expect(find.textContaining('kcal unter deinem Ziel'), findsNothing);
    expect(find.textContaining('kg weniger'), findsNothing);
    expect(find.text('1 von 3 Tagen mit mind. 50 g Eiweiß'), findsOneWidget);

    await tester.tap(find.text('Ziel festlegen'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalPage), findsOneWidget);
    expect(router.state.uri.toString(), Routes.statsGoal);
  });

  testWidgets('tapping a day bar opens its nutrients; back to the week', (
    tester,
  ) async {
    await seed();
    final router = await openStats(tester);
    await tester.tap(find.bySemanticsLabel('Mo., 9. Nov. 2.000 kcal'));
    await tester.pumpAndSettle();
    expect(find.byType(DayNutrientsPage), findsOneWidget);
    expect(router.state.uri.toString(), Routes.statsDay('2026-11-09'));
    // A day without entries does nothing.
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Mi., 11. Nov. keine Einträge'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage), findsOneWidget);
  });

  testWidgets('month and three months; a week bar opens that week', (
    tester,
  ) async {
    await seed();
    await openStats(tester);

    await tester.tap(find.text('Monat'));
    await tester.pumpAndSettle();
    expect(find.text('Dieser Monat'), findsOneWidget);
    expect(find.text('NOVEMBER 2026'), findsOneWidget);
    // Four days in November: 6,140 / 4.
    expect(find.text('Ø 1.535 kcal pro Tag'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StatsBars),
        matching: find.bySemanticsLabel(RegExp('Nov.')),
      ),
      findsNWidgets(30),
    );

    await tester.tap(find.text('3 Monate'));
    await tester.pumpAndSettle();
    expect(find.text('Letzte 3 Monate'), findsOneWidget);
    expect(find.text('Ø Kalorien pro Tag, je Woche'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('KW 45: Ø 2.000 kcal'));
    await tester.pumpAndSettle();
    expect(find.text('KW 45 · 2.–8. Nov.'), findsOneWidget);
    expect(find.text('Ø 2.000 kcal pro Tag'), findsOneWidget);
  });

  testWidgets('an empty period shows a friendly hint; back and forward', (
    tester,
  ) async {
    await openStats(tester);
    expect(find.text('Keine Einträge in diesem Zeitraum'), findsOneWidget);
    IconButton button(String tooltip) => tester.widget(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button('Später').onPressed, isNull);
    await tester.tap(find.byTooltip('Früher'));
    await tester.pumpAndSettle();
    expect(find.text('KW 45 · 2.–8. Nov.'), findsOneWidget);
    expect(button('Später').onPressed, isNotNull);
  });

  testWidgets('English', (tester) async {
    await seed();
    await openStats(tester, locale: const Locale('en'));
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Ø 1,380 kcal a day'), findsOneWidget);
    expect(find.text('620 kcal less a day than last week'), findsOneWidget);
    expect(find.text('3 of 6 points in the green'), findsOneWidget);
    expect(find.text('39%'), findsNWidgets(2));
    expect(find.text('1 day'), findsOneWidget);
  });

  testWidgets('large text (2.0) on a small phone does not overflow', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await seed();
    await openStats(tester);
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final range in ['Monat', '3 Monate']) {
      await tester.scrollUntilVisible(
        find.text(range),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(range));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: range);
    }
  });
}
