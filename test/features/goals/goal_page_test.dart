import 'dart:ui' show Tristate;

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/core/widgets/pill_choices.dart';
import 'package:food_tracker/core/widgets/selectable_card.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goal_page.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/profile/profile_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late GoalsRepository goals;

  setUp(() {
    db = newTestDatabase();
    goals = GoalsRepository(db, Clock.fixed(testNow));
  });

  tearDown(() => db.close());

  /// Starts the app and opens the goal page of the Profil tab (with `go`,
  /// so the profile page is below it).
  Future<void> openGoalPage(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
    Size size = const Size(800, 3200),
    double? targetKg,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db, locale: locale);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    );
    if (targetKg != null) {
      // Loaded first, so the stored (empty) value does not overwrite it.
      await container.read(targetWeightProvider.future);
      await container.read(targetWeightProvider.notifier).set(targetKg);
    }
    container.read(routerProvider).go(Routes.goal);
    await tester.pumpAndSettle();
  }

  Future<double?> savedTarget(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)))
          .read(targetWeightProvider.future);

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pump();
  }

  /// The N1 person of the brief: male, 30 y, 180 cm, 80 kg.
  Future<void> fillMale80(WidgetTester tester) async {
    await tester.tap(find.text('männlich'));
    await enter(tester, 'Alter', '30');
    await enter(tester, 'Größe', '180');
    await enter(tester, 'Gewicht', '80');
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the live result of the calculator (brief N5)', (
    tester,
  ) async {
    await openGoalPage(tester);
    expect(
      find.text(
        'Fülle Alter, Größe und Gewicht aus, dann siehst du hier dein '
        'Ergebnis.',
      ),
      findsOneWidget,
    );
    // Saving is not possible without a result.
    expect(
      tester
          .widget<CtaButton>(find.widgetWithText(CtaButton, 'Ziel übernehmen'))
          .onPressed,
      isNull,
    );

    await fillMale80(tester);
    await tapText(tester, 'Etwas aktiv');
    await tapText(tester, 'Abnehmen\n(0,5 kg/Woche)');
    // The brief's values use the DGE protein (0.8 g per kg).
    await tapText(tester, 'Nicht so wichtig');

    expect(find.text('ca. 1.780 kcal'), findsOneWidget); // basal rate
    expect(find.text('ca. 2.850 kcal'), findsOneWidget); // 2848 → "ca."
    expect(find.text('2.298 kcal'), findsOneWidget); // daily goal
    expect(find.text('mind. 64 g'), findsOneWidget); // protein
    expect(find.text('338 g'), findsOneWidget); // carbohydrates
    expect(find.text('77 g'), findsOneWidget); // fat
    expect(find.text('mind. 30 g'), findsOneWidget); // fibre
    // Where the values come from.
    expect(find.text('0,8 g pro kg Körpergewicht'), findsOneWidget);
    expect(find.text('30 % deiner Kalorien'), findsOneWidget);
    expect(find.text('Der Rest deiner Kalorien'), findsOneWidget);
    expect(find.textContaining('Tipp:'), findsNothing);
    expect(find.textContaining('Wir schlagen nicht weniger'), findsNothing);
    expect(find.text('Hinweis für unter 18-Jährige'), findsNothing);
    // Always visible: disclaimer and eating-disorder help.
    expect(find.textContaining('Schätzungen für gesunde Erwachsene'), findsOne);
    expect(find.text('0221 892031 anrufen'), findsOneWidget);
  });

  testWidgets('a goal below the floor is raised and explained (brief N8)', (
    tester,
  ) async {
    await openGoalPage(tester);
    await tester.tap(find.text('weiblich'));
    await enter(tester, 'Alter', '60');
    await enter(tester, 'Größe', '155');
    await enter(tester, 'Gewicht', '50');
    await tapText(tester, 'Abnehmen\n(0,5 kg/Woche)');

    expect(find.text('1.200 kcal'), findsOneWidget);
    expect(
      find.text('Wir schlagen nicht weniger als 1.200 kcal pro Tag vor.'),
      findsOneWidget,
    );
  });

  testWidgets('under 18: show guidance without an automatic calorie goal', (
    tester,
  ) async {
    await openGoalPage(tester);
    await enter(tester, 'Alter', '16');
    expect(find.text('Hinweis für unter 18-Jährige'), findsOneWidget);

    await enter(tester, 'Größe', '165');
    await enter(tester, 'Gewicht', '55');
    expect(find.textContaining('ca. '), findsNothing);
    expect(find.text('Hinweis für unter 18-Jährige'), findsOneWidget);

    await enter(tester, 'Alter', '18');
    expect(find.textContaining('ca. '), findsNWidgets(2));
    expect(find.text('Hinweis für unter 18-Jährige'), findsNothing);
  });

  testWidgets('invalid numbers show an error and no result', (tester) async {
    await openGoalPage(tester);
    await enter(tester, 'Alter', '130');
    await enter(tester, 'Größe', '180');
    await enter(tester, 'Gewicht', '80');
    expect(
      find.text('Bitte gib ein Alter von 1 bis 120 Jahren ein.'),
      findsOneWidget,
    );
    expect(find.textContaining('ca. '), findsNothing);
  });

  testWidgets('"Ziel übernehmen" saves the goal and goes back to Profil', (
    tester,
  ) async {
    await openGoalPage(tester);
    await fillMale80(tester);
    await tapText(tester, 'Etwas aktiv');
    await tapText(tester, 'Abnehmen\n(0,5 kg/Woche)');
    await tapText(tester, 'Ziel übernehmen');

    final goal = await goals.getGoal();
    expect(goal, isNotNull);
    expect(goal!.kcal, 2298);
    // Default without a saved goal: "Ja, ohne Krafttraining", 1.4 g per kg
    // when losing weight.
    expect(goal.protein, closeTo(112, 1e-9));
    expect(goal.muscleGoal, MuscleGoal.keep);
    expect(goal.fat, closeTo(2298 * 0.3 / 9, 1e-9));
    expect(goal.sex, Sex.male);
    expect(goal.age, 30);
    expect(goal.heightCm, 180);
    expect(goal.weightKg, 80);
    expect(goal.activity, ActivityLevel.light);
    expect(goal.goalType, GoalType.lose);

    expect(find.byType(GoalPage), findsNothing);
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('Dein Tagesziel ist gespeichert.'), findsOneWidget);
    expect(find.text('2.298 kcal pro Tag'), findsOneWidget);
  });

  testWidgets('the saved calculator goal fills the form again', (tester) async {
    await goals.saveGoal(
      kcal: 2298,
      sex: Sex.male,
      age: 30,
      heightCm: 180,
      weightKg: 80,
      activity: ActivityLevel.light,
      goalType: GoalType.lose,
    );
    await openGoalPage(tester);
    String text(String label) => tester
        .widget<EditableText>(
          find.descendant(
            of: field(label),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;
    expect(text('Alter'), '30');
    expect(text('Größe'), '180');
    expect(text('Gewicht'), '80');
    expect(find.text('2.298 kcal'), findsOneWidget);
    // Saved before the muscle question: the standard protein, unchanged.
    expect(find.text('mind. 64 g'), findsOneWidget);
    expect(find.text('0,8 g pro kg Körpergewicht'), findsOneWidget);
  });

  group('manual goal', () {
    Future<void> openManual(WidgetTester tester) async {
      await openGoalPage(tester);
      await tester.tap(find.text('Selbst eingeben'));
      await tester.pumpAndSettle();
    }

    testWidgets('above the floor: saved with default macros, no dialog', (
      tester,
    ) async {
      await openManual(tester);
      await enter(tester, 'Kalorien pro Tag', '2000');
      await tapText(tester, 'Speichern');

      expect(find.byType(AlertDialog), findsNothing);
      final goal = (await goals.getGoal())!;
      expect(goal.kcal, 2000);
      expect(goal.protein, closeTo(75, 1e-9)); // 15 % of the energy
      expect(goal.fat, closeTo(2000 * 0.3 / 9, 1e-9)); // 30 %
      expect(goal.carbs, closeTo(275, 1e-9)); // the rest
      expect(goal.sex, isNull); // no calculator inputs
    });

    testWidgets('below 1200 kcal asks once, gently', (tester) async {
      await openManual(tester);
      await enter(tester, 'Kalorien pro Tag', '1000');
      await enter(tester, 'Eiweiß', '90');
      await tapText(tester, 'Speichern');

      expect(find.text('Weniger als 1.200 kcal?'), findsOneWidget);
      await tester.tap(find.text('Ändern'));
      await tester.pumpAndSettle();
      expect(await goals.getGoal(), isNull);
      expect(find.byType(GoalPage), findsOneWidget);

      await tapText(tester, 'Speichern');
      await tester.tap(find.text('Trotzdem speichern'));
      await tester.pumpAndSettle();
      final goal = (await goals.getGoal())!;
      expect(goal.kcal, 1000);
      expect(goal.protein, 90);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('the floor uses the basal rate from the calculator fields', (
      tester,
    ) async {
      await openGoalPage(tester);
      await fillMale80(tester); // basal rate 1780 kcal
      await tester.tap(find.text('Selbst eingeben'));
      await tester.pumpAndSettle();
      await enter(tester, 'Kalorien pro Tag', '1500');
      await tapText(tester, 'Speichern');
      expect(find.text('Weniger als 1.780 kcal?'), findsOneWidget);
    });

    testWidgets('"2.000" with the German thousands dot is 2000 kcal, never 2', (
      tester,
    ) async {
      await openManual(tester);
      await enter(tester, 'Kalorien pro Tag', '2.000');
      await tapText(tester, 'Speichern');

      // No "below the floor" dialog: it is 2000 kcal.
      expect(find.byType(AlertDialog), findsNothing);
      expect((await goals.getGoal())!.kcal, 2000);
    });

    testWidgets('a decimal is no calorie goal', (tester) async {
      await openManual(tester);
      await enter(tester, 'Kalorien pro Tag', '2,5');
      await tapText(tester, 'Speichern');
      expect(
        find.text('Bitte gib einen Wert von 1 bis 10.000 kcal ein.'),
        findsOneWidget,
      );
      expect(await goals.getGoal(), isNull);
    });

    testWidgets('kcal is required', (tester) async {
      await openManual(tester);
      await tapText(tester, 'Speichern');
      expect(
        find.text('Bitte gib einen Wert von 1 bis 10.000 kcal ein.'),
        findsOneWidget,
      );
      expect(await goals.getGoal(), isNull);
    });

    String fieldText(WidgetTester tester, String label) => tester
        .widget<EditableText>(
          find.descendant(
            of: field(label),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;

    testWidgets('only the typed value changes, the others stay as they were', (
      tester,
    ) async {
      // A calculated goal (owner's case: 2320 kcal, fat 30 % = 77.3 g).
      await goals.saveGoal(
        kcal: 2320,
        protein: 118,
        fat: 2320 * 0.3 / 9,
        carbs: 282.5,
        sex: Sex.male,
        age: 18,
        heightCm: 174,
        weightKg: 59,
        activity: ActivityLevel.active,
        goalType: GoalType.lose,
        muscleGoal: MuscleGoal.train,
      );
      await openManual(tester);

      // The current values are already in the fields (whole grams).
      expect(fieldText(tester, 'Kalorien pro Tag'), '2320');
      expect(fieldText(tester, 'Eiweiß'), '118');
      expect(fieldText(tester, 'Fett'), '77');
      expect(fieldText(tester, 'Kohlenhydrate'), '283');

      await enter(tester, 'Fett', '60');
      await tapText(tester, 'Speichern');

      final goal = (await goals.getGoal())!;
      expect(goal.kcal, 2320);
      expect(goal.fat, 60);
      // Not recalculated from the new fat value.
      expect(goal.protein, 118);
      expect(goal.carbs, closeTo(282.5, 0.5));
    });

    testWidgets('a new kcal value keeps the saved macros', (tester) async {
      await goals.saveGoal(
        kcal: 2000,
        protein: 75,
        fat: 2000 * 0.3 / 9,
        carbs: 275,
      );
      await openManual(tester);
      await enter(tester, 'Kalorien pro Tag', '1800');
      await tapText(tester, 'Speichern');
      expect(
        find.textContaining('Die Makronährstoffe ergeben'),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Speichern'),
        ),
      );
      await tester.pumpAndSettle();
      final goal = (await goals.getGoal())!;
      expect(goal.kcal, 1800);
      expect(goal.protein, 75);
      expect(goal.fat, closeTo(67, 0.5));
      expect(goal.carbs, 275);
    });
  });

  group('muscles and target weight', () {
    /// Diyar's case: male, 25 y, 178 cm, 60 kg, wants 55 kg.
    Future<void> fill60(WidgetTester tester) async {
      await tester.tap(find.text('männlich'));
      await enter(tester, 'Alter', '25');
      await enter(tester, 'Größe', '178');
      await enter(tester, 'Gewicht', '60');
      await tapText(tester, 'Etwas aktiv');
    }

    testWidgets('60 → 55 kg with strength training: protein, time, BMI', (
      tester,
    ) async {
      await openGoalPage(tester);
      await fill60(tester);
      expect(find.text('Muskeln behalten?'), findsOneWidget);

      // An underweight target must neither promise a date nor be saved.
      await enter(tester, 'Zielgewicht (optional)', '55');
      expect(find.textContaining('bei diesem Tempo'), findsNothing);
      expect(find.text('Dieses Ziel ist sehr niedrig'), findsOneWidget);
      expect(
        find.text(
          'Bei 178 cm wären 55 kg ein BMI von 17,4. Als gesund gilt ein BMI '
          'ab 18,5 – bei deiner Größe ab ca. 59 kg.',
        ),
        findsOneWidget,
      );

      expect(find.text('mind. 120 g'), findsNothing);
      await enter(tester, 'Zielgewicht (optional)', '59');
      expect(
        find.textContaining('Noch 1 kg – bei diesem Tempo ca. 4 Wochen'),
        findsOneWidget,
      );
      await tapText(tester, 'Ja, mit Krafttraining');
      expect(find.text('mind. 120 g'), findsOneWidget); // 2 g × 60 kg
      expect(find.text('2 g pro kg Körpergewicht'), findsOneWidget);
      expect(find.textContaining('Tipp:'), findsNothing);

      await tapText(tester, 'Abnehmen\n(0,5 kg/Woche)');
      expect(
        find.textContaining('Noch 1 kg – bei diesem Tempo ca. 2 Wochen'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Tipp: Langsam abnehmen (0,25 kg pro Woche) schont deine Muskeln '
          'noch mehr.',
        ),
        findsOneWidget,
      );

      await tapText(tester, 'Ziel übernehmen');
      final goal = (await goals.getGoal())!;
      expect(goal.muscleGoal, MuscleGoal.train);
      expect(goal.goalType, GoalType.lose);
      expect(goal.protein, closeTo(120, 1e-9));
      expect(await savedTarget(tester), 59);
    });

    testWidgets('without training: 1.4 g per kg and a tip', (tester) async {
      await openGoalPage(tester);
      await fill60(tester);
      await tapText(tester, 'Langsam abnehmen\n(0,25 kg/Woche)');
      await tapText(tester, 'Ja, ohne Krafttraining');
      expect(find.text('mind. 84 g'), findsOneWidget);
      expect(find.text('1,4 g pro kg Körpergewicht'), findsOneWidget);
      expect(
        find.text(
          'Tipp: Mit Krafttraining (2× pro Woche) behältst du noch mehr '
          'Muskeln.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('above BMI 25 protein uses the normal weight', (tester) async {
      await openGoalPage(tester);
      await enter(tester, 'Alter', '40');
      await enter(tester, 'Größe', '170');
      await enter(tester, 'Gewicht', '100');
      await tapText(tester, 'Abnehmen\n(0,5 kg/Woche)');
      await tapText(tester, 'Ja, mit Krafttraining');
      // BMI 25 at 170 cm = 72.25 kg; × 2 g = 144.5 g.
      expect(find.text('mind. 145 g'), findsOneWidget);
      expect(
        find.text('2 g pro kg, gerechnet mit 72,3 kg (Normalgewicht)'),
        findsOneWidget,
      );
    });

    testWidgets('losing weight below BMI 18.5 shows a soft hint', (
      tester,
    ) async {
      await openGoalPage(tester);
      await enter(tester, 'Alter', '25');
      await enter(tester, 'Größe', '175');
      await enter(tester, 'Gewicht', '55');
      expect(find.text('Abnehmen ist für dich nicht empfohlen'), findsNothing);

      await tapText(tester, 'Langsam abnehmen\n(0,25 kg/Woche)');
      expect(find.text('Abnehmen ist für dich nicht empfohlen'), findsOne);
      expect(
        find.text(
          'Bei 175 cm und 55 kg liegt dein BMI bei 18,0 – schon unter 18,5, '
          'dem gesunden Bereich.',
        ),
        findsOneWidget,
      );

      await tapText(tester, 'Gewicht halten');
      expect(find.text('Abnehmen ist für dich nicht empfohlen'), findsNothing);
    });

    testWidgets('a higher target picks "Langsam zunehmen"', (tester) async {
      await openGoalPage(tester);
      await fill60(tester);
      await enter(tester, 'Zielgewicht (optional)', '62');
      expect(find.text('Muskeln aufbauen?'), findsOneWidget);
      expect(
        find.text(
          'Noch 2 kg – bei diesem Tempo ca. 8 Wochen, also bis etwa '
          'Anfang Januar 2027.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the saved target fills the form; a goal that does not fit '
        'says what to pick', (tester) async {
      await goals.saveGoal(
        kcal: 2590,
        sex: Sex.male,
        age: 25,
        heightCm: 178,
        weightKg: 60,
        activity: ActivityLevel.light,
        goalType: GoalType.maintain,
        muscleGoal: MuscleGoal.train,
      );
      await openGoalPage(tester, targetKg: 59);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: field('Zielgewicht (optional)'),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '59',
      );
      expect(
        find.text('Um 59 kg zu erreichen, wähle oben ein Tempo zum Abnehmen.'),
        findsOneWidget,
      );
      // 1.6 g per kg with training when keeping the weight.
      expect(find.text('mind. 96 g'), findsOneWidget);

      // Clearing the target removes it when saving.
      await enter(tester, 'Zielgewicht (optional)', '');
      await tapText(tester, 'Ziel übernehmen');
      expect(await savedTarget(tester), isNull);
    });

    testWidgets('an invalid target is not saved', (tester) async {
      await openGoalPage(tester);
      await fill60(tester);
      await enter(tester, 'Zielgewicht (optional)', '5');
      await tapText(tester, 'Ziel übernehmen');
      expect(
        find.text('Bitte gib ein Gewicht von 30 bis 300 kg ein.'),
        findsOneWidget,
      );
      expect(await goals.getGoal(), isNull);
      expect(find.byType(GoalPage), findsOneWidget);
    });
  });

  testWidgets('pills and activity cards select their values', (tester) async {
    final semantics = tester.ensureSemantics();
    await openGoalPage(tester);

    bool selected(String label, Type type) {
      final widget = find.ancestor(
        of: find.text(label),
        matching: find.byType(type),
      );
      final data = tester.getSemantics(widget).getSemanticsData();
      return data.flagsCollection.isSelected == Tristate.isTrue;
    }

    // The defaults: calculator, "keine Angabe", "Wenig aktiv", "halten".
    expect(selected('Berechnen', Pill), isTrue);
    expect(selected('keine Angabe', Pill), isTrue);
    expect(selected('Wenig aktiv', SelectableCard), isTrue);
    expect(selected('Gewicht halten', Pill), isTrue);

    await tapText(tester, 'weiblich');
    await tapText(tester, 'Aktiv');
    await tapText(tester, 'Langsam zunehmen\n(0,25 kg/Woche)');
    expect(selected('weiblich', Pill), isTrue);
    expect(selected('keine Angabe', Pill), isFalse);
    expect(selected('Aktiv', SelectableCard), isTrue);
    expect(selected('Wenig aktiv', SelectableCard), isFalse);
    expect(selected('Langsam zunehmen\n(0,25 kg/Woche)', Pill), isTrue);
    expect(selected('Gewicht halten', Pill), isFalse);

    // The choices are saved with the goal.
    await enter(tester, 'Alter', '30');
    await enter(tester, 'Größe', '170');
    await enter(tester, 'Gewicht', '60');
    await tapText(tester, 'Ziel übernehmen');
    final goal = (await goals.getGoal())!;
    expect(goal.sex, Sex.female);
    expect(goal.activity, ActivityLevel.active);
    expect(goal.goalType, GoalType.gainSlow);
    semantics.dispose();
  });

  testWidgets('English: result and help text', (tester) async {
    await openGoalPage(tester, locale: const Locale('en'));
    await tester.tap(find.text('male'));
    await enter(tester, 'Age', '30');
    await enter(tester, 'Height', '180');
    await enter(tester, 'Weight', '80');
    expect(find.text('approx. 1,780 kcal'), findsOneWidget);
    expect(find.text('Call 0221 892031'), findsOneWidget);
    expect(find.textContaining('talk to someone you trust'), findsOneWidget);
  });

  testWidgets('English: "2,000" kcal is 2000, "2.000" is not a whole number', (
    tester,
  ) async {
    await openGoalPage(tester, locale: const Locale('en'));
    await tester.tap(find.text('Enter myself'));
    await tester.pumpAndSettle();
    await enter(tester, 'Calories per day', '2.000');
    await tapText(tester, 'Save');
    expect(find.textContaining('Please enter'), findsOneWidget);
    expect(await goals.getGoal(), isNull);

    await enter(tester, 'Calories per day', '2,000');
    await tapText(tester, 'Save');
    expect(find.byType(AlertDialog), findsNothing);
    expect((await goals.getGoal())!.kcal, 2000);
  });

  testWidgets('survives text scale 2.0 on a small phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openGoalPage(tester, size: const Size(360, 720));
    await fillMale80(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
