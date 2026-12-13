import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import '../products/nutrients.dart';

// "Mit KI schätzen" in the food search: what the AI answers for a search
// term, and what can go wrong on the way. Pure Dart: no widgets, no network.
// The client is in food_estimator.dart, the server contract in
// docs/KI-FOTO.md.

/// One typical food the AI suggests for a search term, for example
/// "Börekstange mit Käse, 1 Stück (90 g), 280 kcal per 100 g".
///
/// Not checked data: the app marks it "KI-Schätzung" everywhere and stores
/// it as `FoodSource.aiEstimate`.
@immutable
class EstimatedFood {
  const EstimatedFood({
    required this.name,
    required this.per100,
    this.portionName,
    this.portionGrams,
    this.isLiquid = false,
  });

  /// The name in the UI language.
  final String name;

  /// A typical portion ("1 Stück"), `null` when the AI gave none.
  final String? portionName;

  /// The grams (ml for drinks) of that portion, `null` when unknown.
  final double? portionGrams;

  /// True for drinks: per 100 ml, amounts in ml.
  final bool isLiquid;

  /// The AI's estimate per 100 g (or 100 ml). [Nutrients.kcal] is always
  /// set; saturated fat and fibre are not part of the estimate (unknown).
  final Nutrients per100;
}

/// The answer for one search term.
@immutable
class FoodEstimate {
  const FoodEstimate({
    required this.foods,
    this.cached = false,
    this.remainingToday,
  });

  /// One to six foods, the one closest to the search term first.
  final List<EstimatedFood> foods;

  /// True when the server answered from its cache (did not count for the
  /// daily limit).
  final bool cached;

  /// How many estimates the user may still ask for today, `null` when
  /// unknown (for example for a cached answer).
  final int? remainingToday;
}

/// Everything that can go wrong with "Mit KI schätzen".
///
/// Sealed, so [foodEstimateFailureMessage] must name every case.
sealed class FoodEstimateFailure implements Exception {
  const FoodEstimateFailure();

  /// Whether "Nochmal versuchen" can help.
  bool get canRetry => false;
}

/// No internet connection.
class EstimateOffline extends FoodEstimateFailure {
  const EstimateOffline();

  @override
  bool get canRetry => true;
}

/// The user asked for as many estimates today as allowed.
class EstimateDailyLimit extends FoodEstimateFailure {
  const EstimateDailyLimit({this.limit = 20});

  /// Estimates per user and day; the server sends the real number.
  final int limit;
}

/// Too many estimates from this network (IP address) today, for example a
/// shared Wi-Fi. Another network (mobile data) can help.
class EstimateNetworkLimit extends FoodEstimateFailure {
  const EstimateNetworkLimit();

  @override
  bool get canRetry => true;
}

/// The app's AI budget for this month is used up.
class EstimateBudgetExhausted extends FoodEstimateFailure {
  const EstimateBudgetExhausted();
}

/// The free AI actions of this device are used up: Mealtrack AI Pro is needed.
class EstimateProRequired extends FoodEstimateFailure {
  const EstimateProRequired();
}

/// The search term is no food or drink (or the AI declined to answer).
class EstimateNotFood extends FoodEstimateFailure {
  const EstimateNotFood();
}

/// Anything else: the server had a problem, did not answer in time or sent
/// something the app cannot read.
class EstimateServerError extends FoodEstimateFailure {
  const EstimateServerError();

  @override
  bool get canRetry => true;
}

/// The user-facing text for [failure], in the current language.
String foodEstimateFailureMessage(
  FoodEstimateFailure failure,
  AppLocalizations l10n,
) {
  return switch (failure) {
    EstimateOffline() => l10n.estimateFailureOffline,
    EstimateDailyLimit(:final limit) => l10n.estimateFailureDailyLimit(limit),
    EstimateNetworkLimit() => l10n.estimateFailureNetworkLimit,
    EstimateBudgetExhausted() => l10n.estimateFailureBudget,
    EstimateProRequired() => l10n.aiProRequired,
    EstimateNotFood() => l10n.estimateFailureNotFood,
    EstimateServerError() => l10n.estimateFailureServer,
  };
}
