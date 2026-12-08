import 'dart:async';
import 'dart:typed_data';

// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/label_reader.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:image/image.dart' as img;

/// A small real JPEG (8 × 6 px), as the picker would return it.
Uint8List testJpeg() => img.encodeJpg(
  img.Image(width: 8, height: 6)..clear(img.ColorRgb8(200, 80, 40)),
);

/// The stored setting for "KI-Foto allowed" (see [MealAiConsent]), for
/// `pumpFoodTrackerApp(intPreferences: …)`.
const photoConsentGiven = {'meal_ai_consent_version': mealAiConsentVersion};

/// A recognizer for tests: records every call and answers with [result],
/// or throws [failure]. With [hold] the answer waits until [release].
class FakeMealRecognizer extends MealRecognizer {
  FakeMealRecognizer({
    this.result = const MealRecognition(items: []),
    this.failure,
    bool hold = false,
  }) : _gate = hold ? Completer<void>() : null;

  MealRecognition result;
  MealPhotoFailure? failure;
  final Completer<void>? _gate;

  /// Every photo that was "sent", with its language.
  final calls = <({Uint8List jpeg, String languageCode})>[];

  /// Lets a held answer through.
  void release() => _gate?.complete();

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    calls.add((jpeg: jpeg, languageCode: languageCode));
    final gate = _gate;
    if (gate != null) await gate.future;
    final failure = this.failure;
    if (failure != null) throw failure;
    return result;
  }
}

/// A label reader for tests: records every call and answers with [result],
/// or throws [failure].
class FakeLabelReader extends LabelReader {
  FakeLabelReader({this.result = exampleLabel, this.failure});

  LabelReading result;
  MealPhotoFailure? failure;

  /// Every photo that was "sent", with its language.
  final calls = <({Uint8List jpeg, String languageCode})>[];

  @override
  Future<LabelReading> read(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    calls.add((jpeg: jpeg, languageCode: languageCode));
    final failure = this.failure;
    if (failure != null) throw failure;
    return result;
  }
}

/// The table of a cereal bar: no fibre printed.
const exampleLabel = LabelReading(
  name: 'Schoko-Hafer-Riegel',
  brand: 'Beispielmarke',
  per100: Nutrients(
    kcal: 432,
    fat: 17,
    saturatedFat: 6.8,
    carbs: 58,
    sugars: 27,
    protein: 7.9,
    salt: 0.43,
  ),
  portionGrams: 25,
  portionName: '1 Riegel',
  remainingToday: 3,
);

/// A picker for tests: returns [photo] (`null` = the user cancelled) or
/// throws [failure], and counts the calls.
class FakeMealPhotoPicker extends MealPhotoPicker {
  FakeMealPhotoPicker({Uint8List? photo, this.failure, this.cancel = false})
    : photo = photo ?? testJpeg();

  Uint8List photo;
  MealPhotoFailure? failure;

  /// True: the user closes the picker without a photo.
  bool cancel;
  final sources = <MealPhotoSource>[];

  @override
  Future<Uint8List?> pick(MealPhotoSource source) async {
    sources.add(source);
    final failure = this.failure;
    if (failure != null) throw failure;
    return cancel ? null : photo;
  }
}

/// Overrides for the photo flow: the fake [recognizer] (an AI is
/// "configured") and the fake [picker].
List<Override> photoOverrides({
  required MealRecognizer recognizer,
  required MealPhotoPicker picker,
}) => [
  mealRecognizerProvider.overrideWithValue(recognizer),
  mealPhotoPickerProvider.overrideWithValue(picker),
];

/// The answer of the example meal: spaghetti, parmesan, water.
const exampleRecognition = MealRecognition(
  items: [
    RecognizedFood(
      name: 'Spaghetti Bolognese',
      grams: 350,
      minGrams: 300,
      maxGrams: 400,
    ),
    RecognizedFood(
      name: 'Parmesan',
      grams: 10,
      minGrams: 5,
      maxGrams: 20,
      confidence: RecognitionConfidence.low,
    ),
    RecognizedFood(
      name: 'Wasser',
      grams: 250,
      minGrams: 200,
      maxGrams: 300,
      confidence: RecognitionConfidence.high,
      isLiquid: true,
    ),
  ],
  remainingToday: 4,
);
