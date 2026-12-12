import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/onboarding/onboarding_controller.dart';
import 'package:food_tracker/features/onboarding/onboarding_gate.dart';
import 'package:food_tracker/features/onboarding/onboarding_page.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

// The onboarding as a user sees it: it comes 5 s after the first start on
// "Heute", one question per screen, everything can be skipped; "Ziel neu
// berechnen" in the profile opens it again.

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)));

  Future<void> start(WidgetTester tester, {Locale? locale}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      onboarding: true,
      locale: locale ?? const Locale('de'),
    );
  }

  Future<void> waitForOnboarding(WidgetTester tester) async {
    await tester.pump(onboardingDelay);
    await tester.pumpAndSettle();
  }

  String location(WidgetTester tester) =>
      containerOf(tester)
          .read(routerProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path;

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  group('the 5 seconds on "Heute"', () {
    testWidgets('a new user sees "Heute" first, then the onboarding', (
      tester,
    ) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byType(OnboardingPage), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsOneWidget);
      expect(find.text('Schön, dass du da bist!'), findsOneWidget);
    });

    testWidgets('elsewhere the time stands still', (tester) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 2));
      await tapText(tester, 'Statistik');
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsNothing);

      await tapText(tester, 'Heute');
      await waitForOnboarding(tester);
      expect(find.byType(OnboardingPage), findsOneWidget);
    });

    testWidgets('someone who already logged food never gets it', (
      tester,
    ) async {
      final food = await db
          .into(db.foods)
          .insertReturning(
            FoodsCompanion.insert(
              source: FoodSource.user,
              name: 'Brot',
              kcal: const Value(250),
              createdAt: testNow,
            ),
          );
      final slot = (await db.select(db.mealSlots).get()).first;
      await DiaryRepository(db, Clock.fixed(testNow)).addEntry(
        food: food,
        amount: 100,
        day: '2026-11-14',
        mealSlotId: slot.id,
      );
      await start(tester);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsNothing);
      expect(await SharedPreferencesAsync().getString('onboarding'), 'done');
    });
  });

  testWidgets('all questions; "Los geht\'s" saves goal, target and design', (
    tester,
  ) async {
    await start(tester);
    await waitForOnboarding(tester);
    await tapText(tester, "Los geht's");
    expect(find.text('Was ist dein Ziel?'), findsOneWidget);
    await tapText(tester, 'Abnehmen');
    await tapText(tester, 'Weiter');
    await tapText(tester, 'männlich');
    await tapText(tester, 'Weiter');
    expect(find.text('Wie alt bist du?'), findsOneWidget);
    await tapText(tester, 'Weiter'); // 30 years
    await tapText(tester, 'Weiter'); // 170 cm
    await tapText(tester, 'Weiter'); // 70 kg
    expect(find.text('Was ist dein Wunschgewicht?'), findsOneWidget);
    expect(find.text('5 kg weniger als jetzt'), findsOneWidget);
    await tapText(tester, 'Weiter'); // 65 kg
    expect(find.text('Wie schnell möchtest du abnehmen?'), findsOneWidget);
    await tapText(tester, 'Zügig');
    expect(find.textContaining('Dein Ziel erreichst du etwa'), findsOneWidget);
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Regelmäßig');
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Etwas aktiv');
    await tapText(tester, 'Weiter');
    expect(find.text('Wie soll deine App aussehen?'), findsOneWidget);
    await tapText(tester, 'Farbige Karten');
    await tapText(tester, 'Weiter');
    expect(find.text('Sollen wir dich erinnern?'), findsOneWidget);
    await tester.tap(find.text('Später'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Dein Plan wird erstellt …'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Dein Tagesziel'), findsOneWidget);
    expect(find.text('kcal pro Tag'), findsOneWidget);
    final expected = containerOf(tester)
        .read(onboardingControllerProvider)
        .answers
        .result;

    await tapText(tester, "Los geht's");
    expect(find.byType(OnboardingPage), findsNothing);
    expect(location(tester), Routes.today);
    final goal = (await db.select(db.userGoal).get()).single;
    expect(goal.kcal, expected.kcal.round());
    expect(goal.goalType, GoalType.lose);
    expect(goal.muscleGoal, MuscleGoal.train);
    expect(goal.activity, ActivityLevel.light);
    final prefs = SharedPreferencesAsync();
    expect(await prefs.getDouble('target_weight_kg'), 65);
    expect(await prefs.getString('dark_style'), 'colorful');
    expect(await prefs.getString('theme_mode'), 'dark');
    expect(await prefs.getString('onboarding'), 'done');
  });

  testWidgets('"Überspringen" goes on by one question', (tester) async {
    await start(tester);
    await waitForOnboarding(tester);
    // Not on the first screen: "Los geht's" is the way on.
    expect(find.text('Überspringen').hitTestable(), findsNothing);
    await tapText(tester, "Los geht's");
    await tapText(tester, 'Überspringen');
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.text('Dein Geschlecht'), findsOneWidget);
    await tapText(tester, 'Überspringen');
    expect(find.text('Wie alt bist du?'), findsOneWidget);
    expect(await db.select(db.userGoal).get(), isEmpty);
  });

  testWidgets('the "×" on the first screen closes it and saves nothing', (
    tester,
  ) async {
    await start(tester);
    await waitForOnboarding(tester);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);
    expect(await db.select(db.userGoal).get(), isEmpty);
    expect(await SharedPreferencesAsync().getString('onboarding'), 'skipped');
    // It does not come again by itself.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);
  });

  testWidgets('a design shows in the whole app at once', (tester) async {
    await start(tester);
    await waitForOnboarding(tester);
    final controller = containerOf(tester)
        .read(onboardingControllerProvider.notifier);
    while (containerOf(tester).read(onboardingControllerProvider).step !=
        OnboardingStep.design) {
      controller.skipStep();
    }
    await tester.pumpAndSettle();
    expect(
      find.text('Du kannst das später jederzeit in den Einstellungen ändern.'),
      findsOneWidget,
    );
    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    Brightness brightness() =>
        Theme.of(tester.element(find.text('Hell'))).brightness;

    await tapText(tester, 'Hell');
    expect(mode(), ThemeMode.light);
    expect(brightness(), Brightness.light);
    await tapText(tester, 'Farbige Karten');
    expect(mode(), ThemeMode.dark);
    expect(brightness(), Brightness.dark);
    // Nothing saved yet; closing brings the old look back.
    expect(await SharedPreferencesAsync().getString('theme_mode'), isNull);
    await tester.tap(find.byTooltip('Zurück'));
    await tester.pumpAndSettle();
    containerOf(tester).read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);
    expect(mode(), ThemeMode.system);
  });

  testWidgets('"Zurück" keeps the answers; gaining asks no pace', (
    tester,
  ) async {
    await start(tester);
    await waitForOnboarding(tester);
    await tapText(tester, "Los geht's");
    await tapText(tester, 'Zunehmen');
    await tapText(tester, 'Weiter');
    await tester.tap(find.byTooltip('Zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Was ist dein Ziel?'), findsOneWidget);
    expect(
      containerOf(tester).read(onboardingControllerProvider).answers.direction,
      WeightDirection.gain,
    );
    final steps = containerOf(tester).read(onboardingControllerProvider).steps;
    expect(steps, isNot(contains(OnboardingStep.pace)));
  });

  testWidgets('losing while underweight: the hint of "Tagesziel"', (
    tester,
  ) async {
    await start(tester);
    await waitForOnboarding(tester);
    final controller = containerOf(tester)
        .read(onboardingControllerProvider.notifier);
    controller.update(
      (a) => a.copyWith(
        direction: WeightDirection.lose,
        sex: Sex.female,
        heightCm: 175,
        weightKg: 50,
        look: AppLook.sky,
      ),
    );
    while (containerOf(tester).read(onboardingControllerProvider).step !=
        OnboardingStep.result) {
      controller.next();
      await tester.pump(const Duration(seconds: 3));
    }
    await tester.pumpAndSettle();
    expect(find.text('Abnehmen ist für dich nicht empfohlen'), findsOneWidget);
  });

  testWidgets('"Ziel neu berechnen" in the profile opens the questions', (
    tester,
  ) async {
    await pumpFoodTrackerApp(tester, db: db);
    containerOf(tester).read(routerProvider).go(Routes.profile);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Ziel neu berechnen'), 200);
    await tapText(tester, 'Ziel neu berechnen');
    expect(find.byType(OnboardingPage), findsOneWidget);
    // Done: on "Heute", not back in the profile.
    final controller = containerOf(tester)
        .read(onboardingControllerProvider.notifier);
    while (containerOf(tester).read(onboardingControllerProvider).step !=
        OnboardingStep.result) {
      controller.skipStep();
      await tester.pump(const Duration(seconds: 3));
    }
    await tester.pumpAndSettle();
    await tapText(tester, "Los geht's");
    expect(find.byType(OnboardingPage), findsNothing);
    expect(location(tester), Routes.today);
  });

  testWidgets('English', (tester) async {
    await start(tester, locale: const Locale('en'));
    await waitForOnboarding(tester);
    expect(find.text('Great to have you here!'), findsOneWidget);
    await tapText(tester, "Let's go");
    expect(find.text('What is your goal?'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });
}
