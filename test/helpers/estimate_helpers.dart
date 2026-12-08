import 'dart:async';

import 'package:food_tracker/features/estimate/food_estimate.dart';
import 'package:food_tracker/features/estimate/food_estimator.dart';
import 'package:food_tracker/features/products/nutrients.dart';

/// An estimator for tests ("Mit KI schätzen"): records every call and
/// answers with [result], or throws [failure]. With [hold] the answer waits
/// until [release].
class FakeFoodEstimator extends FoodEstimator {
  FakeFoodEstimator({
    this.result = exampleEstimate,
    this.failure,
    bool hold = false,
  }) : _gate = hold ? Completer<void>() : null;

  FoodEstimate result;
  FoodEstimateFailure? failure;
  final Completer<void>? _gate;

  /// Every search term that was "sent", with its language.
  final calls = <({String query, String languageCode})>[];

  /// Lets a held answer through.
  void release() => _gate?.complete();

  @override
  Future<FoodEstimate> estimate(
    String query, {
    required String languageCode,
  }) async {
    calls.add((query: query, languageCode: languageCode));
    final gate = _gate;
    if (gate != null) await gate.future;
    final failure = this.failure;
    if (failure != null) throw failure;
    return result;
  }
}

/// The answer for "Börekstange": two variants, the first with a portion.
const exampleEstimate = FoodEstimate(
  foods: [
    EstimatedFood(
      name: 'Börekstange mit Käse',
      portionName: '1 Stück',
      portionGrams: 90,
      per100: Nutrients(
        kcal: 280,
        protein: 9,
        carbs: 27,
        sugars: 2,
        fat: 15,
        salt: 1.1,
      ),
    ),
    EstimatedFood(
      name: 'Börekstange mit Spinat',
      portionName: '1 Stück',
      portionGrams: 90,
      per100: Nutrients(kcal: 250),
    ),
  ],
  remainingToday: 19,
);
