import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/diary/widgets/goal_prompt.dart';
import 'package:food_tracker/features/diary/widgets/reminder_prompt.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/reminders/reminder_settings.dart';
import 'package:food_tracker/features/reminders/reminders.dart';
import 'package:food_tracker/features/reminders/reminders_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/pump_app.dart';

// The page "Erinnerungen" (Profile) and the card on "Heute".

void main() {
  late AppDatabase db;
  late FakeNotificationService notifications;

  setUp(() {
    db = newTestDatabase();
    notifications = FakeNotificationService(permission: false);
  });

  tearDown(() => db.close());

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)));

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await containerOf(tester).read(remindersProvider).idle;
    await tester.pumpAndSettle();
  }

  ReminderSettings settingsOf(WidgetTester tester) =>
      containerOf(tester).read(reminderSettingsProvider).requireValue;

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, bool> prefs = const {},
    Locale locale = const Locale('de'),
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      notifications: notifications,
      boolPreferences: prefs,
    );
    await settle(tester);
  }

  Future<void> openReminders(
    WidgetTester tester, {
    Map<String, bool> prefs = const {},
    Locale locale = const Locale('de'),
  }) async {
    await pumpApp(tester, prefs: prefs, locale: locale);
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await settle(tester);
    await tester.tap(
      find.text(locale.languageCode == 'de' ? 'Erinnerungen' : 'Reminders'),
    );
    await settle(tester);
  }

  Finder switchIn(Finder row) =>
      find.descendant(of: row, matching: find.byType(Switch));

  /// The tappable row that shows [text] (the closest InkWell around it).
  Finder cardRowWith(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

  group('page "Erinnerungen"', () {
    testWidgets('Profile shows "Erinnerungen · Aus" and opens the page; off: '
        'only the main switch', (tester) async {
      await pumpApp(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AppNavBar),
          matching: find.byIcon(Icons.person_rounded),
        ),
      );
      await settle(tester);
      expect(find.text('Erinnerungen'), findsOneWidget);
      expect(find.text('Aus'), findsOneWidget);
      await tester.tap(find.text('Erinnerungen'));
      await settle(tester);
      expect(find.byType(RemindersPage), findsOneWidget);
      expect(
        containerOf(tester).read(routerProvider).state.uri.toString(),
        '/profile/reminders',
      );
      expect(find.byType(Switch), findsOneWidget);
      expect(find.text('Mahlzeit vergessen?'), findsNothing);
      // Opening the page asks nothing.
      expect(notifications.permissionRequests, 0);
    });

    testWidgets('switching on asks the system; allowed → all four kinds on '
        'with the default times', (tester) async {
      notifications.answerToRequest = true;
      await openReminders(tester);
      await tester.tap(find.byType(Switch));
      await settle(tester);

      expect(notifications.permissionRequests, 1);
      final settings = settingsOf(tester);
      expect(settings.enabled, isTrue);
      expect(settings.meals && settings.evening, isTrue);
      expect(settings.weekly && settings.goalReached, isTrue);
      expect(settings.dayTips, isTrue);
      expect(await SharedPreferencesAsync().getBool('reminders_enabled'), true);

      for (final text in [
        'Mahlzeit vergessen?',
        'Abend-Erinnerung',
        'Wochenrückblick',
        'Ziel erreicht',
        'Tipps zu deinem Tag',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('um 10:00'), findsOneWidget); // Frühstück
      expect(find.text('um 14:00'), findsOneWidget); // Mittagessen
      expect(find.text('um 20:00'), findsOneWidget); // Abendessen
      expect(find.text('Keine Erinnerung'), findsOneWidget); // Snacks
      expect(find.text('21:00'), findsOneWidget);
      expect(find.text('19:00'), findsOneWidget);
      // Without an own goal the page says "Ziel erreicht" needs one.
      expect(
        find.textContaining('Funktioniert nur mit deinem eigenen Tagesziel.'),
        findsOneWidget,
      );
      // And the app planned the reminders.
      expect(notifications.scheduled, isNotEmpty);
    });

    testWidgets('denied on iOS: stays off, explains the iPhone settings and '
        'can open them', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      notifications.answerToRequest = false;
      await openReminders(tester);
      await tester.tap(find.byType(Switch));
      await settle(tester);

      expect(find.text('Mitteilungen sind aus'), findsOneWidget);
      expect(
        find.textContaining('Apps → Mealtrack AI → Mitteilungen'),
        findsOneWidget,
      );
      await tester.tap(find.text('Einstellungen öffnen'));
      await settle(tester);
      expect(notifications.settingsOpened, 1);
      expect(settingsOf(tester).enabled, isFalse);
      expect(notifications.scheduled, isEmpty);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('on, but notifications switched off in the system settings: '
        'a note with the way back', (tester) async {
      await openReminders(tester, prefs: {'reminders_enabled': true});
      expect(find.text('Mitteilungen sind aus'), findsOneWidget);
      expect(
        find.textContaining('Apps → Mealtrack AI → Benachrichtigungen'),
        findsOneWidget,
      );
      await tester.tap(find.text('Einstellungen öffnen'));
      await settle(tester);
      expect(notifications.settingsOpened, 1);
    });

    testWidgets('meals: off, on with the time picker, the kind switched off', (
      tester,
    ) async {
      notifications.permission = true;
      await openReminders(tester, prefs: {'reminders_enabled': true});
      expect(find.text('Mitteilungen sind aus'), findsNothing);
      // A plain query: `watchMealSlots().first` cancels a watch stream, and
      // that can make drift wait forever in widget tests.
      final slots = await db.select(db.mealSlots).get();
      final breakfast = slots.firstWhere((s) => s.builtIn == 'breakfast');
      final snacks = slots.firstWhere((s) => s.builtIn == 'snacks');

      // Breakfast off.
      await tester.tap(switchIn(cardRowWith('Frühstück')));
      await settle(tester);
      expect(settingsOf(tester).mealMinutes[breakfast.id], isNull);
      expect(settingsOf(tester).mealMinutes.containsKey(breakfast.id), isTrue);
      expect(find.text('Keine Erinnerung'), findsNWidgets(2));
      expect(
        notifications.planned.where((n) => n.payload == 'meal:${breakfast.id}'),
        isEmpty,
      );

      // Snacks on: the time picker opens at the meal's start time (15:00).
      await tester.tap(switchIn(cardRowWith('Snacks')));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(settingsOf(tester).mealMinutes[snacks.id], 15 * 60);
      expect(find.text('um 15:00'), findsOneWidget);
      expect(
        notifications.planned.where((n) => n.payload == 'meal:${snacks.id}'),
        isNotEmpty,
      );

      // Cancel in the picker: stays as it was.
      await tester.tap(switchIn(cardRowWith('Frühstück')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await settle(tester);
      expect(settingsOf(tester).mealMinutes[breakfast.id], isNull);

      // The whole kind off: the meal rows go, no meal reminder is planned.
      await tester.tap(find.text('Mahlzeit vergessen?'));
      await settle(tester);
      expect(find.text('Frühstück'), findsNothing);
      expect(settingsOf(tester).meals, isFalse);
      expect(
        notifications.planned.where((n) => n.payload.startsWith('meal:')),
        isEmpty,
      );
    });

    testWidgets('„Tipps zu deinem Tag“ can be switched off', (tester) async {
      notifications.permission = true;
      await openReminders(tester, prefs: {'reminders_enabled': true});
      await tester.scrollUntilVisible(
        find.text('Tipps zu deinem Tag'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Fett, Zucker, Salz oder Kalorien'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tipps zu deinem Tag'));
      await settle(tester);
      expect(settingsOf(tester).dayTips, isFalse);
      expect(
        await SharedPreferencesAsync().getBool('reminders_day_tips'),
        false,
      );
    });

    testWidgets('the evening time can be changed (text input of the picker)', (
      tester,
    ) async {
      notifications.permission = true;
      await openReminders(tester, prefs: {'reminders_enabled': true});
      await tester.tap(find.text('21:00'));
      await tester.pumpAndSettle();
      // Switch the picker to typing.
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '22');
      await tester.enterText(fields.at(1), '30');
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(settingsOf(tester).eveningMinute, 22 * 60 + 30);
      expect(find.text('22:30'), findsOneWidget);
      expect(
        await SharedPreferencesAsync().getInt('reminders_evening_minute'),
        22 * 60 + 30,
      );
      expect(
        notifications.planned
            .firstWhere((n) => n.title == 'Alles eingetragen?')
            .time!
            .hour,
        22,
      );
    });

    testWidgets('switching off removes everything planned', (tester) async {
      notifications.permission = true;
      await openReminders(tester, prefs: {'reminders_enabled': true});
      expect(notifications.scheduled, isNotEmpty);
      // The main switch is the first one.
      await tester.tap(find.byType(Switch).first);
      await settle(tester);
      expect(settingsOf(tester).enabled, isFalse);
      expect(notifications.scheduled, isEmpty);
      expect(find.text('Abend-Erinnerung'), findsNothing);
    });

    testWidgets('"Alle Daten löschen" removes all notifications and resets '
        'the reminders', (tester) async {
      notifications.permission = true;
      await openReminders(tester, prefs: {'reminders_enabled': true});
      expect(notifications.scheduled, isNotEmpty);
      containerOf(tester).read(routerProvider).go(Routes.profile);
      await settle(tester);
      await tester.tap(find.text('Alle Daten löschen'));
      await settle(tester);
      await tester.tap(find.text('Alles löschen'));
      await settle(tester);
      expect(notifications.cancelAllCalls, 1);
      expect(notifications.scheduled, isEmpty);
      expect(settingsOf(tester).enabled, isFalse);
    });

    testWidgets('English, text scale 2.0 on a small phone: no overflow', (
      tester,
    ) async {
      notifications.permission = true;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpFoodTrackerApp(
        tester,
        db: db,
        locale: const Locale('en'),
        notifications: notifications,
        boolPreferences: {'reminders_enabled': true},
      );
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      containerOf(tester).read(routerProvider).go(Routes.reminders);
      await settle(tester);
      for (final text in ['Forgot a meal?', 'Weekly review']) {
        await tester.scrollUntilVisible(
          find.text(text),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.scrollUntilVisible(
        find.text('Goal reached'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('card on "Heute"', () {
    Future<void> logSomething() async {
      final food = await db
          .into(db.foods)
          .insertReturning(
            FoodsCompanion.insert(
              source: FoodSource.user,
              name: 'Apfel',
              kcal: const Value(52),
              createdAt: testNow,
            ),
          );
      final slots = await db.select(db.mealSlots).get();
      await DiaryRepository(db, Clock.fixed(testNow)).addEntry(
        food: food,
        amount: 150,
        day: '2026-11-14',
        mealSlotId: slots.first.id,
      );
    }

    Future<void> setGoal() =>
        GoalsRepository(db, Clock.fixed(testNow)).saveGoal(kcal: 2000);

    testWidgets('not on an empty day and never together with the goal card', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.byType(ReminderPrompt), findsNothing);
      await logSomething();
      await settle(tester);
      // No goal yet: the goal card comes first.
      expect(find.byType(GoalPrompt), findsOneWidget);
      expect(find.byType(ReminderPrompt), findsNothing);
    });

    testWidgets('after logging (goal set): "Einschalten" asks the system, '
        'turns reminders on and the card goes', (tester) async {
      await setGoal();
      await logSomething();
      notifications.answerToRequest = true;
      await pumpApp(tester);
      expect(find.text('Erinnerungen einschalten?'), findsOneWidget);
      expect(notifications.permissionRequests, 0);
      await tester.tap(find.text('Einschalten'));
      await settle(tester);
      expect(notifications.permissionRequests, 1);
      expect(settingsOf(tester).enabled, isTrue);
      expect(find.byType(ReminderPrompt), findsNothing);
      expect(
        find.text('Erinnerungen sind an. Im Profil kannst du sie anpassen.'),
        findsOneWidget,
      );
      expect(notifications.scheduled, isNotEmpty);
    });

    testWidgets('denied: the dialog explains, the card stays', (tester) async {
      await setGoal();
      await logSomething();
      notifications.answerToRequest = false;
      await pumpApp(tester);
      await tester.tap(find.text('Einschalten'));
      await settle(tester);
      expect(find.text('Mitteilungen sind aus'), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await settle(tester);
      expect(settingsOf(tester).enabled, isFalse);
      expect(find.byType(ReminderPrompt), findsOneWidget);
    });

    testWidgets('closing it hides it for good', (tester) async {
      await setGoal();
      await logSomething();
      await pumpApp(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(ReminderPrompt),
          matching: find.byTooltip('Hinweis ausblenden'),
        ),
      );
      await settle(tester);
      expect(find.byType(ReminderPrompt), findsNothing);
      expect(
        await SharedPreferencesAsync().getBool('reminder_card_dismissed'),
        true,
      );
      expect(notifications.permissionRequests, 0);
    });

    testWidgets('not shown while reminders are on', (tester) async {
      await setGoal();
      await logSomething();
      notifications.permission = true;
      await pumpApp(tester, prefs: {'reminders_enabled': true});
      expect(find.byType(ReminderPrompt), findsNothing);
    });
  });
}
