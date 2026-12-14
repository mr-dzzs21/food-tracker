import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/add_food_page.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/reminders/reminder_plan.dart';
import 'package:food_tracker/features/reminders/reminder_settings.dart';
import 'package:food_tracker/features/reminders/reminders.dart';
import 'package:food_tracker/features/stats/stats_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/pump_app.dart';

// The app keeps the planned notifications in step with the diary and the
// settings, shows "Ziel erreicht" and opens the right page on a tap – checked
// with the fake notification system.

void main() {
  late AppDatabase db;
  late DiaryRepository diary;
  late FakeNotificationService notifications;

  setUp(() {
    db = newTestDatabase();
    diary = DiaryRepository(db, Clock.fixed(testNow));
    notifications = FakeNotificationService();
  });

  tearDown(() => db.close());

  Future<int> slotId(String builtIn) async => (await (db.select(
    db.mealSlots,
  )..where((s) => s.builtIn.equals(builtIn))).getSingle()).id;

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)));

  String location(WidgetTester tester) =>
      containerOf(tester).read(routerProvider).state.uri.toString();

  /// Lets the app finish planning.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await containerOf(tester).read(remindersProvider).idle;
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    bool enabled = true,
    Locale locale = const Locale('de'),
  }) async {
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      notifications: notifications,
      boolPreferences: {'reminders_enabled': enabled},
    );
    await settle(tester);
  }

  /// Logs [kcal] kcal (100 g of a food with these values) in [meal] today.
  Future<void> log(
    WidgetTester tester, {
    double kcal = 250,
    double protein = 10,
    double? fat,
    double? sugars,
    double? salt,
    String meal = 'breakfast',
    String day = '2026-11-14',
  }) async {
    final food = await db
        .into(db.foods)
        .insertReturning(
          FoodsCompanion.insert(
            source: FoodSource.user,
            name: 'Essen',
            kcal: Value(kcal),
            protein: Value(protein),
            fat: Value(fat),
            sugars: Value(sugars),
            salt: Value(salt),
            createdAt: testNow,
          ),
        );
    await diary.addEntry(
      food: food,
      amount: 100,
      day: day,
      mealSlotId: await slotId(meal),
    );
    // Before the app runs there is nothing to wait for.
    if (find.byType(FoodTrackerApp).evaluate().isNotEmpty) {
      await settle(tester);
    }
  }

  int lunchToday() =>
      notificationId(NotificationKind.meal, '2026-11-14', mealSlotId: 2);

  testWidgets('off by default: nothing is planned, nothing is asked', (
    tester,
  ) async {
    await start(tester, enabled: false);
    expect(notifications.scheduled, isEmpty);
    expect(notifications.permissionRequests, 0);
  });

  testWidgets('on: the next 7 days are planned at start', (tester) async {
    await start(tester);
    final planned = notifications.planned;
    // Saturday 12:00: lunch, dinner, evening today; 6 days × 4; Sunday.
    expect(planned, hasLength(28));
    expect(planned.first.title, 'Mittagessen schon eingetragen?');
    expect(planned.first.time!.hour, 14);
    expect(notifications.permissionRequests, 0);
  });

  testWidgets('logging lunch removes today\'s lunch reminder at once; '
      'tomorrow\'s stays', (tester) async {
    await start(tester);
    expect(notifications.scheduled, contains(lunchToday()));
    await log(tester, meal: 'lunch');
    expect(notifications.scheduled, isNot(contains(lunchToday())));
    expect(notifications.cancelled, [lunchToday()]);
    expect(
      notifications.scheduled,
      contains(
        notificationId(NotificationKind.meal, '2026-11-15', mealSlotId: 2),
      ),
    );
  });

  testWidgets('an entry that changes no reminder plans nothing again', (
    tester,
  ) async {
    await start(tester);
    final calls = notifications.scheduleCalls;
    await log(tester, meal: 'snacks'); // snacks have no reminder
    expect(notifications.scheduleCalls, calls);
    expect(notifications.scheduled, hasLength(28));
  });

  testWidgets('switching reminders off removes every planned one; on again '
      'plans them again', (tester) async {
    await start(tester);
    final notifier = containerOf(tester)
        .read(reminderSettingsProvider.notifier);
    await notifier.change((s) => s.copyWith(enabled: false));
    await settle(tester);
    expect(notifications.scheduled, isEmpty);
    await notifier.change((s) => s.copyWith(enabled: true));
    await settle(tester);
    expect(notifications.scheduled, hasLength(28));
  });

  testWidgets('a meal time changed in the settings moves its reminders', (
    tester,
  ) async {
    await start(tester);
    final lunch = await slotId('lunch');
    await containerOf(tester)
        .read(reminderSettingsProvider.notifier)
        .setMealMinute(lunch, 13 * 60);
    await settle(tester);
    expect(notifications.scheduled[lunchToday()]!.time!.hour, 13);
  });

  testWidgets('English texts in the English app', (tester) async {
    await start(tester, locale: const Locale('en'));
    expect(notifications.planned.first.title, 'Lunch logged yet?');
  });

  group('Ziel erreicht', () {
    Future<void> setGoal({int kcal = 2000, double? protein = 100}) =>
        GoalsRepository(
          db,
          Clock.fixed(testNow),
        ).saveGoal(kcal: kcal, protein: protein);

    testWidgets('once when an entry brings the day to the kcal goal', (
      tester,
    ) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 1500, protein: 0);
      expect(notifications.shown, isEmpty);
      await log(tester, kcal: 600, protein: 0, meal: 'lunch');
      expect(notifications.shown.map((n) => n.title), [
        'Kalorienziel erreicht',
      ]);
      expect(
        notifications.shown.single.body,
        'Du hast dein Kalorienziel für heute erreicht.',
      );
      // Above the goal: no second one the same day …
      await log(tester, kcal: 300, protein: 0, meal: 'dinner');
      expect(notifications.shown, hasLength(1));
      expect(
        await SharedPreferencesAsync().getString('goal_reached_kcal_day'),
        '2026-11-14',
      );
    });

    testWidgets('… not even after deleting and adding again', (tester) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 2100, protein: 0);
      expect(notifications.shown, hasLength(1));
      final entry = (await db.select(db.diaryEntries).get()).single;
      await diary.deleteEntry(entry.id);
      await settle(tester);
      await log(tester, kcal: 2100, protein: 0);
      expect(notifications.shown, hasLength(1));
    });

    testWidgets('the protein goal: "Eiweißziel geschafft!"', (tester) async {
      await setGoal(protein: 60);
      await start(tester);
      await log(tester, kcal: 300, protein: 70);
      expect(notifications.shown.map((n) => n.title), [
        'Eiweißziel geschafft!',
      ]);
    });

    testWidgets('never without an own goal (the EU reference does not count)', (
      tester,
    ) async {
      await start(tester);
      await log(tester, kcal: 2500, protein: 120);
      expect(notifications.shown, isEmpty);
    });

    testWidgets('not when switched off', (tester) async {
      await setGoal();
      await pumpFoodTrackerApp(
        tester,
        db: db,
        notifications: notifications,
        boolPreferences: {
          'reminders_enabled': true,
          'reminders_goal_reached': false,
        },
      );
      await settle(tester);
      await log(tester, kcal: 2500, protein: 120);
      expect(notifications.shown, isEmpty);
    });

    testWidgets('not for a day already above the goal when the app starts, '
        'and not for another day', (tester) async {
      await setGoal();
      await log(tester, kcal: 2500, protein: 0);
      await start(tester);
      await log(tester, kcal: 100, protein: 0, meal: 'lunch');
      await log(tester, kcal: 2500, protein: 0, day: '2026-11-13');
      expect(notifications.shown, isEmpty);
    });
  });

  group('a meal reminder that was already shown', () {
    testWidgets('disappears when the meal is logged', (tester) async {
      await start(tester);
      // Saturday 12:00: the breakfast reminder of 10:00 is already shown.
      final breakfast = notificationId(
        NotificationKind.meal,
        '2026-11-14',
        mealSlotId: await slotId('breakfast'),
      );
      expect(notifications.scheduled.containsKey(breakfast), isFalse);
      expect(notifications.cancelled, isNot(contains(breakfast)));

      await log(tester);
      expect(notifications.cancelled, contains(breakfast));
      // Only once, not on every later change.
      await log(tester, kcal: 100);
      expect(
        notifications.cancelled.where((id) => id == breakfast),
        hasLength(1),
      );
    });

    testWidgets('not for another day or a meal without entries', (
      tester,
    ) async {
      await start(tester);
      await log(tester, day: '2026-11-13');
      final dinner = notificationId(
        NotificationKind.meal,
        '2026-11-14',
        mealSlotId: await slotId('dinner'),
      );
      final breakfast = notificationId(
        NotificationKind.meal,
        '2026-11-14',
        mealSlotId: await slotId('breakfast'),
      );
      expect(notifications.cancelled, isNot(contains(breakfast)));
      expect(notifications.cancelled, isNot(contains(dinner)));
    });
  });

  group('Tipps zu deinem Tag', () {
    Future<void> setGoal({
      int kcal = 2000,
      double? fat = 77,
      GoalType? goalType = GoalType.lose,
    }) => GoalsRepository(
      db,
      Clock.fixed(testNow),
    ).saveGoal(kcal: kcal, protein: 100, fat: fat, goalType: goalType);

    testWidgets('„Achte auf dein Fett“ once when an entry reaches 90 %', (
      tester,
    ) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 300, protein: 0, fat: 60);
      expect(notifications.shown, isEmpty);
      await log(tester, kcal: 300, protein: 0, fat: 10, meal: 'lunch');
      expect(notifications.shown.map((n) => n.title), ['Achte auf dein Fett']);
      expect(
        notifications.shown.single.body,
        'Noch 7 g bis zu deinen 77 g Fett heute.',
      );
      await log(tester, kcal: 100, protein: 0, fat: 5, meal: 'dinner');
      expect(notifications.shown, hasLength(1));
    });

    testWidgets('above the goal at once: says the goal is reached', (
      tester,
    ) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 300, protein: 0, fat: 90);
      expect(notifications.shown.single.title, 'Achte auf dein Fett');
      expect(
        notifications.shown.single.body,
        'Dein Ziel von 77 g Fett ist für heute erreicht.',
      );
    });

    testWidgets('sugar and salt use the EU values, also without a goal', (
      tester,
    ) async {
      await start(tester);
      await log(tester, kcal: 300, protein: 0, sugars: 85, salt: 5.5);
      expect(notifications.shown.map((n) => n.title), [
        'Achte auf deinen Zucker',
        'Achte auf dein Salz',
      ]);
      expect(
        notifications.shown.first.body,
        'Noch 5 g bis zum Richtwert von 90 g Zucker am Tag.',
      );
      expect(
        notifications.shown.last.body,
        'Noch 0,5 g bis zum Richtwert von 6 g Salz am Tag.',
      );
    });

    testWidgets('kcal: „Fast am Kalorienziel“ between 90 and 100 %', (
      tester,
    ) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 1700, protein: 0);
      expect(notifications.shown, isEmpty);
      await log(tester, kcal: 150, protein: 0, meal: 'lunch');
      expect(notifications.shown.map((n) => n.title), ['Fast am Kalorienziel']);
      expect(notifications.shown.single.body, 'Noch 150 kcal für heute übrig.');
    });

    testWidgets('kcal straight over the goal: only „Ziel erreicht“', (
      tester,
    ) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 2100, protein: 0);
      expect(notifications.shown.map((n) => n.title), [
        'Kalorienziel erreicht',
      ]);
    });

    testWidgets('nothing when „Tipps zu deinem Tag“ is off', (tester) async {
      await setGoal();
      await pumpFoodTrackerApp(
        tester,
        db: db,
        notifications: notifications,
        boolPreferences: {
          'reminders_enabled': true,
          'reminders_day_tips': false,
        },
      );
      await settle(tester);
      await log(tester, kcal: 1900, protein: 0, fat: 80, sugars: 95);
      expect(notifications.shown, isEmpty);
      expect(
        notifications.planned.where(
          (n) => n.kind == NotificationKind.bigMorning,
        ),
        isEmpty,
      );
    });

    testWidgets('„Kräftiger Start“ before lunch after a big morning, gone '
        'once lunch is logged', (tester) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 900, protein: 0);
      final tip = notifications.planned
          .where((n) => n.kind == NotificationKind.bigMorning)
          .single;
      expect(tip.title, 'Kräftiger Start in den Tag');
      expect(
        tip.body,
        'Bis jetzt 900 kcal – für den Rest des Tages bleiben dir 1.100 kcal. '
        'Bleib an deinem Ziel dran 💪',
      );
      // 30 minutes before the lunch reminder (14:00).
      expect((tip.time!.hour, tip.time!.minute), (13, 30));

      await log(tester, kcal: 500, protein: 0, meal: 'lunch');
      expect(
        notifications.planned.where(
          (n) => n.kind == NotificationKind.bigMorning,
        ),
        isEmpty,
      );
    });

    testWidgets('„Kräftiger Start“ names the target weight', (tester) async {
      await setGoal();
      await start(tester);
      await containerOf(tester).read(targetWeightProvider.notifier).set(55);
      await settle(tester);
      await log(tester, kcal: 900, protein: 0);
      expect(
        notifications.planned
            .singleWhere((n) => n.kind == NotificationKind.bigMorning)
            .body,
        'Bis jetzt 900 kcal – für den Rest des Tages bleiben dir 1.100 kcal. '
        'Du bist auf dem Weg zu 55 kg 💪',
      );
    });

    testWidgets('no „Kräftiger Start“ below 40 %, when gaining or without a '
        'goal', (tester) async {
      await setGoal();
      await start(tester);
      await log(tester, kcal: 700, protein: 0);
      bool planned() => notifications.planned.any(
        (n) => n.kind == NotificationKind.bigMorning,
      );
      expect(planned(), isFalse);

      await setGoal(goalType: GoalType.gainSlow);
      await log(tester, kcal: 500, protein: 0);
      expect(planned(), isFalse);
    });
  });

  group('tapping a notification', () {
    testWidgets('a meal reminder opens "add food" for that meal today', (
      tester,
    ) async {
      await start(tester);
      final lunch = await slotId('lunch');
      notifications.tap(NotificationPayload.meal(lunch));
      await settle(tester);
      expect(location(tester), '/today/add/2026-11-14/$lunch');
      expect(find.byType(AddFoodPage), findsOneWidget);
      expect(find.text('Mittagessen'), findsWidgets);
      expect(find.text('Heute, 14. Nov.'), findsOneWidget);
    });

    testWidgets('the weekly review opens the statistics', (tester) async {
      await start(tester);
      notifications.tap(NotificationPayload.stats);
      await settle(tester);
      expect(location(tester), '/stats');
      expect(find.byType(StatsPage), findsOneWidget);
    });

    testWidgets('others open "Heute" (also from another tab)', (tester) async {
      await start(tester);
      containerOf(tester).read(routerProvider).go(Routes.profile);
      await settle(tester);
      notifications.tap(NotificationPayload.today);
      await settle(tester);
      expect(location(tester), '/today');
    });

    testWidgets('a notification that started the app opens its page', (
      tester,
    ) async {
      notifications.launch = NotificationPayload.stats;
      await start(tester);
      expect(location(tester), '/stats');
    });
  });
}
