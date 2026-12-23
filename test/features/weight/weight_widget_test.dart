import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/stats/widgets/weight_card.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late WeightRepository weights;

  setUp(() {
    db = newTestDatabase();
    weights = WeightRepository(db, Clock.fixed(testNow));
  });
  tearDown(() => db.close());

  Future<void> start(WidgetTester tester, {String tab = 'Statistik'}) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db);
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.bySemanticsLabel(tab),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Something logged this week, so the statistics show their cards.
  Future<void> logFood() async {
    final slot = (await db.select(db.mealSlots).get()).first.id;
    await db
        .into(db.diaryEntries)
        .insert(
          DiaryEntriesCompanion.insert(
            day: '2026-11-14',
            mealSlotId: slot,
            name: 'Brot',
            amount: 100,
            createdAt: testNow,
          ),
        );
  }

  testWidgets('no weight yet: an invitation; entering one saves it for today', (
    tester,
  ) async {
    await logFood();
    await start(tester);
    expect(
      find.text('Trag dein Gewicht ein, dann siehst du hier deinen Verlauf.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Gewicht eintragen'));
    await tester.pumpAndSettle();
    // A weight that cannot be right.
    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bitte ein Gewicht zwischen 20 und 400 kg eingeben.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '78,4');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Gewicht gespeichert'), findsOneWidget);
    final saved = (await db.select(db.weightEntries).get()).single;
    expect((saved.day, saved.kg), ('2026-11-14', 78.4));
    expect(
      find.descendant(
        of: find.byType(WeightCard),
        matching: find.text('78,4 kg'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('two weights in the week: the change, also in "Auf Kurs?"', (
    tester,
  ) async {
    await logFood();
    await weights.save('2026-11-09', 79.2);
    await weights.save('2026-11-14', 78.4);
    await start(tester);
    expect(find.text('−0,8 kg seit 9. Nov.'), findsOneWidget);
    expect(find.text('Gewicht −0,8 kg (jetzt 78,4 kg)'), findsOneWidget);
    expect(find.textContaining('(geschätzt)'), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('the target weight from "Profil" shows on the card', (
    tester,
  ) async {
    await logFood();
    await weights.save('2026-11-14', 78.4);
    await start(tester, tab: 'Profil');
    expect(find.text('Nicht festgelegt'), findsOneWidget);
    await tester.tap(find.text('Zielgewicht'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '75');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('75 kg'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.bySemanticsLabel('Statistik'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Noch 3,4 kg bis zu deinem Ziel (75 kg)'), findsOneWidget);

    // Removing it again.
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.bySemanticsLabel('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zielgewicht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zielgewicht entfernen'));
    await tester.pumpAndSettle();
    expect(find.text('Nicht festgelegt'), findsOneWidget);
  });

  testWidgets('the sheet lists the latest weights; one can be deleted', (
    tester,
  ) async {
    await logFood();
    await weights.save('2026-11-09', 79.2);
    await weights.save('2026-11-14', 78.4);
    await start(tester);
    await tester.tap(find.text('Gewicht eintragen'));
    await tester.pumpAndSettle();
    // Today's weight is there to correct.
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '78,4',
    );
    expect(find.text('Letzte Einträge'), findsOneWidget);
    await tester.tap(find.byTooltip('Eintrag vom Mo., 9. Nov. löschen'));
    await tester.pumpAndSettle();
    expect(
      [for (final w in await db.select(db.weightEntries).get()) w.day],
      ['2026-11-14'],
    );
  });

  testWidgets('large text (2.0) on a small phone: card and sheet fit', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await logFood();
    await weights.save('2026-11-09', 79.2);
    await weights.save('2026-11-14', 78.4);
    await start(tester);
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final add = find.text('Gewicht eintragen');
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(add), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(add.hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
