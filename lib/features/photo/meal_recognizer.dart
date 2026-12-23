import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../data/settings_repository.dart';
import '../products/nutrients.dart';
import 'app_attest.dart';
import 'meal_ai_server.dart';
import 'meal_recognition.dart';
import 'server_meal_recognizer.dart';

/// Recognises the food on a meal photo (KI-Foto).
///
/// The seam between the app and "some AI": the app only knows this class.
/// There is the real one ([ServerMealRecognizer]: the app's own server asks
/// Claude, contract in docs/KI-FOTO.md), a test AI ([DemoMealRecognizer])
/// and "none" ([NotConfiguredMealRecognizer]). The API key never is in the
/// app.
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
/// meal. It ignores the photo and sends nothing anywhere – the review screen
/// says so plainly.
///
/// The example shows every path of the review: a dish the simple foods know
/// (Spaghetti Bolognese), a dish no list knows, logged with the AI's
/// estimate (Bruschetta, "KI-Schätzung"), a food and a drink.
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
          kind: RecognizedKind.dish,
          position: const Offset(0.42, 0.5),
          per100: const Nutrients(
            kcal: 150,
            protein: 7,
            carbs: 18,
            sugars: 2.5,
            fat: 5,
            salt: 0.6,
          ),
        ),
        const RecognizedFood(
          name: 'Bruschetta',
          grams: 120,
          minGrams: 90,
          maxGrams: 150,
          kind: RecognizedKind.dish,
          position: Offset(0.78, 0.3),
          per100: Nutrients(
            kcal: 190,
            protein: 5.5,
            carbs: 26,
            sugars: 3,
            fat: 7,
            salt: 0.9,
          ),
        ),
        const RecognizedFood(
          name: 'Parmesan',
          grams: 10,
          minGrams: 5,
          maxGrams: 20,
          confidence: RecognitionConfidence.low,
          position: Offset(0.5, 0.36),
          per100: Nutrients(
            kcal: 390,
            protein: 33,
            carbs: 0,
            sugars: 0,
            fat: 28,
            salt: 1.6,
          ),
        ),
        RecognizedFood(
          name: english ? 'Water' : 'Wasser',
          grams: 250,
          minGrams: 200,
          maxGrams: 300,
          confidence: RecognitionConfidence.high,
          isLiquid: true,
          position: const Offset(0.16, 0.22),
          per100: const Nutrients(
            kcal: 0,
            protein: 0,
            carbs: 0,
            sugars: 0,
            fat: 0,
            salt: 0,
          ),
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

  /// The app's server ([ServerMealRecognizer]); needs `MEAL_AI_URL`.
  server,
}

/// The mode for the value of `--dart-define=MEAL_AI=…`: exactly `demo` or
/// `server`; anything else (also nothing) means [MealAiMode.off].
MealAiMode mealAiModeFrom(String define) => switch (define) {
  'demo' => MealAiMode.demo,
  'server' => MealAiMode.server,
  _ => MealAiMode.off,
};

/// The mode of this build, read from `--dart-define=MEAL_AI=…` at compile
/// time. Tests override it.
final mealAiModeProvider = Provider<MealAiMode>((ref) {
  final mode = mealAiModeFrom(const String.fromEnvironment('MEAL_AI'));
  // Never advertise server features without the required attestation client.
  if (mode == MealAiMode.server &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return MealAiMode.off;
  }
  if (kReleaseMode && mode == MealAiMode.demo) return MealAiMode.off;
  return mode;
});

/// The server of this build, from `--dart-define=MEAL_AI_URL=https://…` and
/// the optional `--dart-define=MEAL_AI_KEY=…`; `null` without a valid URL.
/// Tests override it.
final mealAiServerConfigProvider = Provider<MealAiServerConfig?>(
  (ref) => MealAiServerConfig.from(
    url: const String.fromEnvironment('MEAL_AI_URL'),
    appKey: const String.fromEnvironment('MEAL_AI_KEY'),
  ),
);

/// The connection to the app's AI server, or `null` when this build has none:
/// only `MEAL_AI=server` with a valid `MEAL_AI_URL`. Shared by KI-Foto and
/// "Mit KI schätzen" in the search (which has no test mode).
final mealAiServerProvider = Provider<MealAiServer?>((ref) {
  if (ref.watch(mealAiModeProvider) != MealAiMode.server) return null;
  final config = ref.watch(mealAiServerConfigProvider);
  if (config == null) return null;
  return MealAiServer(
    client: ref.watch(httpClientProvider),
    config: config,
    installId: ref.watch(mealAiInstallIdProvider),
    appVersion: ref.watch(appVersionProvider),
    platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    attest: ref.watch(appAttestProvider),
    // Every AI answer tells how many free actions are left (Profil shows
    // it). Through its own channel: the Pro status needs this server, so
    // the server must not read the Pro status.
    onFreeLeft: ref.watch(freeLeftReportsProvider).add,
  );
});

/// The free AI actions left, as AI answers report them (see
/// [MealAiServer.onFreeLeft]); the Pro status listens.
final freeLeftReportsProvider = Provider<StreamController<int>>((ref) {
  final reports = StreamController<int>.broadcast();
  ref.onDispose(reports.close);
  return reports;
});

/// The recognizer the app uses (see [MealRecognizer]). Tests override it
/// with a fake. `MEAL_AI=server` without a valid `MEAL_AI_URL` means no AI.
final mealRecognizerProvider = Provider<MealRecognizer>(
  (ref) => switch (ref.watch(mealAiModeProvider)) {
    MealAiMode.off => const NotConfiguredMealRecognizer(),
    MealAiMode.demo => const DemoMealRecognizer(),
    MealAiMode.server => switch (ref.watch(mealAiServerProvider)) {
      null => const NotConfiguredMealRecognizer(),
      final server => ServerMealRecognizer(server),
    },
  },
);
