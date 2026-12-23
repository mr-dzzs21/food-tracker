import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/clock.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/core/widgets/food_label.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/add_food_page.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/diary/widgets/add_actions.dart';
import 'package:food_tracker/features/diary/widgets/day_ring.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_photo_page.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/photo/widgets/photo_review.dart';
import 'package:food_tracker/features/photo/widgets/photo_scan.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/products/simple_foods.dart';
import 'package:food_tracker/router.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/photo_helpers.dart';
import '../../helpers/pump_app.dart';

const today = '2026-11-14';
const yesterday = '2026-11-13';

/// Simple foods the photo suggestions are matched to.
const simpleFoods = [
  SimpleFood(
    order: 1,
    key: 'skyr-natur',
    nameDe: 'Skyr natur',
    nameEn: 'Skyr, plain',
    nutrients: Nutrients(kcal: 64, protein: 10.4),
    portionGrams: 150,
    portionDe: '1 Portion',
    portionEn: '1 serving',
    blsCode: 'M710100',
  ),
  SimpleFood(
    order: 2,
    key: 'wasser',
    nameDe: 'Wasser',
    nameEn: 'Water',
    nutrients: Nutrients(kcal: 0),
    isLiquid: true,
    portionGrams: 250,
    portionDe: '1 Glas',
    portionEn: '1 glass',
    blsCode: 'N110000',
  ),
  SimpleFood(
    order: 3,
    key: 'spaghetti-bolognese',
    nameDe: 'Spaghetti Bolognese',
    nameEn: 'Spaghetti bolognese',
    nutrients: Nutrients(kcal: 156, protein: 7.4),
    portionGrams: 350,
    portionDe: '1 Teller',
    portionEn: '1 plate',
    blsCode: 'X740433',
  ),
];

/// Basic foods (BLS) – Parmesan is only here.
const basicFoods = [
  BasicFood(
    code: 'M306400',
    nameDe: 'Parmesan mind. 30 % Fett i. Tr.',
    nameEn: 'Parmesan cheese min. 30 % fat in dry matter',
    nutrients: Nutrients(kcal: 391, protein: 35.6),
  ),
];

void main() {
  late AppDatabase db;
  late FakeMealRecognizer recognizer;
  late FakeMealPhotoPicker picker;
  late int breakfastId;
  late int dinnerId;

  setUp(() async {
    db = newTestDatabase();
    recognizer = FakeMealRecognizer(result: exampleRecognition);
    picker = FakeMealPhotoPicker();
    Future<int> slotId(String builtIn) async => (await (db.select(
      db.mealSlots,
    )..where((s) => s.builtIn.equals(builtIn))).getSingle()).id;
    breakfastId = await slotId('breakfast');
    dinnerId = await slotId('dinner');
  });

  tearDown(() => db.close());

  /// Starts the app on "Heute" and opens the add-food page of [mealId] on
  /// [day] above it. With [ai] the build "has an AI" (the fakes).
  Future<GoRouter> openAddFood(
    WidgetTester tester, {
    String day = today,
    int? mealId,
    bool ai = true,
    bool consent = false,
    Locale locale = const Locale('de'),
    Size size = const Size(800, 2400),
    List<Override> overrides = const [],
    Clock? clock,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      clock: clock,
      locale: locale,
      simpleFoods: simpleFoods,
      basicFoods: basicFoods,
      intPreferences: consent ? photoConsentGiven : const {},
      extraOverrides: [
        if (ai) ...photoOverrides(recognizer: recognizer, picker: picker),
        ...overrides,
      ],
    );
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
    unawaited(router.push(Routes.addFood(day, mealId ?? breakfastId)));
    await tester.pumpAndSettle();
    return router;
  }

  Finder inAddFood(String text) =>
      find.descendant(of: find.byType(AddFoodPage), matching: find.text(text));

  /// Taps "Foto machen" on the add-food page.
  Future<void> openPhoto(WidgetTester tester) async {
    await tester.tap(inAddFood('Foto machen'));
    await tester.pumpAndSettle();
  }

  /// Takes a photo and waits for the review (the fake AI answers at once).
  Future<void> takePhoto(WidgetTester tester) async {
    await tester.tap(find.text('Foto aufnehmen'));
    await tester.pumpAndSettle();
  }

  /// The amount field of the row whose AI estimate is [estimate].
  Finder amountField(String estimate) =>
      find.ancestor(of: find.text(estimate), matching: find.byType(TextField));

  Future<List<DiaryEntry>> entries() => (db.select(
    db.diaryEntries,
  )..orderBy([(e) => OrderingTerm.asc(e.id)])).get();

  Future<int?> storedConsent() =>
      SharedPreferencesAsync().getInt('meal_ai_consent_version');

  group('a build without AI', () {
    testWidgets('has no "Foto machen" tile; the page itself says it is not '
        'there yet and sends nothing', (tester) async {
      final router = await openAddFood(tester, ai: false);

      expect(inAddFood('Barcode scannen'), findsOneWidget);
      expect(inAddFood('Manuell eingeben'), findsOneWidget);
      expect(inAddFood('Foto machen'), findsNothing);
      expect(find.byType(PhotoActionTile), findsNothing);

      // Only reachable by a direct link.
      unawaited(router.push(Routes.addFoodPhoto(today, breakfastId)));
      await tester.pumpAndSettle();
      expect(
        find.text('KI-Foto gibt es in dieser Version noch nicht.'),
        findsOneWidget,
      );
      expect(find.text('KI-Funktionen erlauben?'), findsNothing);
      expect(find.text('Foto aufnehmen'), findsNothing);

      await tester.tap(find.text('Lebensmittel suchen'));
      await tester.pumpAndSettle();
      expect(find.byType(AddFoodPage), findsOneWidget);
    });
  });

  testWidgets('with an AI: the big "Foto machen" tile on top, "Barcode '
      'scannen" and "Manuell eingeben" side by side below it', (tester) async {
    await openAddFood(tester, size: const Size(390, 844));
    // The top of the tile with this title.
    double top(String text) => tester
        .getTopLeft(
          find.ancestor(
            of: inAddFood(text),
            matching: find.byWidgetPredicate(
              (w) => w is PhotoActionTile || w is AddActionTile,
            ),
          ),
        )
        .dy;

    expect(find.byType(PhotoActionTile), findsOneWidget);
    expect(
      inAddFood('KI zählt die Kalorien auf deinem Teller'),
      findsOneWidget,
    );
    expect(top('Barcode scannen'), greaterThan(top('Foto machen')));
    expect(top('Manuell eingeben'), top('Barcode scannen'));
    expect(tester.takeException(), isNull);
  });

  group('around midnight', () {
    testWidgets('started before midnight, added after it (the camera sent '
        'the app to the background): "Heute" shows the day the entries were '
        'added to, with the meal on the ring', (tester) async {
      var now = DateTime(2026, 11, 14, 23, 55);
      final clock = Clock(() => now);
      await openAddFood(tester, mealId: dinnerId, consent: true, clock: clock);
      await openPhoto(tester);
      // The camera covers the app; meanwhile it turns midnight.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = DateTime(2026, 11, 15, 0, 5);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await takePhoto(tester);
      await tester.tap(find.text('Treffer prüfen'));
      await tester.pumpAndSettle();
      expect(await entries(), isEmpty);
      await tester.tap(find.text('Auswahl bestätigen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 Einträge hinzufügen'));
      await tester.pumpAndSettle();

      final added = await entries();
      expect(added, hasLength(3));
      final day = added.first.day;
      // "Heute" shows the day the entries are on, so they are visible.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FoodTrackerApp)),
      );
      expect(container.read(selectedDayProvider), day);
      // The meal card names the entries, the ring has the dinner.
      expect(find.textContaining('Spaghetti Bolognese'), findsWidgets);
      final ring = tester.widget<DayRing>(find.byType(DayRing));
      expect(ring.meals.map((m) => m.slot.id), [dinnerId]);
    });

    testWidgets('the app stays open over midnight: "+" afterwards adds to '
        'the new day', (tester) async {
      var now = DateTime(2026, 11, 14, 23, 59, 30);
      final clock = Clock(() => now);
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpFoodTrackerApp(tester, db: db, clock: clock);
      now = DateTime(2026, 11, 15, 0, 1);
      // Time passes with the app open (no resume).
      await tester.pump(const Duration(minutes: 2));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FoodTrackerApp)),
      );
      expect(container.read(todayProvider), '2026-11-15');
      expect(container.read(selectedDayProvider), '2026-11-15');
    });
  });

  group('consent', () {
    testWidgets('first the consent page: what is sent, to whom, what not, '
        'estimates, how to withdraw', (tester) async {
      await openAddFood(tester);
      await openPhoto(tester);

      expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
      expect(find.text('Was gesendet wird'), findsOneWidget);
      expect(
        find.text(
          'Nur, was die jeweilige Funktion braucht: das Foto (verkleinert, '
          'ohne Ortsdaten), den Suchbegriff oder deinen Rezeptwunsch '
          '(Mahlzeit, Kalorien, Eiweiß, dein Ziel und deine Notiz).',
        ),
        findsOneWidget,
      );
      expect(find.text('An wen'), findsOneWidget);
      expect(
        find.textContaining('Unser Server bei Cloudflare'),
        findsOneWidget,
      );
      expect(find.textContaining('Anthropic'), findsOneWidget);
      expect(find.textContaining('Claude'), findsOneWidget);
      expect(find.text('Was nicht gesendet wird'), findsOneWidget);
      expect(
        find.textContaining('keine vollständigen Tagebucheinträge'),
        findsOneWidget,
      );
      expect(find.text('Nur Schätzungen'), findsOneWidget);
      expect(find.textContaining('im Profil'), findsOneWidget);
      expect(find.text('Erlauben'), findsOneWidget);
      expect(find.text('Nicht jetzt'), findsOneWidget);
      // No way to take a photo before the decision.
      expect(find.text('Foto aufnehmen'), findsNothing);
    });

    testWidgets('"Nicht jetzt": back to the search, nothing picked or sent, '
        'nothing stored', (tester) async {
      await openAddFood(tester);
      await openPhoto(tester);

      await tester.tap(find.text('Nicht jetzt'));
      await tester.pumpAndSettle();

      expect(find.byType(MealPhotoPage), findsNothing);
      expect(find.byType(AddFoodPage), findsOneWidget);
      expect(picker.sources, isEmpty);
      expect(recognizer.calls, isEmpty);
      expect(await storedConsent(), isNull);

      // Next time the question comes again.
      await openPhoto(tester);
      expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
    });

    testWidgets('"Erlauben" stores the permission with its version and shows '
        'the photo buttons; next time no question', (tester) async {
      await openAddFood(tester);
      await openPhoto(tester);

      await tester.tap(find.text('Erlauben'));
      await tester.pumpAndSettle();

      expect(await storedConsent(), mealAiConsentVersion);
      expect(find.text('Fotografier dein Essen'), findsOneWidget);
      expect(find.text('Foto aufnehmen'), findsOneWidget);
      expect(find.text('Foto auswählen'), findsOneWidget);
      expect(
        find.text(
          'Gesendet wird nur das Foto – verkleinert und ohne Ortsdaten.',
        ),
        findsOneWidget,
      );
      // Allowing alone sends nothing.
      expect(recognizer.calls, isEmpty);

      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      await openPhoto(tester);
      expect(find.text('KI-Funktionen erlauben?'), findsNothing);
      expect(find.text('Foto aufnehmen'), findsOneWidget);
    });

    testWidgets('a permission for an older text counts as none', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpFoodTrackerApp(
        tester,
        db: db,
        intPreferences: const {'meal_ai_consent_version': 0},
        extraOverrides: photoOverrides(recognizer: recognizer, picker: picker),
      );
      final router = ProviderScope.containerOf(
        tester.element(find.byType(FoodTrackerApp)),
      ).read(routerProvider);
      unawaited(router.push(Routes.addFoodPhoto(today, breakfastId)));
      await tester.pumpAndSettle();

      expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
    });
  });

  group('photo and review', () {
    testWidgets('the whole flow: photo → suggestions matched to the lists → '
        'amount changed, a row removed → added to the chosen day and meal', (
      tester,
    ) async {
      final router = await openAddFood(
        tester,
        day: yesterday,
        mealId: dinnerId,
        consent: true,
      );
      await openPhoto(tester);
      expect(find.text('Für: Abendessen · Gestern, 13. Nov.'), findsOneWidget);
      await takePhoto(tester);

      // The picker's photo went to the AI, with the UI language.
      expect(picker.sources, [MealPhotoSource.camera]);
      expect(recognizer.calls, hasLength(1));
      expect(recognizer.calls.single.jpeg, picker.photo);
      expect(recognizer.calls.single.languageCode, 'de');

      expect(find.text('Vorschläge prüfen'), findsOneWidget);
      expect(
        find.text('Die KI schätzt – prüf die Mengen, bevor du hinzufügst.'),
        findsOneWidget,
      );
      expect(find.text('Für: Abendessen · Gestern, 13. Nov.'), findsOneWidget);
      expect(find.text('Heute noch 4 KI-Fotos übrig'), findsOneWidget);

      // Matched: simple list first, then the BLS.
      expect(
        find.text('Erkannt: Spaghetti Bolognese · Sicherheit mittel'),
        findsOneWidget,
      );
      expect(find.text('Spaghetti Bolognese'), findsOneWidget);
      expect(find.text('156 kcal · pro 100 g'), findsOneWidget);
      expect(
        find.text('Erkannt: Parmesan · Sicherheit niedrig'),
        findsOneWidget,
      );
      expect(find.text('Parmesan mind. 30 % Fett i. Tr.'), findsOneWidget);
      expect(find.text('Erkannt: Wasser · Sicherheit hoch'), findsOneWidget);
      expect(find.text('0 kcal · pro 100 ml'), findsOneWidget);

      // Amounts prefilled with the estimate, the range below (g or ml).
      final spaghetti = amountField('KI-Schätzung: 300–400 g');
      expect(tester.widget<TextField>(spaghetti).controller!.text, '350');
      expect(find.text('KI-Schätzung: 5–20 g'), findsOneWidget);
      expect(find.text('KI-Schätzung: 200–300 ml'), findsOneWidget);
      expect(find.text('546 kcal'), findsOneWidget); // 350 g × 156 / 100
      expect(find.text('Treffer prüfen'), findsOneWidget);
      await tester.tap(find.text('Auswahl bestätigen'));
      await tester.pumpAndSettle();
      expect(find.text('3 Einträge hinzufügen'), findsOneWidget);

      // Change the amount (German comma), remove the water.
      await tester.enterText(spaghetti, '420,5');
      await tester.pump();
      expect(find.text('656 kcal'), findsOneWidget);
      await tester.tap(find.byTooltip('Wasser entfernen'));
      await tester.pumpAndSettle();
      expect(find.text('Erkannt: Wasser · Sicherheit hoch'), findsNothing);
      // 420,5 g spaghetti + 10 g parmesan = 656 + 39 kcal.
      expect(find.text('Zusammen: 695 kcal'), findsOneWidget);

      await tester.tap(find.text('2 Einträge hinzufügen'));
      await tester.pumpAndSettle();

      // Back on "Heute" (the photo page and the add-food page closed).
      expect(router.state.uri.toString(), Routes.today);
      expect(
        find.text('2 Einträge zum Abendessen hinzugefügt'),
        findsOneWidget,
      );
      final added = await entries();
      expect(added.map((e) => (e.name, e.amount, e.day, e.mealSlotId)), [
        ('Spaghetti Bolognese', 420.5, yesterday, dinnerId),
        ('Parmesan mind. 30 % Fett i. Tr.', 10.0, yesterday, dinnerId),
      ]);
      expect(added.first.kcal, 156);
      // Stored like when opened from the search.
      final foods = await db.select(db.foods).get();
      expect(foods.map((f) => (f.source, f.externalId)), [
        (FoodSource.simpleBls, 'spaghetti-bolognese'),
        (FoodSource.bls, 'M306400'),
      ]);
      expect(foods.every((f) => f.lastUsedAt != null), isTrue);
      await tester.tap(find.text('Rückgängig'));
      await tester.pumpAndSettle();
      expect(await entries(), isEmpty);
      expect(
        (await db.select(db.foods).get()).every((f) => f.lastUsedAt == null),
        isTrue,
      );
    });

    testWidgets('a suggestion without a match: nothing can be added until a '
        'food is chosen in the search sheet', (tester) async {
      recognizer.result = const MealRecognition(
        items: [
          RecognizedFood(
            name: 'Gemischter Salat',
            grams: 150,
            minGrams: 100,
            maxGrams: 200,
          ),
        ],
      );
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      expect(find.text('Kein passendes Lebensmittel gefunden'), findsOneWidget);
      expect(
        find.text(
          'Wähl für jede Zeile ein Lebensmittel und eine gültige Menge – oder '
          'entferne die Zeile.',
        ),
        findsOneWidget,
      );
      CtaButton cta() => tester.widget<CtaButton>(find.byType(CtaButton));
      expect(cta().label, 'Treffer prüfen');
      expect(find.text('Lebensmittel wählen'), findsOneWidget);
      await tester.tap(find.text('Treffer prüfen'));
      await tester.pumpAndSettle();
      // The sheet searches for the AI's name first.
      final sheetField = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(sheetField).controller!.text,
        'Gemischter Salat',
      );
      await tester.enterText(sheetField, 'skyr');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skyr natur'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Skyr natur'), findsOneWidget);
      expect(find.text('Anderes Lebensmittel wählen'), findsOneWidget);
      expect(cta().onPressed, isNotNull);

      await tester.tap(find.byType(CtaButton));
      await tester.pumpAndSettle();
      final added = (await entries()).single;
      expect((added.name, added.amount), ('Skyr natur', 150.0));
    });

    testWidgets('a dish no list knows: logged with the AI estimate, marked '
        '"KI-Schätzung"', (tester) async {
      recognizer.result = const MealRecognition(
        items: [
          RecognizedFood(
            name: 'Chicken-Burger',
            grams: 220,
            minGrams: 180,
            maxGrams: 260,
            kind: RecognizedKind.dish,
            per100: Nutrients(
              kcal: 245,
              protein: 13,
              carbs: 22,
              sugars: 4,
              fat: 11,
              salt: 1.1,
            ),
          ),
          RecognizedFood(
            name: 'Wasser',
            grams: 300,
            minGrams: 250,
            maxGrams: 350,
            isLiquid: true,
            per100: Nutrients(kcal: 0),
          ),
        ],
      );
      await openAddFood(tester, mealId: dinnerId, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      expect(
        find.text('Erkannt: Chicken-Burger · Sicherheit mittel'),
        findsOneWidget,
      );
      expect(find.text('Chicken-Burger'), findsOneWidget);
      // Exactly one row is an estimate: the water comes from the list.
      expect(find.text('KI-Schätzung'), findsOneWidget);
      expect(find.text('245 kcal · pro 100 g'), findsOneWidget);
      expect(find.text('539 kcal'), findsOneWidget); // 220 g × 245 / 100
      // It already is the estimate, so no button to switch to it.
      expect(find.text('KI-Schätzung verwenden'), findsNothing);
      expect(find.text('Anderes Lebensmittel wählen'), findsNWidgets(2));

      await tester.tap(find.text('2 Einträge hinzufügen'));
      await tester.pumpAndSettle();

      final added = await entries();
      expect(added.map((e) => (e.name, e.amount, e.kcal)), [
        ('Chicken-Burger', 220.0, 245.0),
        ('Wasser', 300.0, 0.0),
      ]);
      expect(added.first.saturatedFat, isNull); // not estimated: unknown
      final burger = (await db.select(db.foods).get()).firstWhere(
        (f) => f.name == 'Chicken-Burger',
      );
      expect(burger.source, FoodSource.aiEstimate);
      expect(burger.externalId, 'chicken-burger');
      expect(burger.protein, 13);
    });

    testWidgets('switching from grams to ml and back requires new amounts', (
      tester,
    ) async {
      recognizer.result = const MealRecognition(
        items: [
          RecognizedFood(
            name: 'Spaghetti Bolognese',
            grams: 400,
            minGrams: 350,
            maxGrams: 450,
            kind: RecognizedKind.dish,
            per100: Nutrients(kcal: 180, protein: 8),
          ),
        ],
      );
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);
      await tester.tap(find.text('Anderes Lebensmittel wählen'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        'wasser',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wasser'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      void expectEmpty() {
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(
          tester.widget<CtaButton>(find.byType(CtaButton)).onPressed,
          isNull,
        );
      }

      expectEmpty();
      await tester.enterText(field, '275');
      await tester.pumpAndSettle();
      await tester.tap(find.text('KI-Schätzung verwenden'));
      await tester.pumpAndSettle();
      expectEmpty();
      expect(await entries(), isEmpty);
      await tester.enterText(field, '310');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CtaButton));
      await tester.pumpAndSettle();
      final added = (await entries()).single;
      expect((added.amount, added.isLiquid, added.kcal), (310.0, false, 180.0));
    });

    testWidgets('a list match can be swapped for the AI estimate', (
      tester,
    ) async {
      recognizer.result = const MealRecognition(
        items: [
          RecognizedFood(
            name: 'Spaghetti Bolognese',
            grams: 400,
            minGrams: 350,
            maxGrams: 450,
            kind: RecognizedKind.dish,
            per100: Nutrients(kcal: 180, protein: 8),
          ),
        ],
      );
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      // Checked values from the simple list come first.
      expect(find.text('156 kcal · pro 100 g'), findsOneWidget);
      expect(find.text('KI-Schätzung'), findsNothing);
      await tester.tap(find.text('KI-Schätzung verwenden'));
      await tester.pumpAndSettle();

      expect(find.text('KI-Schätzung'), findsOneWidget);
      expect(find.text('180 kcal · pro 100 g'), findsOneWidget);
      expect(find.text('KI-Schätzung verwenden'), findsNothing);
      await tester.tap(find.byType(CtaButton));
      await tester.pumpAndSettle();
      final added = (await entries()).single;
      expect((added.name, added.kcal), ('Spaghetti Bolognese', 180.0));
      expect(
        (await db.select(db.foods).get()).single.source,
        FoodSource.aiEstimate,
      );
    });

    testWidgets('"Lebensmittel hinzufügen" adds a row with the food\'s '
        'portion; an invalid amount blocks the button', (tester) async {
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      await tester.tap(find.text('Lebensmittel hinzufügen'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        'skyr',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skyr natur'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Auswahl bestätigen'));
      await tester.pumpAndSettle();
      expect(find.text('4 Einträge hinzufügen'), findsOneWidget);
      // The new row starts with the food's portion (150 g).
      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.last.controller!.text, '150');

      await tester.enterText(find.byType(TextField).last, '0');
      await tester.pump();
      expect(
        tester.widget<CtaButton>(find.byType(CtaButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField).last, '200');
      await tester.pump();
      expect(
        tester.widget<CtaButton>(find.byType(CtaButton)).onPressed,
        isNotNull,
      );

      await tester.tap(find.byType(CtaButton));
      await tester.pumpAndSettle();
      expect((await entries()).map((e) => (e.name, e.amount)), [
        ('Spaghetti Bolognese', 350.0),
        ('Parmesan mind. 30 % Fett i. Tr.', 10.0),
        ('Wasser', 250.0),
        ('Skyr natur', 200.0),
      ]);
    });

    testWidgets('labels pop up on the foods the AI placed, each with a '
        'tick, then a success vibration', (tester) async {
      recognizer = FakeMealRecognizer(
        result: const MealRecognition(
          items: [
            RecognizedFood(
              name: 'Spaghetti Bolognese',
              grams: 350,
              minGrams: 300,
              maxGrams: 400,
              position: Offset(0.4, 0.5),
            ),
            RecognizedFood(
              name: 'Wasser',
              grams: 250,
              minGrams: 200,
              maxGrams: 300,
              isLiquid: true,
              position: Offset(0.8, 0.2),
            ),
            // No place on the photo: no label, still a row.
            RecognizedFood(
              name: 'Parmesan',
              grams: 10,
              minGrams: 5,
              maxGrams: 20,
            ),
          ],
        ),
      );
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      final haptics = recordHaptics(tester);
      await takePhoto(tester);

      expect(find.byType(FoodLabel), findsNWidgets(2));
      // Name and kcal of the matched food at the amount (or the amount).
      final labels = tester
          .widgetList<FoodLabel>(find.byType(FoodLabel))
          .map((label) => (label.name, label.kcal))
          .toList();
      expect(labels.map((l) => l.$1), ['Spaghetti Bolognese', 'Wasser']);
      expect(labels.every((l) => l.$2.isNotEmpty), isTrue);
      expect(haptics, [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.successNotification',
      ]);
    });

    // Ten foods on one table (two baskets, a burger, drinks, sauces): every
    // name stays on the photo and right at its own food – no numbers, no
    // lines – and none covers another.
    for (final (device, size) in [
      ('iPhone', const Size(393, 852)),
      ('tablet, photo cut at the top', const Size(800, 1200)),
    ]) {
      testWidgets('a full table keeps every name at its food ($device)', (
        tester,
      ) async {
        const foods = [
          ('Zitronenlimonade', Offset(0.06, 0.055)),
          ('Cola', Offset(0.10, 0.232)),
          ('Soße im Becher', Offset(0.90, 0.214)),
          ('Hähnchenstücke, paniert', Offset(0.42, 0.286)),
          ('Pommes frites', Offset(0.60, 0.286)),
          ('Dip-Soße', Offset(0.53, 0.50)),
          ('Pommes frites', Offset(0.45, 0.714)),
          ('Spiralpommes', Offset(0.26, 0.856)),
          ('Hähnchenstreifen, paniert', Offset(0.10, 0.785)),
          ('Chicken Burger', Offset(0.83, 0.768)),
        ];
        recognizer = FakeMealRecognizer(
          result: MealRecognition(
            items: [
              for (final (name, position) in foods)
                RecognizedFood(
                  name: name,
                  grams: 100,
                  minGrams: 80,
                  maxGrams: 120,
                  position: position,
                ),
            ],
          ),
        );
        // The real font: the test font is far wider.
        final jakarta = FontLoader('Plus Jakarta Sans');
        for (final weight in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
          jakarta.addFont(
            rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'),
          );
        }
        await tester.runAsync<void>(jakarta.load);
        await openAddFood(tester, consent: true);
        await openPhoto(tester);
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpAndSettle();
        await takePhoto(tester);

        final labels = tester
            .widgetList<FoodLabel>(find.byType(FoodLabel))
            .toList();
        expect(labels, hasLength(foods.length));
        final photo = Offset.zero & tester.getSize(find.byType(ScanPhoto));
        double distance(Rect pill, Offset dot) =>
            (Offset(
                      dot.dx.clamp(pill.left, pill.right),
                      dot.dy.clamp(pill.top, pill.bottom),
                    ) -
                    dot)
                .distance;
        for (final (i, label) in labels.indexed) {
          final pill = label.pill;
          expect(pill, isNotNull, reason: foods[i].$1);
          expect(photo.contains(pill!.topLeft), isTrue, reason: '$pill');
          expect(photo.contains(pill.bottomRight), isTrue, reason: '$pill');
          // Right at the food – and no other food is nearer to the name.
          expect(distance(pill, label.at), lessThan(17), reason: foods[i].$1);
          for (final other in labels.skip(i + 1)) {
            expect(pill.overlaps(other.pill!), isFalse, reason: foods[i].$1);
          }
          for (final other in labels.where((other) => other != label)) {
            expect(
              distance(pill, other.at),
              greaterThanOrEqualTo(distance(pill, label.at) - 0.1),
              reason: '${foods[i].$1} looks like the name of ${other.name}',
            );
          }
        }
      });
    }

    testWidgets('without places on the photo: no labels, success at once', (
      tester,
    ) async {
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      final haptics = recordHaptics(tester);
      await takePhoto(tester);

      expect(find.byType(FoodLabel), findsNothing);
      expect(haptics, ['HapticFeedbackType.successNotification']);
    });

    testWidgets('removing every row: nothing to add', (tester) async {
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      for (final name in [
        'Spaghetti Bolognese',
        'Parmesan mind. 30 % Fett i. Tr.',
        'Wasser',
      ]) {
        await tester.tap(find.byTooltip('$name entfernen'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Nichts hinzuzufügen'), findsOneWidget);
      expect(
        tester.widget<CtaButton>(find.byType(CtaButton)).onPressed,
        isNull,
      );
      expect(await entries(), isEmpty);
    });

    testWidgets('a photo from the library works the same way', (tester) async {
      await openAddFood(tester, consent: true);
      await openPhoto(tester);

      await tester.tap(find.text('Foto auswählen'));
      await tester.pumpAndSettle();

      expect(picker.sources, [MealPhotoSource.gallery]);
      expect(find.text('Vorschläge prüfen'), findsOneWidget);
    });

    testWidgets('closing the picker without a photo: nothing is sent', (
      tester,
    ) async {
      picker.cancel = true;
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      expect(recognizer.calls, isEmpty);
      expect(find.text('Foto aufnehmen'), findsOneWidget);
    });

    testWidgets('going back while the AI works: the late answer is ignored', (
      tester,
    ) async {
      recognizer = FakeMealRecognizer(result: exampleRecognition, hold: true);
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await tester.tap(find.text('Foto aufnehmen'));
      // Not pumpAndSettle: the scan runs until the answer comes.
      await tester.pump();
      await tester.pump();
      // The photo with the scan, the first step below it; screen readers
      // hear what the AI does.
      expect(find.byType(ScanPhoto), findsOneWidget);
      expect(find.text('Erkenne Lebensmittel …'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Die KI schaut sich dein Foto an …'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      recognizer.release();
      await tester.pumpAndSettle();

      expect(find.byType(AddFoodPage), findsOneWidget);
      expect(find.byType(MealPhotoPage), findsNothing);
      expect(tester.takeException(), isNull);
      expect(await entries(), isEmpty);
    });
  });

  group('failures', () {
    Future<void> failWith(WidgetTester tester, MealPhotoFailure failure) async {
      recognizer.failure = failure;
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);
    }

    testWidgets('daily limit: the message, no retry, back to the search', (
      tester,
    ) async {
      await failWith(tester, const DailyPhotoLimitReached());

      expect(
        find.text(
          "Du hast heute schon 5 Fotos auswerten lassen. Morgen geht's weiter.",
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
      expect(find.text('Anderes Foto'), findsNothing);

      await tester.tap(find.text('Lebensmittel suchen'));
      await tester.pumpAndSettle();
      expect(find.byType(AddFoodPage), findsOneWidget);
    });

    testWidgets('free AI actions used up: „Mealtrack AI Pro holen“ opens the '
        'paywall', (tester) async {
      await failWith(tester, const MealAiProRequired());
      expect(
        find.text(
          "Deine Gratis-KI-Aktionen sind aufgebraucht. Mit Mealtrack AI Pro geht's "
          'weiter.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
      expect(find.text('Anderes Foto'), findsNothing);
      await tester.tap(find.text('Mealtrack AI Pro holen'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    testWidgets('monthly budget used up', (tester) async {
      await failWith(tester, const MonthlyBudgetExhausted());

      expect(
        find.text('KI-Foto ist diesen Monat nicht mehr verfügbar.'),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
    });

    testWidgets('offline: "Nochmal versuchen" sends the same photo again', (
      tester,
    ) async {
      await failWith(tester, const MealAiOffline());
      expect(
        find.text('Du bist offline. Für KI-Foto brauchst du Internet.'),
        findsOneWidget,
      );

      recognizer.failure = null;
      await tester.tap(find.text('Nochmal versuchen'));
      await tester.pumpAndSettle();

      expect(recognizer.calls, hasLength(2));
      expect(recognizer.calls.last.jpeg, recognizer.calls.first.jpeg);
      expect(picker.sources, hasLength(1)); // no new photo needed
      expect(find.text('Vorschläge prüfen'), findsOneWidget);
    });

    testWidgets('timeout and server error can be retried, too', (tester) async {
      await failWith(tester, const MealAiTimeout());
      expect(
        find.text(
          'Die Auswertung hat zu lange gedauert. Versuch es gleich noch mal.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsOneWidget);

      recognizer.failure = const MealAiServerError();
      await tester.tap(find.text('Nochmal versuchen'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Bei der Auswertung ist etwas schiefgelaufen. Versuch es später noch '
          'mal.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('no food on the photo (also an empty answer): "Anderes Foto"', (
      tester,
    ) async {
      recognizer.result = const MealRecognition(items: []);
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      expect(
        find.text(
          'Auf diesem Foto haben wir kein Essen erkannt. Versuch es mit einem '
          'anderen Foto.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);

      await tester.tap(find.text('Anderes Foto'));
      await tester.pumpAndSettle();
      expect(find.text('Foto aufnehmen'), findsOneWidget);
    });

    testWidgets('unreadable photo and camera not allowed: friendly hints; '
        'nothing is sent', (tester) async {
      picker.failure = const PhotoAccessDenied(camera: true);
      await openAddFood(tester, consent: true);
      await openPhoto(tester);
      await takePhoto(tester);

      expect(
        find.text(
          'Die App darf die Kamera nicht benutzen. Du kannst das in den '
          'Einstellungen deines Telefons erlauben.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);

      picker.failure = const UnreadablePhoto();
      await tester.tap(find.text('Anderes Foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Foto auswählen'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Dieses Foto können wir nicht lesen. Nimm bitte ein anderes.',
        ),
        findsOneWidget,
      );
      expect(recognizer.calls, isEmpty);
    });
  });

  testWidgets('the test AI (MEAL_AI=demo) is labelled "Test-KI" everywhere', (
    tester,
  ) async {
    await openAddFood(
      tester,
      ai: false,
      consent: true,
      overrides: [
        mealAiModeProvider.overrideWithValue(MealAiMode.demo),
        mealPhotoPickerProvider.overrideWithValue(picker),
      ],
    );
    await openPhoto(tester);

    expect(find.text('Test-KI'), findsOneWidget);
    expect(
      find.text(
        'Test-KI: Es wird nichts gesendet. Sie schaut dein Foto nicht an und '
        'zeigt immer dasselbe Beispiel.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Foto aufnehmen'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Erkenne Lebensmittel …'), findsOneWidget);
    expect(find.text('Test-KI'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.text('Vorschläge prüfen'), findsOneWidget);
    // Plainly, at the top: the test AI does not look at the photo (the
    // owner's burger photo got "Spaghetti" and the small pill was missed).
    expect(
      find.text(
        'Test-KI: Sie schaut dein Foto nicht an und zeigt immer dasselbe '
        'Beispiel.',
      ),
      findsOneWidget,
    );
    expect(find.text('Spaghetti Bolognese'), findsOneWidget);
    expect(find.text('Parmesan mind. 30 % Fett i. Tr.'), findsOneWidget);
    expect(find.text('Wasser'), findsOneWidget);
    // The example dish no list knows: logged with the AI's estimate.
    expect(find.text('Bruschetta'), findsOneWidget);
    expect(find.text('KI-Schätzung'), findsOneWidget);
    expect(find.text('190 kcal · pro 100 g'), findsOneWidget);
    expect(find.text('Treffer prüfen'), findsOneWidget);
    expect(
      tester.widget<CtaButton>(find.byType(CtaButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('English: the test AI says it does not look at the photo', (
    tester,
  ) async {
    await openAddFood(
      tester,
      ai: false,
      consent: true,
      locale: const Locale('en'),
      overrides: [
        mealAiModeProvider.overrideWithValue(MealAiMode.demo),
        mealPhotoPickerProvider.overrideWithValue(picker),
      ],
    );
    await tester.tap(inAddFood('Take a photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take photo'));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Test AI: it does not look at your photo and always shows the same '
        'example.',
      ),
      findsOneWidget,
    );
    expect(find.text('AI estimate'), findsNWidgets(2));
  });

  testWidgets('phone size at text scale 2.0: consent, photo buttons and '
      'review fit', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openAddFood(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      inAddFood('Foto machen'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(AddFoodPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await openPhoto(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Erlauben'), findsOneWidget);

    await tester.tap(find.text('Erlauben'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await takePhoto(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Vorschläge prüfen'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Lebensmittel hinzufügen'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(PhotoReview),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('English texts', (tester) async {
    recognizer.result = const MealRecognition(
      items: [
        RecognizedFood(
          name: 'Spaghetti bolognese',
          grams: 350,
          minGrams: 300,
          maxGrams: 400,
        ),
      ],
    );
    await openAddFood(tester, locale: const Locale('en'));
    await tester.tap(inAddFood('Take a photo'));
    await tester.pumpAndSettle();

    expect(find.text('Allow AI features?'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();

    expect(find.text('Take a photo of your meal'), findsOneWidget);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();

    expect(recognizer.calls.single.languageCode, 'en');
    expect(find.text('Check the suggestions'), findsOneWidget);
    expect(
      find.text('The AI estimates – check the amounts before you add them.'),
      findsOneWidget,
    );
    expect(
      find.text('Recognised: Spaghetti bolognese · confidence medium'),
      findsOneWidget,
    );
    expect(find.text('AI estimate: 300–400 g'), findsOneWidget);
    await tester.tap(find.text('Add 1 entry'));
    await tester.pumpAndSettle();
    expect(find.text('1 entry added to Breakfast'), findsOneWidget);
  });
}
