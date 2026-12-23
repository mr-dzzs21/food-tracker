import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/fasting/fasting.dart';
import 'package:food_tracker/features/fasting/fasting_repository.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/live_activity/live_activities.dart';
import 'package:food_tracker/features/live_activity/live_activity_service.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_live_activity.dart';
import '../../helpers/pump_app.dart';

// The app starts, updates and ends the Live Activity "Heute" – checked with a
// fake "phone" that acts like iOS (one activity, ended by the system after
// 8 hours or a swipe).

void main() {
  late AppDatabase db;
  late DiaryRepository diary;
  late FakeLiveActivityService phone;

  setUp(() {
    db = newTestDatabase();
    diary = DiaryRepository(db, Clock.fixed(testNow));
    phone = FakeLiveActivityService();
  });

  tearDown(() => db.close());

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)));

  LiveActivities activities(WidgetTester tester) =>
      containerOf(tester).read(liveActivitiesProvider);

  /// Lets the app finish talking to the "phone".
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await activities(tester).idle;
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    bool? enabled = true,
    Locale locale = const Locale('de'),
    Clock? clock,
  }) async {
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      clock: clock,
      liveActivities: phone,
      boolPreferences: {'live_activity_enabled': ?enabled},
    );
    await settle(tester);
  }

  /// Into the background and back, step by step like on a phone.
  Future<void> backToTheApp(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  /// Logs 100 g of a food with [kcal] and [protein] for breakfast on [day].
  Future<void> log(
    WidgetTester tester, {
    double kcal = 250,
    double protein = 10,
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
            createdAt: testNow,
          ),
        );
    final breakfast = (await db.select(db.mealSlots).get()).first;
    await diary.addEntry(
      food: food,
      amount: 100,
      day: day,
      mealSlotId: breakfast.id,
    );
    if (find.byType(FoodTrackerApp).evaluate().isNotEmpty) {
      await settle(tester);
    }
  }

  Future<void> setGoal({int kcal = 2000, double? protein = 100}) =>
      GoalsRepository(
        db,
        Clock.fixed(testNow),
      ).saveGoal(kcal: kcal, protein: protein);

  testWidgets('starts when the app opens, with today\'s numbers', (
    tester,
  ) async {
    await start(tester);
    expect(phone.calls, ['start']);
    final shown = phone.shown!;
    expect(shown.day, '2026-11-14');
    expect(shown.staleAt, DateTime(2026, 11, 15));
    // No goal: the EU reference intake.
    expect(shown.headline, '0 kcal gegessen');
    expect(shown.detail, 'von 2.000 kcal (Richtwert)');
  });

  testWidgets('with a goal: kcal left and the macros', (tester) async {
    await setGoal();
    await log(tester, kcal: 1150, protein: 62);
    await start(tester);
    final shown = phone.shown!;
    expect(shown.headline, '850 kcal übrig');
    expect(shown.detail, '1.150 von 2.000 kcal');
    expect(shown.macros.first.value, '62/100 g');
  });

  testWidgets('a fresh install never starts a lock screen activity', (
    tester,
  ) async {
    await start(tester, enabled: null);
    await log(tester);
    await settle(tester);
    await backToTheApp(tester);
    expect(phone.started, isEmpty);
    expect(phone.runningDay, isNull);
  });

  testWidgets('switched off in the profile: nothing starts', (tester) async {
    await start(tester, enabled: false);
    expect(phone.calls, isEmpty);
  });

  testWidgets('nothing on phones without Live Activities or when they are '
      'off in the iOS settings', (tester) async {
    for (final availability in [
      LiveActivityAvailability.unsupported,
      LiveActivityAvailability.disabled,
    ]) {
      phone = FakeLiveActivityService(availabilityValue: availability);
      await start(tester);
      await log(tester);
      expect(phone.calls, isEmpty, reason: availability.name);
    }
  });

  testWidgets('every diary change updates it; equal numbers send nothing', (
    tester,
  ) async {
    await setGoal();
    await start(tester);
    await log(tester, kcal: 1150, protein: 62);
    expect(phone.calls, ['start', 'update']);
    expect(phone.shown!.headline, '850 kcal übrig');

    // Back to the app, nothing changed: no update.
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'update']);

    // Above the goal: neutral words.
    await log(tester, kcal: 970, protein: 0);
    expect(phone.shown!.headline, '120 kcal über dem Ziel');
  });

  testWidgets('a new goal updates it', (tester) async {
    await start(tester);
    await setGoal(kcal: 2500);
    await settle(tester);
    expect(phone.calls, ['start', 'update']);
    expect(phone.shown!.headline, '2.500 kcal übrig');
  });

  testWidgets('swiped away: the first entry of the day brings it back, '
      'later entries do not', (tester) async {
    await start(tester);
    phone.endedBySystem();
    await log(tester);
    expect(phone.calls, ['start', 'start']);
    expect(phone.shown!.headline, '250 kcal gegessen');

    phone.endedBySystem();
    await log(tester);
    expect(phone.calls, ['start', 'start']);
    expect(phone.runningDay, isNull);
  });

  testWidgets('starting a fast shows its countdown, also after a swipe; '
      'ending it removes the countdown', (tester) async {
    await start(tester);
    phone.endedBySystem();
    final fasting = containerOf(tester).read(fastingRepositoryProvider);

    await fasting.start(FastingPlan.h16);
    await settle(tester);
    expect(phone.calls, ['start', 'start']);
    expect(phone.shown!.fasting!.title, 'Fasten · 16:8');
    expect(phone.shown!.fasting!.endsAt, DateTime(2026, 11, 15, 4));

    await fasting.changePlan(FastingPlan.h18);
    await settle(tester);
    expect(phone.calls.last, 'update');
    expect(phone.shown!.fasting!.endsAt, DateTime(2026, 11, 15, 6));

    await fasting.end();
    await settle(tester);
    expect(phone.calls.last, 'update');
    expect(phone.shown!.fasting, isNull);
  });

  testWidgets('a fast that runs when the app opens is on the activity', (
    tester,
  ) async {
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(
            startedAt: DateTime(2026, 11, 14, 2),
            fastHours: 14,
          ),
        );
    await start(tester);
    expect(phone.shown!.fasting!.title, 'Fasten · 14:10');
  });

  testWidgets('ended by iOS after 8 hours: the next app open starts a new '
      'one', (tester) async {
    await start(tester);
    phone.endedBySystem();
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'start']);
    expect(phone.runningDay, '2026-11-14');
  });

  testWidgets('after midnight: back in the app, yesterday\'s activity is '
      'ended and today\'s starts', (tester) async {
    var now = DateTime(2026, 11, 14, 22);
    await log(tester, kcal: 1800);
    await start(tester, clock: Clock(() => now));
    expect(phone.shown!.headline, '1.800 kcal gegessen');

    now = DateTime(2026, 11, 15, 7, 30);
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'end', 'start']);
    expect(phone.shown!.day, '2026-11-15');
    expect(phone.shown!.headline, '0 kcal gegessen');
    expect(phone.shown!.staleAt, DateTime(2026, 11, 16));
  });

  testWidgets('an activity from yesterday at app start is replaced', (
    tester,
  ) async {
    phone.runningDay = '2026-11-13';
    await start(tester);
    expect(phone.calls, ['end', 'start']);
    expect(phone.runningDay, '2026-11-14');
  });

  testWidgets('the profile switch: off ends it, on starts it again', (
    tester,
  ) async {
    await start(tester);
    await activities(tester).setEnabled(false);
    await settle(tester);
    expect(phone.calls, ['start', 'end']);
    expect(
      await SharedPreferencesAsync().getBool(LiveActivitySetting.key),
      isFalse,
    );
    // Switched off, diary changes and app opens start nothing.
    await log(tester);
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'end']);

    await activities(tester).setEnabled(true);
    await settle(tester);
    expect(phone.calls, ['start', 'end', 'start']);
    expect(phone.shown!.headline, '250 kcal gegessen');
  });

  testWidgets('endAll ("Alle Daten löschen") ends it until the app opens '
      'again', (tester) async {
    await start(tester);
    await activities(tester).endAll();
    await settle(tester);
    expect(phone.calls, ['start', 'end']);
    expect(phone.runningDay, isNull);
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'end', 'start']);
  });

  testWidgets('iOS refuses to start one: the app goes on, the next app '
      'open tries again', (tester) async {
    phone.startError = PlatformException(code: 'live_activity_failed');
    await start(tester);
    expect(phone.calls, ['start']);
    expect(phone.runningDay, isNull);
    expect(tester.takeException(), isNull);

    phone.startError = null;
    await backToTheApp(tester);
    expect(phone.calls, ['start', 'start']);
    expect(phone.runningDay, '2026-11-14');
  });

  testWidgets('choosing another design updates the activity', (tester) async {
    await start(tester);
    expect(phone.shown!.design, 'sky');
    await containerOf(tester)
        .read(darkStyleProvider.notifier)
        .set(DarkStyle.glass);
    await containerOf(tester)
        .read(themeModeProvider.notifier)
        .set(ThemeMode.dark);
    await settle(tester);
    expect(phone.calls.last, 'update');
    expect(phone.shown!.design, 'glass');
    expect(phone.shown!.appearance, 'dark');
  });

  testWidgets('English texts in the English app', (tester) async {
    await start(tester, locale: const Locale('en'));
    expect(phone.shown!.headline, '0 kcal eaten');
    expect(phone.shown!.staleText, 'Open the app for today');
  });

  testWidgets('the link of the activity opens "Heute" on today', (
    tester,
  ) async {
    await start(tester);
    final container = containerOf(tester);
    container.read(selectedDayProvider.notifier).previous();
    container.read(routerProvider).go(Routes.stats);
    await tester.pumpAndSettle();

    container.read(routerProvider).go(Routes.todayNow);
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.toString(), Routes.today);
    expect(container.read(selectedDayProvider), '2026-11-14');
    expect(find.text('14. November'), findsOneWidget);
  });
}
