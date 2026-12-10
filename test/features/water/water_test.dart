import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/water/water_card.dart';
import 'package:food_tracker/features/water/water_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late WaterRepository water;

  setUp(() {
    db = newTestDatabase();
    water = WaterRepository(db, Clock.fixed(testNow));
  });
  tearDown(() => db.close());

  group('WaterRepository', () {
    test('adds per day, never below 0 or above the maximum', () async {
      Future<int> on(String day) => water.watchDay(day).first;
      expect(await on('2026-11-14'), 0);
      await water.add('2026-11-14', 250);
      expect(await on('2026-11-14'), 250);
      await water.add('2026-11-14', 250);
      await water.add('2026-11-13', 330);
      expect(await on('2026-11-14'), 500);
      expect(await on('2026-11-13'), 330);

      await water.add('2026-11-14', -1000);
      expect(await on('2026-11-14'), 0);
      // 0 removes the day.
      expect(await db.select(db.waterDays).get(), hasLength(1));

      await water.set('2026-11-14', 99999);
      expect(await water.watchDay('2026-11-14').first, maxWaterMlPerDay);
    });

    test('a day that is no day key is an error', () async {
      expect(() => water.add('14.11.2026', 250), throwsArgumentError);
      expect(() => water.set('', 250), throwsArgumentError);
    });

    test('"Alle Daten löschen" removes the water', () async {
      await water.add('2026-11-14', 750);
      await db.deleteAllData();
      expect(await water.watchDay('2026-11-14').first, 0);
    });
  });

  group('WaterCard', () {
    Future<void> pumpCard(WidgetTester tester, {Locale? locale}) =>
        pumpWidgetInApp(
          tester,
          const Scaffold(
            body: SingleChildScrollView(child: WaterCard(day: '2026-11-14')),
          ),
          db: db,
          locale: locale ?? const Locale('de'),
        );

    testWidgets('"+ 250 ml" and "−" change the day; 8 glasses for 2 L', (
      tester,
    ) async {
      await pumpCard(tester);
      expect(find.text('Wasser'), findsOneWidget);
      expect(find.text('0 / 2 L'), findsOneWidget);
      expect(find.byIcon(Icons.water_drop_outlined), findsNWidgets(8));

      await tester.tap(find.text('250 ml'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('250 ml'));
      await tester.pumpAndSettle();
      expect(find.text('0,5 / 2 L'), findsOneWidget);
      expect((await db.select(db.waterDays).getSingle()).ml, 500);

      await tester.tap(find.byTooltip('250 ml weniger'));
      await tester.pumpAndSettle();
      expect(find.text('0,25 / 2 L'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Wasser: 0,25 von 2 Litern'),
        findsOneWidget,
      );
    });

    testWidgets('a glass fills up to it; the last full one empties; the goal '
        'reached shows quietly', (tester) async {
      await pumpCard(tester);
      // The 4th glass: 1 litre.
      await tester.tap(find.byIcon(Icons.water_drop_outlined).at(3));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2 L'), findsOneWidget);
      // Tapping the 4th (the last full) again empties it.
      await tester.tap(find.byIcon(Icons.water_drop_rounded).at(4));
      await tester.pumpAndSettle();
      expect(find.text('0,75 / 2 L'), findsOneWidget);
      expect(find.text('Tagesziel erreicht'), findsNothing);

      await water.set('2026-11-14', 2250);
      await tester.pumpAndSettle();
      expect(find.text('2,25 / 2 L'), findsOneWidget);
      expect(find.text('Tagesziel erreicht'), findsOneWidget);
    });

    testWidgets('settings: another goal and glass size', (tester) async {
      await pumpCard(tester);
      await tester.tap(find.byTooltip('Wasser einstellen'));
      await tester.pumpAndSettle();
      expect(find.text('Tagesziel'), findsOneWidget);
      await tester.tap(find.text('3 L'));
      await tester.tap(find.text('500 ml'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Tagesziel'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('0 / 3 L'), findsOneWidget);
      expect(find.byIcon(Icons.water_drop_outlined), findsNWidgets(6));
      await tester.tap(find.text('500 ml'));
      await tester.pumpAndSettle();
      expect(find.text('0,5 / 3 L'), findsOneWidget);
    });

    testWidgets('English', (tester) async {
      await water.set('2026-11-14', 1250);
      await pumpCard(tester, locale: const Locale('en'));
      expect(find.text('Water'), findsOneWidget);
      expect(find.text('1.25 / 2 L'), findsOneWidget);
    });

    testWidgets('on "Heute" below the meals', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpFoodTrackerApp(tester, db: db);
      expect(find.byType(WaterCard), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(WaterCard)).dy,
        greaterThan(tester.getTopLeft(find.text('Mahlzeiten')).dy),
      );
    });

    testWidgets('phone size at text scale 2.0: no overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await water.set('2026-11-14', 2000);
      await pumpCard(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
