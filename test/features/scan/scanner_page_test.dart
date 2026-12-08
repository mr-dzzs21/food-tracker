import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/add_food_page.dart';
import 'package:food_tracker/router.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/off_fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/scan_helpers.dart';

const crisps = '4003586100313'; // recorded product: chipsfrisch ungarisch
const unknown = '4099999999996'; // valid, but unknown at Open Food Facts

void main() {
  late AppDatabase db;
  late FakeScanner scanner;

  setUp(() {
    db = newTestDatabase();
    scanner = FakeScanner();
  });

  tearDown(() => db.close());

  /// Open Food Facts answers with the crisps for every product (except
  /// [unknown]) and with the recorded search page for every search.
  final client = MockClient((request) async {
    if (request.url.host == 'search.openfoodfacts.org') {
      return jsonResponse(fixtureText('search_haferflocken.json'));
    }
    if (request.url.path.endsWith(unknown)) {
      return jsonResponse(fixtureText('not_found.json'), status: 404);
    }
    return jsonResponse(fixtureText('crisps.json'));
  });

  Future<GoRouter> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      client: client,
      extraOverrides: [scanner.override, offClientWithoutDelays(client)],
    );
    return ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
  }

  String location(GoRouter router) => router.state.uri.toString();

  group('ScannerPage (add-food flow)', () {
    Future<int> breakfastId() async => (await (db.select(
      db.mealSlots,
    )..where((s) => s.builtIn.equals('breakfast'))).getSingle()).id;

    /// The "Barcode scannen" tile of the add-food page.
    Future<void> tapScanButton(WidgetTester tester) async {
      await tester.tap(
        find.descendant(
          of: find.byType(AddFoodPage),
          matching: find.text('Barcode scannen'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the product replaces the scanner: back goes to the add page', (
      tester,
    ) async {
      final mealId = await breakfastId();
      final router = await startApp(tester);
      unawaited(router.push(Routes.addFood('2026-11-14', mealId)));
      await tester.pumpAndSettle();
      await tapScanButton(tester);
      expect(find.text('Barcode scannen'), findsOneWidget);

      unawaited(scanner.scan(crisps));
      await tester.pumpAndSettle();
      expect(
        location(router),
        Routes.product(crisps, day: '2026-11-14', mealId: mealId),
      );

      router.pop();
      await tester.pumpAndSettle();
      expect(location(router), Routes.addFood('2026-11-14', mealId));
    });

    testWidgets('after "Hinzufügen" the user is back on Today', (tester) async {
      final mealId = await breakfastId();
      final router = await startApp(tester);
      unawaited(router.push(Routes.addFood('2026-11-14', mealId)));
      await tester.pumpAndSettle();
      await tapScanButton(tester);

      unawaited(scanner.scan(crisps));
      await tester.pumpAndSettle();
      // The sticky button on the product page.
      await tester.tap(find.byType(CtaButton));
      await tester.pumpAndSettle();

      expect(location(router), Routes.today);
      final entry = (await db.select(db.diaryEntries).get()).single;
      expect(entry.name, 'chipsfrisch ungarisch');
      expect(entry.mealSlotId, mealId);
    });
  });
}
