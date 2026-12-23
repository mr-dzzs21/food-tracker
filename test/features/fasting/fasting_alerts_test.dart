import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/fasting/fasting.dart';
import 'package:food_tracker/features/fasting/fasting_alerts.dart';
import 'package:food_tracker/features/fasting/fasting_repository.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/reminders/reminder_plan.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/pump_app.dart';

// While a fast runs the app plans "Fasten geschafft" for its end, and food
// logged for today asks whether to end the fast.

void main() {
  late AppDatabase db;
  late FakeNotificationService notifications;

  setUp(() {
    db = newTestDatabase();
    notifications = FakeNotificationService();
  });
  tearDown(() => db.close());

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)));

  FastingRepository fasting(WidgetTester tester) =>
      containerOf(tester).read(fastingRepositoryProvider);

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await containerOf(tester).read(fastingAlertsProvider).idle;
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester, {bool reminders = false}) async {
    await pumpFoodTrackerApp(
      tester,
      db: db,
      notifications: notifications,
      boolPreferences: {'reminders_enabled': reminders},
    );
    await settle(tester);
  }

  Future<void> fastingSince(Duration ago) => db
      .into(db.fastingSessions)
      .insert(
        FastingSessionsCompanion.insert(
          startedAt: testNow.subtract(ago),
          fastHours: 16,
        ),
      );

  Future<void> log(WidgetTester tester, {String day = '2026-11-14'}) async {
    final food = await db
        .into(db.foods)
        .insertReturning(
          FoodsCompanion.insert(
            source: FoodSource.user,
            name: 'Müsli',
            kcal: const Value(350),
            createdAt: testNow,
          ),
        );
    final breakfast = await (db.select(
      db.mealSlots,
    )..where((s) => s.builtIn.equals('breakfast'))).getSingle();
    await DiaryRepository(
      db,
      Clock.fixed(testNow),
    ).addEntry(food: food, amount: 60, day: day, mealSlotId: breakfast.id);
    // Before the app runs there is nothing to wait for.
    if (find.byType(FoodTrackerApp).evaluate().isNotEmpty) {
      await settle(tester);
    }
  }

  Future<FastingSession?> active() => (db.select(
    db.fastingSessions,
  )..where((f) => f.endedAt.isNull())).getSingleOrNull();

  testWidgets('a fast plans "Fasten geschafft" for its end, ending removes '
      'it', (tester) async {
    await start(tester);
    expect(notifications.scheduled, isEmpty);

    await fasting(tester).start(FastingPlan.h16);
    await settle(tester);
    final planned = notifications.scheduled[fastingNotificationId]!;
    expect(planned.time!.isAtSameMomentAs(DateTime(2026, 11, 15, 4)), isTrue);
    expect(planned.title, 'Fasten geschafft');
    expect(planned.body, 'Dein Fastenzeitraum von 16 Stunden ist beendet.');
    expect(planned.payload, NotificationPayload.today);
    expect(planned.kind, NotificationKind.fastingDone);

    await fasting(tester).changePlan(FastingPlan.h18);
    await settle(tester);
    expect(
      notifications.scheduled[fastingNotificationId]!.time!.isAtSameMomentAs(
        DateTime(2026, 11, 15, 6),
      ),
      isTrue,
    );

    await fasting(tester).end();
    await settle(tester);
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('a fast that is already done plans nothing', (tester) async {
    await fastingSince(const Duration(hours: 17));
    await start(tester);
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('planning the reminders keeps "Fasten geschafft"', (
    tester,
  ) async {
    await start(tester, reminders: true);
    await fasting(tester).start(FastingPlan.h16);
    await settle(tester);
    await log(tester);
    expect(notifications.scheduled, contains(fastingNotificationId));
    expect(notifications.cancelled, isNot(contains(fastingNotificationId)));
  });

  testWidgets('food for today during a fast asks to end it', (tester) async {
    await start(tester);
    await fasting(tester).start(FastingPlan.h16);
    await settle(tester);

    await log(tester);
    expect(
      find.text('Du fastest noch (16 h übrig). Fasten beenden?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(SnackBarAction, 'Beenden'));
    await settle(tester);
    expect(await active(), isNull);
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('after the goal it says the goal is reached', (tester) async {
    await fastingSince(const Duration(hours: 17));
    await start(tester);
    await log(tester);
    expect(
      find.text('Fastenziel erreicht. Fasten jetzt beenden?'),
      findsOneWidget,
    );
  });

  testWidgets('food before a planned start asks nothing; the end is '
      'planned from the start', (tester) async {
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(
            startedAt: testNow.add(const Duration(hours: 1)),
            fastHours: 16,
          ),
        );
    await start(tester);
    expect(
      notifications.scheduled[fastingNotificationId]!.time!.isAtSameMomentAs(
        DateTime(2026, 11, 15, 5),
      ),
      isTrue,
    );
    await log(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('no question without a fast, for another day or at start', (
    tester,
  ) async {
    // An entry that is already there when the app starts.
    await fastingSince(const Duration(hours: 2));
    await log(tester);
    await start(tester);
    expect(find.byType(SnackBar), findsNothing);

    await log(tester, day: '2026-11-13');
    expect(find.byType(SnackBar), findsNothing);

    await fasting(tester).end();
    await settle(tester);
    await log(tester);
    expect(find.byType(SnackBar), findsNothing);
  });
}
