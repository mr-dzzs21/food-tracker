import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/widgets/streak.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  /// One entry on each of [days] (testNow: Saturday, 14 Nov).
  Future<void> logOn(List<String> days) async {
    final slot = (await db.select(db.mealSlots).get()).first.id;
    for (final day in days) {
      await db
          .into(db.diaryEntries)
          .insert(
            DiaryEntriesCompanion.insert(
              day: day,
              mealSlotId: slot,
              name: 'Brot',
              amount: 100,
              isLiquid: const Value(false),
              kcal: const Value(250),
              createdAt: testNow,
            ),
          );
    }
  }

  Future<void> start(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db, locale: locale);
  }

  testWidgets('the flame shows the streak; its sheet: days, week, record', (
    tester,
  ) async {
    await logOn(['2026-11-08', '2026-11-09', '2026-11-10', '2026-11-11']);
    await logOn(['2026-11-12', '2026-11-13', '2026-11-14']);
    await start(tester);

    expect(
      find.descendant(of: find.byType(StreakChip), matching: find.text('7')),
      findsOneWidget,
    );
    await tester.tap(find.byType(StreakChip));
    await tester.pumpAndSettle();
    expect(find.text('7 Tage am Stück'), findsOneWidget);
    expect(find.text('Heute schon eingetragen – stark!'), findsOneWidget);
    expect(find.text('Rekord: 7 Tage'), findsOneWidget);
    expect(
      find.bySemanticsLabel('In den letzten 7 Tagen an 7 Tagen eingetragen'),
      findsOneWidget,
    );
  });

  testWidgets('not logged today yet: the streak still counts, with a nudge', (
    tester,
  ) async {
    await logOn(['2026-11-01', '2026-11-02', '2026-11-03', '2026-11-13']);
    await start(tester);
    await tester.tap(find.byType(StreakChip));
    await tester.pumpAndSettle();
    expect(find.text('1 Tag am Stück'), findsOneWidget);
    expect(
      find.text('Trag heute etwas ein, damit die Serie weiterläuft.'),
      findsOneWidget,
    );
    expect(find.text('Rekord: 3 Tage'), findsOneWidget);
  });

  testWidgets('no streak: no flame', (tester) async {
    await logOn(['2026-11-01']);
    await start(tester);
    expect(find.byIcon(Icons.local_fire_department_rounded), findsNothing);
  });

  testWidgets('a milestone is congratulated once; closing it is remembered', (
    tester,
  ) async {
    await logOn(['2026-11-12', '2026-11-13', '2026-11-14']);
    await start(tester);
    expect(find.text('3 Tage am Stück – stark!'), findsOneWidget);
    expect(
      find.text('Du hast 3 Tage hintereinander eingetragen.'),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(StreakMilestoneCard),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(StreakMilestoneCard), findsNothing);
    expect(
      await SharedPreferencesAsync().getString('streak_celebrated'),
      '2026-11-12:3',
    );
  });

  testWidgets('English', (tester) async {
    await logOn(['2026-11-12', '2026-11-13', '2026-11-14']);
    await start(tester, locale: const Locale('en'));
    expect(find.text('3 days in a row – great!'), findsOneWidget);
    await tester.tap(find.byType(StreakChip));
    await tester.pumpAndSettle();
    expect(find.text('3 days in a row'), findsOneWidget);
    expect(find.text('Record: 3 days'), findsOneWidget);
  });

  testWidgets('large text (2.0) on a small phone: header and sheet fit', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await logOn(['2026-11-12', '2026-11-13', '2026-11-14']);
    await start(tester);
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(StreakChip));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
