import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/widgets/app_card.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/core/widgets/card_list.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goal_page.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/live_activity/live_activities.dart';
import 'package:food_tracker/features/live_activity/live_activity_service.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/photo/photo_consent_page.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/profile/profile_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_live_activity.dart';
import '../../helpers/fake_pro_store.dart';
import '../../helpers/photo_helpers.dart';
import '../../helpers/pro_helpers.dart';
import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  /// Starts the app on a tall screen and opens the "Profil" tab.
  Future<void> openProfile(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
    List<Override> overrides = const [],
    Map<String, int> intPreferences = const {},
    FakeLiveActivityService? liveActivities,
  }) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      extraOverrides: overrides,
      intPreferences: intPreferences,
      liveActivities: liveActivities,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<List<MealSlot>> mealSlotsInOrder() => (db.select(
    db.mealSlots,
  )..orderBy([(s) => OrderingTerm.asc(s.position)])).get();

  ThemeMode themeModeOf(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

  testWidgets('without a goal: "Noch kein Ziel" opens the goal page', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Noch kein Ziel'), findsOneWidget);
    await tester.tap(find.text('Ziel festlegen'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalPage), findsOneWidget);
  });

  testWidgets('with a goal: kcal and macros', (tester) async {
    await GoalsRepository(
      db,
      Clock.fixed(testNow),
    ).saveGoal(kcal: 2300, protein: 64, carbs: 338.4, fat: 76.6);
    await openProfile(tester);
    expect(find.text('2.300 kcal pro Tag'), findsOneWidget);
    expect(
      find.text('Eiweiß: 64 g · Kohlenhydrate: 338 g · Fett: 77 g'),
      findsOneWidget,
    );
    expect(find.text('Ziel ändern'), findsOneWidget);
  });

  MaterialApp app(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp));

  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();
  }

  testWidgets('"Darstellung": light, dark or like the system, and the dark '
      'design – stored', (tester) async {
    await openProfile(tester);
    expect(themeModeOf(tester), ThemeMode.system);
    // The language is set to German by the test helper, so only the theme
    // tile shows "Wie das System".
    expect(find.text('Wie das System · Abendhimmel'), findsOneWidget);

    await tester.tap(find.text('Darstellung'));
    await tester.pumpAndSettle();
    expect(find.text('Dunkles Design'), findsOneWidget);
    for (final name in ['Glas & Foto', 'Farbige Karten', 'Abendhimmel']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(
      find.bySemanticsLabel(RegExp('Abendhimmel, ausgewählt')),
      findsOneWidget,
    );

    await tester.tap(find.text('Dunkel'));
    await tester.pumpAndSettle();
    expect(themeModeOf(tester), ThemeMode.dark);
    await tester.tap(find.text('Farbige Karten'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      app(tester).darkTheme!.extension<AppColors>(),
      AppColors.darkColorful,
    );

    await closeSheet(tester);
    expect(find.text('Dunkel · Farbige Karten'), findsOneWidget);
    expect(await SharedPreferencesAsync().getString('theme_mode'), 'dark');
    expect(await SharedPreferencesAsync().getString('dark_style'), 'colorful');
  });

  testWidgets('a dark design chosen while the app is light shows it', (
    tester,
  ) async {
    await openProfile(tester);
    await tester.tap(find.text('Darstellung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hell'));
    await tester.pumpAndSettle();
    expect(themeModeOf(tester), ThemeMode.light);

    await tester.tap(find.text('Glas & Foto'));
    await tester.pumpAndSettle();
    expect(themeModeOf(tester), ThemeMode.dark);
    expect(await SharedPreferencesAsync().getString('dark_style'), 'glass');
  });

  testWidgets('"Darstellung" in English', (tester) async {
    await openProfile(tester, locale: const Locale('en'));
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    expect(find.text('Dark design'), findsOneWidget);
    for (final name in ['Glass & photo', 'Colourful cards', 'Evening sky']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('"Sprache" switches all texts at once', (tester) async {
    await openProfile(tester);
    await tester.tap(find.text('Sprache'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.text('Profile'),
      ),
      findsOneWidget,
    );
    expect(find.text('Sprache'), findsNothing);
    expect(await SharedPreferencesAsync().getString('locale'), 'en');

    // And back to German.
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deutsch'));
    await tester.pumpAndSettle();
    expect(find.text('Sprache'), findsOneWidget);
  });

  testWidgets('eating-disorder help opens with the helpline', (tester) async {
    await openProfile(tester);
    await tester.tap(find.text('Hilfe bei Essstörungen'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('0221 892031 anrufen'), findsOneWidget);
    expect(find.text('Mo–Do 10–22 Uhr, Fr–So 10–18 Uhr'), findsOneWidget);
    expect(find.text('Webseite: essstoerungen.bioeg.de'), findsOneWidget);
  });

  testWidgets('"Alle Daten löschen" clears entries and restores the meals', (
    tester,
  ) async {
    final clock = Clock.fixed(testNow);
    final diary = DiaryRepository(db, clock);
    // A diary entry, an own food, a goal, a renamed and an extra meal.
    final food = await db
        .into(db.foods)
        .insertReturning(
          FoodsCompanion.insert(
            source: FoodSource.user,
            name: 'Linsensuppe',
            kcal: const Value(80),
            createdAt: testNow,
          ),
        );
    // A plain query, not `watchMealSlots().first`: in the fake-async zone of
    // testWidgets, a cancelled drift watch stream made the next transaction
    // (addEntry) wait forever – the test hung.
    final slots = await mealSlotsInOrder();
    await diary.addEntry(
      food: food,
      amount: 300,
      day: '2026-11-14',
      mealSlotId: slots.first.id,
    );
    await diary.updateMealSlot(
      slots.first.id,
      customName: 'Morgens',
      startMinute: null,
    );
    await diary.addMealSlot(name: 'Spätsnack');
    await GoalsRepository(db, clock).saveGoal(kcal: 2000);

    await openProfile(tester);
    // After the start: the test helper replaces the preferences store.
    await SharedPreferencesAsync().setBool('goal_card_dismissed', true);
    await tester.tap(find.text('Alle Daten löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Alle Daten löschen?'), findsOneWidget);
    await tester.tap(find.text('Alles löschen'));
    await tester.pumpAndSettle();

    expect(await db.select(db.diaryEntries).get(), isEmpty);
    expect(await db.select(db.foods).get(), isEmpty);
    expect(await db.select(db.userGoal).get(), isEmpty);
    final meals = await mealSlotsInOrder();
    expect(meals.map((s) => s.builtIn), [
      'breakfast',
      'lunch',
      'dinner',
      'snacks',
    ]);
    expect(meals.every((s) => s.customName == null), isTrue);
    expect(await SharedPreferencesAsync().getKeys(), isEmpty);

    // The goal card resets (the language follows the test device now).
    expect(find.text('No goal yet'), findsOneWidget);
    expect(find.text('Alle Daten wurden gelöscht.'), findsOneWidget);
  });

  testWidgets(
    'settings are card rows; "Alle Daten löschen" in rating colours',
    (tester) async {
      await openProfile(tester);
      for (final title in [
        'Mahlzeiten',
        'Eigene Lebensmittel',
        'Darstellung',
        'Sprache',
        'Hilfe bei Essstörungen',
        'Über die App & Lizenzen',
        'Alle Daten löschen',
      ]) {
        expect(
          find.ancestor(of: find.text(title), matching: find.byType(CardRow)),
          findsOneWidget,
          reason: title,
        );
      }
      final delete = tester.widget<Text>(find.text('Alle Daten löschen'));
      expect(delete.style!.color, AppColors.light.ratingHigh);
    },
  );

  testWidgets('dark mode and text scale 2.0 on a phone: no overflow', (
    tester,
  ) async {
    await GoalsRepository(
      db,
      Clock.fixed(testNow),
    ).saveGoal(kcal: 2300, protein: 64, carbs: 338, fat: 77);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(tester, db: db, themeMode: ThemeMode.dark);
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2.300 kcal pro Tag'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Alle Daten löschen'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Alle Daten löschen'), findsOneWidget);
  });

  testWidgets('"Abbrechen" deletes nothing', (tester) async {
    await GoalsRepository(db, Clock.fixed(testNow)).saveGoal(kcal: 2000);
    await openProfile(tester);
    await tester.tap(find.text('Alle Daten löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(await db.select(db.userGoal).get(), hasLength(1));
  });

  group('Mealtrack AI Pro', () {
    testWidgets('free: the free AI actions left; opens the paywall', (
      tester,
    ) async {
      await openProfile(
        tester,
        overrides: proOverrides(
          store: FakeProStore(),
          status: FakeProStatus(const ProStatus(pro: false, freeLeft: 7)),
        ),
      );
      expect(find.text('Mealtrack AI Pro'), findsOneWidget);
      expect(find.text('Noch 7 von 10 KI-Aktionen gratis'), findsOneWidget);
      await tester.tap(find.text('Mealtrack AI Pro'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    testWidgets('has room to the goal card above it', (tester) async {
      await openProfile(
        tester,
        overrides: proOverrides(
          store: FakeProStore(),
          status: FakeProStatus(const ProStatus(pro: false, freeLeft: 7)),
        ),
      );
      final goalBottom = tester.getRect(find.byType(SummaryCard)).bottom;
      final proTop = tester
          .getRect(
            find
                .ancestor(
                  of: find.text('Mealtrack AI Pro'),
                  matching: find.byType(CardGroup),
                )
                .first,
          )
          .top;
      expect(proTop - goalBottom, greaterThanOrEqualTo(12));
    });

    testWidgets('all used up', (tester) async {
      await openProfile(
        tester,
        overrides: proOverrides(
          store: FakeProStore(),
          status: FakeProStatus(const ProStatus(pro: false, freeLeft: 0)),
        ),
      );
      expect(find.text('Gratis-KI-Aktionen aufgebraucht'), findsOneWidget);
    });

    testWidgets('Pro: until when', (tester) async {
      await openProfile(
        tester,
        overrides: proOverrides(
          store: FakeProStore(),
          status: FakeProStatus(
            ProStatus(pro: true, expiresAt: DateTime.utc(2027, 12, 13, 10)),
          ),
        ),
      );
      expect(find.text('Pro bis 13.12.2027'), findsOneWidget);
    });

    testWidgets('not there in a build without the AI server', (tester) async {
      await openProfile(tester);
      expect(find.text('Mealtrack AI Pro'), findsNothing);
    });
  });

  group('KI-Foto switch', () {
    final withAi = [mealAiModeProvider.overrideWithValue(MealAiMode.demo)];

    Finder photoSwitch() => find.descendant(
      of: find.ancestor(
        of: find.text('KI-Funktionen erlaubt'),
        matching: find.byType(CardRow),
      ),
      matching: find.byType(Switch),
    );

    bool switchValue(WidgetTester tester) =>
        tester.widget<Switch>(photoSwitch()).value;

    testWidgets('not there in a build without AI', (tester) async {
      await openProfile(tester);
      expect(find.text('KI-Funktionen erlaubt'), findsNothing);
    });

    testWidgets('switching on opens the consent page; "Erlauben" turns it on', (
      tester,
    ) async {
      await openProfile(tester, overrides: withAi);
      expect(switchValue(tester), isFalse);
      expect(
        find.text('Aus – es wird nichts an die KI gesendet.'),
        findsOneWidget,
      );

      await tester.tap(photoSwitch());
      await tester.pumpAndSettle();
      expect(find.byType(PhotoConsentPage), findsOneWidget);
      // Nothing is allowed before the user decides.
      expect(
        await SharedPreferencesAsync().getInt('meal_ai_consent_version'),
        isNull,
      );

      await tester.tap(find.text('Erlauben'));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoConsentPage), findsNothing);
      expect(switchValue(tester), isTrue);
      expect(
        find.text(
          'Fotos, Suchbegriffe und Rezeptwünsche gehen an den KI-Server.',
        ),
        findsOneWidget,
      );
      expect(
        await SharedPreferencesAsync().getInt('meal_ai_consent_version'),
        mealAiConsentVersion,
      );
    });

    testWidgets('"Nicht jetzt" on the consent page leaves it off', (
      tester,
    ) async {
      await openProfile(tester, overrides: withAi);
      await tester.tap(find.text('KI-Funktionen erlaubt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nicht jetzt'));
      await tester.pumpAndSettle();

      expect(switchValue(tester), isFalse);
      expect(
        await SharedPreferencesAsync().getInt('meal_ai_consent_version'),
        isNull,
      );
    });

    testWidgets('switching off withdraws at once, without a question', (
      tester,
    ) async {
      await openProfile(
        tester,
        overrides: withAi,
        intPreferences: photoConsentGiven,
      );
      expect(switchValue(tester), isTrue);

      await tester.tap(photoSwitch());
      await tester.pumpAndSettle();

      expect(switchValue(tester), isFalse);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(
          'KI-Funktionen sind aus. Es wird nichts mehr an die KI gesendet.',
        ),
        findsOneWidget,
      );
      expect(
        await SharedPreferencesAsync().getInt('meal_ai_consent_version'),
        isNull,
      );
    });

    testWidgets('while the permission is given it can always be withdrawn, '
        'also in a build without AI', (tester) async {
      await openProfile(tester, intPreferences: photoConsentGiven);
      expect(switchValue(tester), isTrue);
      await tester.tap(find.text('KI-Funktionen erlaubt'));
      await tester.pumpAndSettle();
      expect(find.text('KI-Funktionen erlaubt'), findsNothing);
    });

    testWidgets('"Alle Daten löschen" takes the permission back, too', (
      tester,
    ) async {
      await openProfile(
        tester,
        overrides: withAi,
        intPreferences: photoConsentGiven,
      );
      await tester.tap(find.text('Alle Daten löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alles löschen'));
      await tester.pumpAndSettle();

      expect(
        await SharedPreferencesAsync().getInt('meal_ai_consent_version'),
        isNull,
      );
      // The language follows the test device (English) after deleting.
      final row = find.ancestor(
        of: find.text('AI features allowed'),
        matching: find.byType(CardRow),
      );
      expect(
        tester
            .widget<Switch>(
              find.descendant(of: row, matching: find.byType(Switch)),
            )
            .value,
        isFalse,
      );
    });

    testWidgets('screen readers read row and switch as one toggle', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openProfile(tester, overrides: withAi);
      expect(
        tester.getSemantics(photoSwitch()),
        matchesSemantics(
          label:
              'KI-Funktionen erlaubt\nAus – es wird nichts an die KI gesendet.',
          hasToggledState: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('Live-Aktivität', () {
    /// Lets the app finish talking to the fake "phone".
    Future<void> settle(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await ProviderScope.containerOf(tester.element(find.byType(ProfilePage)))
          .read(liveActivitiesProvider)
          .idle;
      await tester.pumpAndSettle();
    }

    Finder switchOf(String title) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(CardRow)),
      matching: find.byType(Switch),
    );

    testWidgets('only on phones that support it (not Android, iPad, old iOS)', (
      tester,
    ) async {
      await openProfile(tester);
      expect(find.text('Live-Aktivität'), findsNothing);
    });

    testWidgets('opt in starts the activity, off ends it, on starts '
        'it again', (tester) async {
      final phone = FakeLiveActivityService();
      await openProfile(tester, liveActivities: phone);
      await settle(tester);
      expect(
        find.text(
          'Zeigt Kalorien, Makros und laufende Fastenzeiten auf dem Sperrbildschirm und in der Dynamic Island.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(switchOf('Live-Aktivität')).value, isFalse);
      expect(phone.runningDay, isNull);
      await tester.tap(switchOf('Live-Aktivität'));
      await settle(tester);
      expect(phone.runningDay, '2026-11-14');

      await tester.tap(switchOf('Live-Aktivität'));
      await settle(tester);
      expect(tester.widget<Switch>(switchOf('Live-Aktivität')).value, isFalse);
      expect(phone.calls.last, 'end');
      expect(phone.runningDay, isNull);

      // The whole row is the switch.
      await tester.tap(find.text('Live-Aktivität'));
      await settle(tester);
      expect(tester.widget<Switch>(switchOf('Live-Aktivität')).value, isTrue);
      expect(phone.calls.last, 'start');
    });

    testWidgets('off in the iOS settings: the row says where to turn it on', (
      tester,
    ) async {
      await openProfile(
        tester,
        liveActivities: FakeLiveActivityService(
          availabilityValue: LiveActivityAvailability.disabled,
        ),
      );
      expect(
        find.text(
          'In den iOS-Einstellungen ausgeschaltet: Mealtrack AI → '
          'Live-Aktivitäten',
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Alle Daten löschen" ends it and leaves the switch off', (
      tester,
    ) async {
      final phone = FakeLiveActivityService();
      await openProfile(tester, liveActivities: phone);
      await settle(tester);
      await tester.tap(switchOf('Live-Aktivität'));
      await settle(tester);
      expect(phone.runningDay, '2026-11-14');

      await tester.tap(find.text('Alle Daten löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alles löschen'));
      await settle(tester);
      expect(phone.calls.last, 'end');
      expect(phone.runningDay, isNull);
      // The language follows the test device (English) after the reset.
      expect(tester.widget<Switch>(switchOf('Live Activity')).value, isFalse);
      expect(
        await SharedPreferencesAsync().getBool(LiveActivitySetting.key),
        isNull,
      );
    });
  });
}
