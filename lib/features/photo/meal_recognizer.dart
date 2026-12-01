import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'meal_recognition.dart';

/// Recognises the food on a meal photo (KI-Foto).
///
/// The seam between the app and "some AI": the app only knows this class.
/// Today there is a test AI ([DemoMealRecognizer]) and "none"
/// ([NotConfiguredMealRecognizer]). Later a recognizer that sends the photo
/// to the app's own server, which asks Claude (contract: docs/KI-FOTO.md).
/// The API key never is in the app.
abstract class MealRecognizer {
  const MealRecognizer();

  /// False when this build has no AI: the app then hides the "Foto" button.
  bool get isAvailable => true;

  /// True for the test AI with fixed answers: the screens say "Test-KI".
  bool get isDemo => false;

  /// What is on the photo. [jpeg] is the prepared photo (small, no
  /// metadata, see prepareMealPhoto); [languageCode] is the UI language, so
  /// the names come back in it ("de" or "en").
  ///
  /// Throws a [MealPhotoFailure] when something goes wrong.
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  });
}

/// The recognizer of a build without AI (the normal release build until the
/// server exists). Never sends anything.
class NotConfiguredMealRecognizer extends MealRecognizer {
  const NotConfiguredMealRecognizer();

  @override
  bool get isAvailable => false;

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) => Future.error(const MealAiNotConfigured());
}

/// A test AI for trying the whole flow without a server and without costs:
/// waits a moment like a real request and always answers the same example
/// meal. It ignores the photo and sends nothing anywhere.
///
/// Only in builds made with `--dart-define=MEAL_AI=demo` (see
/// [mealAiModeFrom]); the screens label it "Test-KI".
class DemoMealRecognizer extends MealRecognizer {
  const DemoMealRecognizer({this.delay = const Duration(milliseconds: 1500)});

  /// How long the "analysis" takes.
  final Duration delay;

  @override
  bool get isDemo => true;

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    await Future<void>.delayed(delay);
    final english = languageCode == 'en';
    return MealRecognition(
      items: [
        RecognizedFood(
          name: english ? 'Spaghetti bolognese' : 'Spaghetti Bolognese',
          grams: 350,
          minGrams: 300,
          maxGrams: 400,
        ),
        const RecognizedFood(
          name: 'Parmesan',
          grams: 10,
          minGrams: 5,
          maxGrams: 20,
          confidence: RecognitionConfidence.low,
        ),
        RecognizedFood(
          name: english ? 'Water' : 'Wasser',
          grams: 250,
          minGrams: 200,
          maxGrams: 300,
          confidence: RecognitionConfidence.high,
          isLiquid: true,
        ),
      ],
    );
  }
}

/// Which AI this build uses.
enum MealAiMode {
  /// No AI: the "Foto" button is hidden.
  off,

  /// The test AI ([DemoMealRecognizer]).
  demo,
}

/// The mode for the value of `--dart-define=MEAL_AI=…`: only exactly `demo`
/// turns the test AI on; anything else (also nothing) means [MealAiMode.off].
MealAiMode mealAiModeFrom(String define) =>
    define == 'demo' ? MealAiMode.demo : MealAiMode.off;

/// The mode of this build, read from `--dart-define=MEAL_AI=…` at compile
/// time. Tests override it.
final mealAiModeProvider = Provider<MealAiMode>(
  (ref) => mealAiModeFrom(const String.fromEnvironment('MEAL_AI')),
);

/// The recognizer the app uses (see [MealRecognizer]). Tests override it
/// with a fake.
final mealRecognizerProvider = Provider<MealRecognizer>(
  (ref) => switch (ref.watch(mealAiModeProvider)) {
    MealAiMode.off => const NotConfiguredMealRecognizer(),
    MealAiMode.demo => const DemoMealRecognizer(),
  },
);
