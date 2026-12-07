import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);

  group('which AI the build uses', () {
    test('only exactly MEAL_AI=demo turns the test AI on', () {
      expect(mealAiModeFrom('demo'), MealAiMode.demo);
      expect(mealAiModeFrom(''), MealAiMode.off); // no define at all
      expect(mealAiModeFrom('Demo'), MealAiMode.off);
      expect(mealAiModeFrom(' demo'), MealAiMode.off);
      expect(mealAiModeFrom('true'), MealAiMode.off);
      // MEAL_AI=server: see server_meal_recognizer_test.dart.
    });

    test('a normal build (no define) has no AI: nothing to show, nothing '
        'sent', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(mealAiModeProvider), MealAiMode.off);
      final recognizer = container.read(mealRecognizerProvider);
      expect(recognizer, isA<NotConfiguredMealRecognizer>());
      expect(recognizer.isAvailable, isFalse);
      await expectLater(
        recognizer.recognize(photo, languageCode: 'de'),
        throwsA(isA<MealAiNotConfigured>()),
      );
    });

    test('the demo mode uses the test AI, labelled as such', () {
      final container = ProviderContainer(
        overrides: [mealAiModeProvider.overrideWithValue(MealAiMode.demo)],
      );
      addTearDown(container.dispose);

      final recognizer = container.read(mealRecognizerProvider);
      expect(recognizer, isA<DemoMealRecognizer>());
      expect(recognizer.isAvailable, isTrue);
      expect(recognizer.isDemo, isTrue);
    });
  });

  group('DemoMealRecognizer', () {
    // testWidgets: its clock is fake, so the 1.5 s pass at once.
    testWidgets('answers the example meal after 1.5 s, in German', (
      tester,
    ) async {
      MealRecognition? result;
      unawaited(
        const DemoMealRecognizer()
            .recognize(photo, languageCode: 'de')
            .then((value) => result = value),
      );

      await tester.pump(const Duration(milliseconds: 1400));
      expect(result, isNull);
      await tester.pump(const Duration(milliseconds: 200));

      final items = result!.items;
      expect(items.map((i) => i.name), [
        'Spaghetti Bolognese',
        'Bruschetta',
        'Parmesan',
        'Wasser',
      ]);
      expect(
        (items[0].grams, items[0].minGrams, items[0].maxGrams),
        (350, 300, 400),
      );
      // A dish no list of the app knows: shows the "KI-Schätzung" path.
      expect(items[1].kind, RecognizedKind.dish);
      expect(items[1].per100!.kcal, 190);
      expect(items[2].confidence, RecognitionConfidence.low);
      expect(items[3].isLiquid, isTrue);
      expect(items.every((i) => i.per100?.kcal != null), isTrue);
      expect(result!.remainingToday, isNull); // no limits in the test AI
    });

    test('names in English for the English app', () async {
      final result = await const DemoMealRecognizer(delay: Duration.zero)
          .recognize(photo, languageCode: 'en');
      expect(result.items.map((i) => i.name), [
        'Spaghetti bolognese',
        'Bruschetta',
        'Parmesan',
        'Water',
      ]);
    });
  });

  group('failure messages', () {
    Future<AppLocalizations> l10nFor(String language) =>
        AppLocalizations.delegate.load(Locale(language));

    test('German texts', () async {
      final l10n = await l10nFor('de');
      String message(MealPhotoFailure failure) =>
          mealPhotoFailureMessage(failure, l10n);

      expect(
        message(const DailyPhotoLimitReached()),
        "Du hast heute schon 5 Fotos auswerten lassen. Morgen geht's weiter.",
      );
      expect(
        message(const MonthlyBudgetExhausted()),
        'KI-Foto ist diesen Monat nicht mehr verfügbar.',
      );
      expect(
        message(const MealAiNotConfigured()),
        'KI-Foto gibt es in dieser Version noch nicht.',
      );
      expect(
        message(const MealAiOffline()),
        'Du bist offline. Für KI-Foto brauchst du Internet.',
      );
      expect(
        message(const MealAiTimeout()),
        'Die Auswertung hat zu lange gedauert. Versuch es gleich noch mal.',
      );
      expect(
        message(const NoFoodOnPhoto()),
        'Auf diesem Foto haben wir kein Essen erkannt. Versuch es mit einem '
        'anderen Foto.',
      );
      expect(
        message(const UnreadablePhoto()),
        'Dieses Foto können wir nicht lesen. Nimm bitte ein anderes.',
      );
      expect(
        message(const MealAiServerError()),
        'Bei der Auswertung ist etwas schiefgelaufen. Versuch es später noch '
        'mal.',
      );
      expect(
        message(const PhotoAccessDenied(camera: true)),
        contains('Kamera'),
      );
      expect(
        message(const PhotoAccessDenied(camera: false)),
        contains('Fotos'),
      );
      expect(message(const NoCameraAvailable()), contains('keine Kamera'));
    });

    test('English texts; the limit comes from the server', () async {
      final l10n = await l10nFor('en');
      expect(
        mealPhotoFailureMessage(const DailyPhotoLimitReached(limit: 3), l10n),
        "You've already had 3 photos analysed today. You can continue "
        'tomorrow.',
      );
      expect(
        mealPhotoFailureMessage(const MonthlyBudgetExhausted(), l10n),
        'AI photo is no longer available this month.',
      );
    });

    test('what the user can do next', () {
      // Offline, timeout and server errors: the same photo again.
      expect(const MealAiOffline().canRetry, isTrue);
      expect(const MealAiTimeout().canRetry, isTrue);
      expect(const MealAiServerError().canRetry, isTrue);
      expect(const NoFoodOnPhoto().canRetry, isFalse);
      // Limit and budget: no other photo helps today.
      expect(const DailyPhotoLimitReached().canTryOtherPhoto, isFalse);
      expect(const MonthlyBudgetExhausted().canTryOtherPhoto, isFalse);
      expect(const NoFoodOnPhoto().canTryOtherPhoto, isTrue);
    });
  });
}
