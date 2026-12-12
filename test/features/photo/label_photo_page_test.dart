import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/add_food_page.dart';
import 'package:food_tracker/features/diary/widgets/add_actions.dart';
import 'package:food_tracker/features/photo/label_photo_page.dart';
import 'package:food_tracker/features/photo/label_reader.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/products/food_form_page.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/router.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/photo_helpers.dart';
import '../../helpers/pump_app.dart';

const today = '2026-11-14';

void main() {
  late AppDatabase db;
  late FakeLabelReader reader;
  late FakeMealPhotoPicker picker;
  late int breakfastId;

  setUp(() async {
    db = newTestDatabase();
    reader = FakeLabelReader();
    picker = FakeMealPhotoPicker();
    breakfastId = (await (db.select(
      db.mealSlots,
    )..where((s) => s.builtIn.equals('breakfast'))).getSingle()).id;
  });

  tearDown(() => db.close());

  /// Starts the app and opens the add-food page for breakfast. With [ai]
  /// the build has an AI (KI-Foto and the label reader are fakes; [label]
  /// replaces [reader]).
  Future<GoRouter> openAddFood(
    WidgetTester tester, {
    bool ai = true,
    bool consent = true,
    Locale locale = const Locale('de'),
    Size size = const Size(800, 2400),
    LabelReader? label,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      intPreferences: consent ? photoConsentGiven : const {},
      extraOverrides: [
        if (ai) ...[
          ...photoOverrides(
            recognizer: FakeMealRecognizer(result: exampleRecognition),
            picker: picker,
          ),
          labelReaderProvider.overrideWithValue(label ?? reader),
        ],
        ...overrides,
      ],
    );
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
    unawaited(router.push(Routes.addFood(today, breakfastId)));
    await tester.pumpAndSettle();
    return router;
  }

  Finder inAddFood(String text) =>
      find.descendant(of: find.byType(AddFoodPage), matching: find.text(text));

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  String textOf(WidgetTester tester, String label) => tester
      .widget<TextField>(
        find.descendant(of: field(label), matching: find.byType(TextField)),
      )
      .controller!
      .text;

  /// Opens "Foto vom Etikett" and takes a photo.
  Future<void> readLabel(WidgetTester tester) async {
    await tester.tap(inAddFood('Foto vom Etikett'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Foto aufnehmen'));
    await tester.pumpAndSettle();
  }

  group('add-food page', () {
    testWidgets('with an AI: "Barcode scannen" and "Foto vom Etikett" side by '
        'side, "Manuell eingeben" as a row below', (tester) async {
      await openAddFood(tester, size: const Size(390, 844));
      Rect rectOf(String title) => tester.getRect(
        find.ancestor(
          of: inAddFood(title),
          matching: find.byType(AddActionTile),
        ),
      );

      final scan = rectOf('Barcode scannen');
      final label = rectOf('Foto vom Etikett');
      final manual = rectOf('Manuell eingeben');
      expect(label.top, scan.top);
      expect(label.left, greaterThan(scan.right));
      expect(manual.top, greaterThan(scan.bottom));
      expect(manual.width, closeTo(label.right - scan.left, 1));
      expect(inAddFood('Nährwerttabelle der Packung'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without an AI there is no label tile', (tester) async {
      await openAddFood(tester, ai: false);
      expect(inAddFood('Foto vom Etikett'), findsNothing);
      expect(inAddFood('Barcode scannen'), findsOneWidget);
      expect(inAddFood('Manuell eingeben'), findsOneWidget);
    });
  });

  testWidgets('the AI reads the label; the form opens filled in, and after '
      'saving and "Hinzufügen" the user is back on Today', (tester) async {
    final router = await openAddFood(tester);
    await readLabel(tester);

    expect(reader.calls.single.languageCode, 'de');
    expect(picker.sources, hasLength(1));
    expect(find.byType(FoodFormPage), findsOneWidget);
    expect(find.byType(LabelPhotoPage), findsNothing);
    expect(
      find.text(
        'Von der KI vom Etikett gelesen. Vergleich die Werte mit der '
        'Packung, bevor du speicherst.',
      ),
      findsOneWidget,
    );
    expect(textOf(tester, 'Name *'), 'Schoko-Hafer-Riegel');
    expect(textOf(tester, 'Marke (optional)'), 'Beispielmarke');
    expect(textOf(tester, 'Energie *'), '432');
    expect(textOf(tester, 'Fett'), '17');
    expect(textOf(tester, 'Salz'), '0,43');
    // Not printed on the label: empty, never 0.
    expect(textOf(tester, 'Ballaststoffe'), '');
    expect(textOf(tester, 'Menge einer Portion'), '25');
    expect(textOf(tester, 'Bezeichnung der Portion'), '1 Riegel');

    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    final food = (await db.select(db.foods).get()).single;
    expect(food.source, FoodSource.user);
    expect(food.kcal, 432);
    expect(food.fibre, isNull);
    expect(food.servingSize, 25);
    expect(
      router.state.uri.toString(),
      Routes.food(food.id, day: today, mealId: breakfastId),
    );

    await tester.tap(find.byType(CtaButton));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), Routes.today);
    expect((await db.select(db.diaryEntries).get()).single.foodId, food.id);
  });

  testWidgets('a label without a name: the field stays empty and saving asks '
      'for one', (tester) async {
    reader.result = LabelReading(per100: exampleLabel.per100);
    await openAddFood(tester);
    await readLabel(tester);

    expect(textOf(tester, 'Name *'), '');
    expect(textOf(tester, 'Energie *'), '432');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Bitte gib einen Namen ein.'), findsOneWidget);
    expect(await db.select(db.foods).get(), isEmpty);
  });

  testWidgets('without permission the consent comes first; nothing is sent', (
    tester,
  ) async {
    await openAddFood(tester, consent: false);
    await tester.tap(inAddFood('Foto vom Etikett'));
    await tester.pumpAndSettle();

    expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
    expect(reader.calls, isEmpty);
    await tester.tap(find.text('Erlauben'));
    await tester.pumpAndSettle();
    expect(find.text('Fotografier die Nährwerttabelle'), findsOneWidget);
    expect(reader.calls, isEmpty);
  });

  group('failures', () {
    testWidgets('no table on the photo: its own hint, "Anderes Foto" and '
        '"Selbst eingeben" (the empty form)', (tester) async {
      reader.failure = const NoFoodOnPhoto();
      final router = await openAddFood(tester);
      await readLabel(tester);

      expect(
        find.text(
          'Auf diesem Foto haben wir keine Nährwerttabelle erkannt. '
          'Fotografier die Tabelle gerade, scharf und ganz.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nochmal versuchen'), findsNothing);
      await tester.tap(find.text('Anderes Foto'));
      await tester.pumpAndSettle();
      expect(find.text('Fotografier die Nährwerttabelle'), findsOneWidget);

      await tester.tap(find.text('Foto aufnehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selbst eingeben'));
      await tester.pumpAndSettle();
      expect(
        router.state.uri.toString(),
        Routes.newFood(day: today, mealId: breakfastId),
      );
      expect(textOf(tester, 'Name *'), '');
      expect(textOf(tester, 'Energie *'), '');
      expect(find.textContaining('Von der KI'), findsNothing);
    });

    testWidgets('offline: "Nochmal versuchen" sends the same photo again', (
      tester,
    ) async {
      reader.failure = const MealAiOffline();
      await openAddFood(tester);
      await readLabel(tester);

      expect(
        find.text('Du bist offline. Für KI-Foto brauchst du Internet.'),
        findsOneWidget,
      );
      reader.failure = null;
      await tester.tap(find.text('Nochmal versuchen'));
      await tester.pumpAndSettle();
      expect(reader.calls, hasLength(2));
      expect(reader.calls.last.jpeg, reader.calls.first.jpeg);
      expect(find.byType(FoodFormPage), findsOneWidget);
    });

    testWidgets('the daily limit is the one of KI-Foto', (tester) async {
      reader.failure = const DailyPhotoLimitReached(limit: 5);
      await openAddFood(tester);
      await readLabel(tester);

      expect(
        find.text(
          "Du hast heute schon 5 Fotos auswerten lassen. Morgen geht's weiter.",
        ),
        findsOneWidget,
      );
      expect(find.text('Anderes Foto'), findsNothing);
      expect(find.text('Selbst eingeben'), findsOneWidget);
    });
  });

  testWidgets('a direct link in a build without AI says so', (tester) async {
    final router = await openAddFood(tester, ai: false);
    unawaited(router.push(Routes.addFoodLabel(today, breakfastId)));
    await tester.pumpAndSettle();

    expect(
      find.text('Foto vom Etikett gibt es in dieser Version noch nicht.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Selbst eingeben'));
    await tester.pumpAndSettle();
    expect(find.byType(FoodFormPage), findsOneWidget);
  });

  testWidgets('the test AI is labelled "Test-KI" and fills in its example', (
    tester,
  ) async {
    await openAddFood(
      tester,
      label: const DemoLabelReader(delay: Duration(milliseconds: 100)),
    );
    await tester.tap(inAddFood('Foto vom Etikett'));
    await tester.pumpAndSettle();
    expect(find.text('Test-KI'), findsOneWidget);
    expect(find.textContaining('Beispiel-Etikett'), findsOneWidget);

    await tester.tap(find.text('Foto aufnehmen'));
    await tester.pump();
    expect(find.text('Die KI liest das Etikett …'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'Name *'), 'Schoko-Hafer-Riegel');
  });

  testWidgets('English texts', (tester) async {
    await openAddFood(tester, locale: const Locale('en'));
    await tester.tap(inAddFood('Photo of the label'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo of the nutrition table'), findsOneWidget);

    reader.failure = const NoFoodOnPhoto();
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(reader.calls.single.languageCode, 'en');
    expect(find.textContaining('We found no nutrition table'), findsOneWidget);
    expect(find.text('Enter it yourself'), findsOneWidget);
  });

  group('parseLabelResponse', () {
    List<int> json(Object value) => utf8.encode(jsonEncode(value));

    test('reads the values; null stays unknown', () {
      final reading = parseLabelResponse(
        200,
        json({
          'label': {
            'name': ' Riegel ',
            'brand': '',
            'is_liquid': false,
            'per_100': {
              'kcal': 432,
              'fat': 17,
              'saturated_fat': null,
              'carbs': 58,
              'sugar': 27,
              'fibre': null,
              'protein': 7.9,
              'salt': 0.43,
            },
            'portion_grams': 25,
            'portion_name': '1 Riegel',
          },
          'remaining_today': 2,
        }),
      );
      expect(reading.name, 'Riegel');
      expect(reading.per100.kcal, 432);
      expect(reading.per100.saturatedFat, isNull);
      expect(reading.per100.fibre, isNull);
      expect(reading.per100.sugars, 27);
      expect(reading.portionGrams, 25);
      expect(reading.portionName, '1 Riegel');
      expect(reading.remainingToday, 2);
    });

    test('without kcal: no table; broken answers: a server error', () {
      expect(
        () => parseLabelResponse(
          200,
          json({
            'label': {
              'per_100': {'kcal': null},
            },
          }),
        ),
        throwsA(isA<NoFoodOnPhoto>()),
      );
      expect(
        () => parseLabelResponse(200, json({'items': <Object>[]})),
        throwsA(isA<MealAiServerError>()),
      );
      expect(
        () => parseLabelResponse(200, utf8.encode('<html>')),
        throwsA(isA<MealAiServerError>()),
      );
    });

    test('errors are those of KI-Foto', () {
      expect(
        () => parseLabelResponse(
          422,
          json({
            'error': {'code': 'not_food', 'message': 'x'},
          }),
        ),
        throwsA(isA<NoFoodOnPhoto>()),
      );
      expect(
        () => parseLabelResponse(
          429,
          json({
            'error': {'code': 'daily_limit', 'message': 'x', 'limit': 5},
          }),
        ),
        throwsA(
          isA<DailyPhotoLimitReached>().having((f) => f.limit, 'limit', 5),
        ),
      );
    });
  });

  test('the label reader follows the AI of the build', () {
    final off = ProviderContainer(
      overrides: [mealAiModeProvider.overrideWithValue(MealAiMode.off)],
    );
    addTearDown(off.dispose);
    expect(off.read(labelReaderProvider).isAvailable, isFalse);

    final demo = ProviderContainer(
      overrides: [mealAiModeProvider.overrideWithValue(MealAiMode.demo)],
    );
    addTearDown(demo.dispose);
    expect(demo.read(labelReaderProvider).isDemo, isTrue);
  });
}
