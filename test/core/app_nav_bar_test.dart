import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/add_food_page.dart';
import 'package:food_tracker/features/stats/stats_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';
import '../helpers/recipe_helpers.dart';
import '../helpers/scan_helpers.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  /// The screen-reader node of the tab called [label].
  Finder tab(String label) => find.descendant(
    of: find.byType(AppNavBar),
    matching: find.bySemanticsLabel(label),
  );

  Future<void> pumpApp(WidgetTester tester, {ThemeMode? themeMode}) =>
      pumpFoodTrackerApp(
        tester,
        db: db,
        themeMode: themeMode,
        // The Scan tab needs the fake camera.
        extraOverrides: [
          FakeScanner().override,
          FakeRecipeGenerator().override,
        ],
      );

  testWidgets(
    'without AI the empty recipe tab is hidden and profile navigation still works',
    (tester) async {
      await pumpFoodTrackerApp(tester, db: db);
      expect(tab('Rezepte'), findsNothing);
      await tester.tap(tab('Statistik'));
      await tester.pumpAndSettle();
      expect(find.byType(StatsPage), findsOneWidget);
      await tester.tap(tab('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Einstellungen'), findsOneWidget);
    },
  );

  testWidgets('four tabs and the "+" as buttons; the open tab is selected', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester);

    for (final label in ['Heute', 'Rezepte', 'Statistik', 'Profil']) {
      expect(
        tester.getSemantics(tab(label)),
        isSemantics(
          label: label,
          isButton: true,
          isSelected: label == 'Heute',
          hasTapAction: true,
        ),
        reason: label,
      );
      // At least 48 × 48 to touch.
      final size = tester.getSize(tab(label));
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
    expect(
      tester.getSemantics(tab('Essen hinzufügen')),
      isSemantics(
        label: 'Essen hinzufügen',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSize(tab('Essen hinzufügen')).width,
      greaterThanOrEqualTo(48),
    );
    semantics.dispose();
  });

  testWidgets('order: Heute, Rezepte, "+" in the middle, Statistik, Profil', (
    tester,
  ) async {
    await pumpApp(tester);
    final xs = [
      for (final label in [
        'Heute',
        'Rezepte',
        'Essen hinzufügen',
        'Statistik',
        'Profil',
      ])
        tester.getCenter(tab(label)).dx,
    ];
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThan(xs[i - 1]));
    }
    // The "+" sits in the middle of the screen, inside the bar.
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(xs[2], moreOrLessEquals(screen.width / 2, epsilon: 1));
    final bar = tester.getRect(
      find
          .descendant(
            of: find.byType(AppNavBar),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(bar.contains(tester.getCenter(tab('Essen hinzufügen'))), isTrue);
    // No "Scannen" tab: scanning is part of adding food.
    expect(tab('Scannen'), findsNothing);
  });

  testWidgets('tapping a tab opens it and marks it selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester);

    await tester.tap(tab('Statistik'));
    await tester.pumpAndSettle();
    expect(find.text('Diese Woche'), findsOneWidget);
    expect(
      tester.getSemantics(tab('Statistik')),
      isSemantics(isSelected: true),
    );
    expect(tester.getSemantics(tab('Heute')), isSemantics(isSelected: false));
    // Every tab shows its name; the open one in the full text colour.
    final context = tester.element(find.byType(AppNavBar));
    Color? colorOf(String label) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(AppNavBar),
            matching: find.text(label),
          ),
        )
        .style
        ?.color;
    expect(colorOf('Statistik'), context.appColors.navActive);
    expect(colorOf('Heute'), context.appColors.navInactive);

    await tester.tap(tab('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Dein Tagesziel'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a new screen width applies at once (no overflow)', (
    tester,
  ) async {
    await pumpApp(tester);
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Statistik'), findsOneWidget);
  });

  testWidgets('four tabs fit a small phone at text scale 2.0', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
    for (final label in ['Heute', 'Rezepte', 'Statistik', 'Profil']) {
      expect(tester.getSize(tab(label)).width, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('the floating bar covers no page content', (tester) async {
    await pumpApp(tester);
    final bar = tester.getRect(
      find
          .descendant(
            of: find.byType(AppNavBar),
            matching: find.byType(Container),
          )
          .first,
    );
    // 18 px from the sides of the 800 px wide test screen.
    expect(bar.left, AppNavBar.margin);
    expect(bar.height, AppNavBar.height);
    // The page (its scroll view) ends above the bar.
    final page = tester.getRect(find.byType(Scrollable).first);
    expect(page.bottom, lessThanOrEqualTo(bar.top));
  });

  testWidgets('dark mode and large text render without overflow', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, themeMode: ThemeMode.dark);

    final context = tester.element(find.byType(AppNavBar));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(of: find.byType(AppNavBar), matching: find.text('Heute')),
      findsOneWidget,
    );
  });

  testWidgets('"+" adds food to the meal of the time of day, from any tab', (
    tester,
  ) async {
    await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    );
    final lunch = (await (db.select(
      db.mealSlots,
    )..where((s) => s.builtIn.equals('lunch'))).getSingle()).id;

    // testNow is 12:00: lunch (from 11:00).
    await tester.tap(tab('Statistik'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Essen hinzufügen'));
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).state.uri.toString(),
      Routes.addFood('2026-11-14', lunch),
    );
    expect(find.textContaining('Mittagessen'), findsWidgets);
  });

  testWidgets('"+" on another tab opens over it and leaves that tab as it '
      'was', (tester) async {
    await pumpApp(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);

    await tester.tap(tab('Statistik'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Essen hinzufügen'));
    await tester.pumpAndSettle();
    // The page covers the whole screen, the bar too.
    expect(find.byType(AddFoodPage).hitTestable(), findsOneWidget);
    expect(find.byType(AppNavBar).hitTestable(), findsNothing);

    // "Zurück" returns to Statistik.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage).hitTestable(), findsOneWidget);
    expect(find.byType(AddFoodPage), findsNothing);

    // Statistik shows the statistics again later (owner's bug: it showed
    // "Essen hinzufügen" once the "+" had been tapped there).
    await tester.tap(tab('Heute'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Statistik'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage).hitTestable(), findsOneWidget);
    expect(find.byType(AddFoodPage), findsNothing);
  });

  testWidgets('switching tabs closes the keyboard', (tester) async {
    await pumpApp(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
    // Profil → Ziel has a text field.
    router.go(Routes.goal);
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField).first);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(tab('Heute'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
