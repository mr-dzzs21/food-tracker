import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import '../products/nutrients.dart';

// What the AI answers about a meal photo, and everything that can go wrong
// on the way (KI-Foto). Pure Dart: no widgets, no network. The recognizers
// live in meal_recognizer.dart, taking and preparing the photo in
// meal_photo.dart. The server contract is in docs/KI-FOTO.md.

/// How sure the AI is about one suggestion.
enum RecognitionConfidence { low, medium, high }

/// What kind of thing the AI saw.
enum RecognizedKind {
  /// A single basic food or drink ("Pommes frites", "Apfel", "Wasser"):
  /// matched to the simple foods, then to the BLS.
  food,

  /// A composed dish logged as one thing ("Chickenburger", "Lasagne"):
  /// matched to the simple foods only, otherwise logged with the AI's
  /// estimate (the BLS search finds other dishes for such names).
  dish,
}

/// One thing the AI saw on the plate, for example "Spaghetti Bolognese, about
/// 350 g (300–400 g)".
///
/// Only a suggestion: the review screen matches it to a food of the app's
/// lists and the user checks the amount before anything is logged.
@immutable
class RecognizedFood {
  const RecognizedFood({
    required this.name,
    required this.grams,
    required this.minGrams,
    required this.maxGrams,
    this.confidence = RecognitionConfidence.medium,
    this.isLiquid = false,
    this.kind = RecognizedKind.food,
    this.per100,
    this.position,
  });

  /// The name in the UI language, short and generic ("Parmesan").
  final String name;

  /// The estimated amount in g (in ml for drinks, 1 ml counted as 1 g).
  final double grams;

  /// The range the real amount is probably in.
  final double minGrams;
  final double maxGrams;

  final RecognitionConfidence confidence;

  /// True for drinks: the amount is in ml.
  final bool isLiquid;

  final RecognizedKind kind;

  /// The AI's own estimate of the nutrients per 100 g (or 100 ml), `null`
  /// when it gave none. Only used when no food of the app's lists fits
  /// ("KI-Schätzung"); checked values from the lists come first.
  final Nutrients? per100;

  /// Where it is on the photo (0–1 from the left and from the top), for a
  /// label on the food; `null` when the AI gave none. Only roughly right.
  final Offset? position;
}

/// The answer for one photo.
@immutable
class MealRecognition {
  const MealRecognition({required this.items, this.remainingToday});

  /// What the AI saw, most important first. Never empty: "nothing found" is
  /// the failure [NoFoodOnPhoto].
  final List<RecognizedFood> items;

  /// How many photos the user may still send today (from the server), or
  /// `null` when unknown (for example the test AI).
  final int? remainingToday;
}

/// Everything that can go wrong between "Foto aufnehmen" and the
/// suggestions: taking the photo and recognising it.
///
/// Sealed, so [mealPhotoFailureMessage] must name every case (the compiler
/// checks it).
sealed class MealPhotoFailure implements Exception {
  const MealPhotoFailure();

  /// Whether sending the same photo again can help ("Nochmal versuchen").
  bool get canRetry => false;

  /// Whether another photo can help ("Anderes Foto").
  bool get canTryOtherPhoto => true;
}

/// This build has no AI (no server yet), see `NotConfiguredMealRecognizer`.
class MealAiNotConfigured extends MealPhotoFailure {
  const MealAiNotConfigured();

  @override
  bool get canTryOtherPhoto => false;
}

/// No internet connection.
class MealAiOffline extends MealPhotoFailure {
  const MealAiOffline();

  @override
  bool get canRetry => true;
}

/// The server did not answer in time.
class MealAiTimeout extends MealPhotoFailure {
  const MealAiTimeout();

  @override
  bool get canRetry => true;
}

/// The user sent as many photos today as allowed (the server counts).
class DailyPhotoLimitReached extends MealPhotoFailure {
  const DailyPhotoLimitReached({this.limit = 5});

  /// Photos per user and day; the server sends the real number.
  final int limit;

  @override
  bool get canTryOtherPhoto => false;
}

/// The app's AI budget for this month is used up (the server decides).
class MonthlyBudgetExhausted extends MealPhotoFailure {
  const MonthlyBudgetExhausted();

  @override
  bool get canTryOtherPhoto => false;
}

/// The AI found no food on the photo, or declined to look at it.
class NoFoodOnPhoto extends MealPhotoFailure {
  const NoFoodOnPhoto();
}

/// The photo could not be read (broken file, unknown format).
class UnreadablePhoto extends MealPhotoFailure {
  const UnreadablePhoto();
}

/// The server answered with an error or something the app cannot read.
class MealAiServerError extends MealPhotoFailure {
  const MealAiServerError();

  @override
  bool get canRetry => true;
}

/// The user did not allow the camera ([camera]) or the photo library.
class PhotoAccessDenied extends MealPhotoFailure {
  const PhotoAccessDenied({required this.camera});

  final bool camera;
}

/// The free AI actions of this device are used up: Mealtrack AI Pro is needed
/// (server answer `pro_required`).
class MealAiProRequired extends MealPhotoFailure {
  const MealAiProRequired();

  @override
  bool get canTryOtherPhoto => false;
}

/// The device has no camera (for example the iOS simulator).
class NoCameraAvailable extends MealPhotoFailure {
  const NoCameraAvailable();
}

/// The user-facing text for [failure], in the current language.
String mealPhotoFailureMessage(
  MealPhotoFailure failure,
  AppLocalizations l10n,
) {
  return switch (failure) {
    MealAiNotConfigured() => l10n.photoUnavailableTitle,
    MealAiOffline() => l10n.photoFailureOffline,
    MealAiTimeout() => l10n.photoFailureTimeout,
    DailyPhotoLimitReached(:final limit) => l10n.photoFailureDailyLimit(limit),
    MonthlyBudgetExhausted() => l10n.photoFailureBudget,
    MealAiProRequired() => l10n.aiProRequired,
    NoFoodOnPhoto() => l10n.photoFailureNotFood,
    UnreadablePhoto() => l10n.photoFailureUnreadable,
    MealAiServerError() => l10n.photoFailureServer,
    PhotoAccessDenied(camera: true) => l10n.photoFailureCameraDenied,
    PhotoAccessDenied() => l10n.photoFailurePhotosDenied,
    NoCameraAvailable() => l10n.photoFailureNoCamera,
  };
}
