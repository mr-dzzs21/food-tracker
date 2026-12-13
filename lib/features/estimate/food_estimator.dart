import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../photo/meal_ai_server.dart';
import '../photo/meal_recognizer.dart';
import 'food_estimate.dart';

/// Estimates typical foods for a search term ("Mit KI schätzen"), for
/// foods Open Food Facts and the app's lists do not know – mostly bakery
/// and fresh-counter items without a barcode ("Börekstange").
///
/// The real one is [ServerFoodEstimator]; tests use a fake. There is no test
/// mode: a build without the server has no estimator at all
/// ([foodEstimatorProvider] is `null`) and hides the button.
abstract class FoodEstimator {
  const FoodEstimator();

  /// Typical foods for [query] (see [estimateQueryText]), named in
  /// [languageCode] ("de" or "en").
  ///
  /// Throws a [FoodEstimateFailure] when something goes wrong.
  Future<FoodEstimate> estimate(String query, {required String languageCode});
}

/// Shortest and longest search term the server accepts, in characters
/// (Unicode code points), after trimming.
const minEstimateQueryLength = 2;
const maxEstimateQueryLength = 60;

/// [text] as it is sent ("  Börek   stange " → "Börek stange"), or `null`
/// when it is too short or too long for an estimate.
String? estimateQueryText(String text) {
  final query = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final length = query.runes.length;
  if (length < minEstimateQueryLength || length > maxEstimateQueryLength) {
    return null;
  }
  return query;
}

/// Asks the app's own server (the same as KI-Foto, see [MealAiServer]),
/// which asks Claude. Contract: docs/KI-FOTO.md (`POST /v1/food-estimate`
/// with `{"query": …}`). No automatic retry; every error becomes a
/// [FoodEstimateFailure].
class ServerFoodEstimator extends FoodEstimator {
  ServerFoodEstimator(this.server, {this.timeout = totalTimeout});

  /// The whole request, from sending to the last byte of the answer.
  static const totalTimeout = Duration(seconds: 30);

  final MealAiServer server;
  final Duration timeout;

  @override
  Future<FoodEstimate> estimate(
    String query, {
    required String languageCode,
  }) async {
    final text = estimateQueryText(query);
    if (text == null) {
      throw ArgumentError.value(query, 'query', 'needs 2–60 characters');
    }
    try {
      final response = await server.post(
        server.config.foodEstimateEndpoint,
        contentType: 'application/json',
        body: utf8.encode(jsonEncode({'query': text})),
        languageCode: languageCode,
        timeout: timeout,
      );
      return parseFoodEstimateResponse(response.statusCode, response.bodyBytes);
    } on MealAiConnectionFailure catch (failure) {
      // Took too long: for the user "something went wrong, try again".
      throw failure.timedOut
          ? const EstimateServerError()
          : const EstimateOffline();
    }
  }
}

/// At most this many foods are shown (the contract allows 1–6).
const maxEstimatedFoods = 6;

/// The foods in a server answer, or the matching [FoodEstimateFailure]
/// (thrown). Answers the app cannot read are an [EstimateServerError].
FoodEstimate parseFoodEstimateResponse(int status, List<int> body) {
  final json = decodeMealAiJson(body);
  if (status == 200) {
    if (json == null) throw const EstimateServerError();
    return _parseEstimate(json);
  }
  final (:code, :limit, reason: _) = readMealAiError(json);
  throw foodEstimateFailureForError(status, code, limit: limit);
}

/// The failure for an error answer of the server: by its `code` (the
/// contract's table in docs/KI-FOTO.md), or by the HTTP status when there is
/// no known code (for example an HTML error page of Cloudflare).
FoodEstimateFailure foodEstimateFailureForError(
  int status,
  String? code, {
  int? limit,
}) {
  return switch (code) {
    'daily_limit' => EstimateDailyLimit(limit: limit ?? 20),
    'ip_limit' => const EstimateNetworkLimit(),
    'budget_exhausted' => const EstimateBudgetExhausted(),
    'pro_required' => const EstimateProRequired(),
    // "refused": the AI declined to answer – for a search term that is
    // almost always something that is no food.
    'not_food' || 'refused' => const EstimateNotFood(),
    'bad_request' ||
    'attestation_failed' ||
    'unavailable' ||
    'upstream_timeout' ||
    'server_error' => const EstimateServerError(),
    _ => switch (status) {
      402 => const EstimateBudgetExhausted(),
      422 => const EstimateNotFood(),
      429 => EstimateDailyLimit(limit: limit ?? 20),
      _ => const EstimateServerError(),
    },
  };
}

FoodEstimate _parseEstimate(Map<String, Object?> json) {
  final items = json['foods'];
  if (items is! List<Object?>) throw const EstimateServerError();
  if (items.isEmpty) throw const EstimateNotFood();
  // One row per name: the app stores estimates by their lower-case name.
  final names = <String>{};
  final foods = [
    for (final item in items)
      if (_parseFood(item) case final food?
          when names.add(food.name.toLowerCase()))
        food,
  ];
  // Foods were there but none was readable: not the contract.
  if (foods.isEmpty) throw const EstimateServerError();
  final remaining = json['remaining_today'];
  return FoodEstimate(
    foods: foods.take(maxEstimatedFoods).toList(),
    cached: json['cached'] == true,
    remainingToday: remaining is num && remaining >= 0
        ? remaining.toInt()
        : null,
  );
}

EstimatedFood? _parseFood(Object? item) {
  if (item is! Map<String, Object?>) return null;
  final name = item['name'];
  final per100 = readMealAiPer100(item['per_100']);
  if (name is! String || name.trim().isEmpty || per100 == null) return null;
  final portion = item['portion_name'];
  var portionName = portion is String && portion.trim().isNotEmpty
      ? portion.trim()
      : null;
  var grams = readMealAiNumber(item['grams']);
  if (grams != null && grams <= 0) grams = null;
  // Without a usable portion the server sends "100 g" (or "100 ml") with
  // 100: no portion at all, otherwise the row would say "100 g (100 g)". Other
  // names that are only an amount ("250 ml") keep their amount.
  if (portionName != null && _onlyAmount.hasMatch(portionName)) {
    portionName = null;
    if (grams == 100) grams = null;
  }
  return EstimatedFood(
    name: name.trim().replaceAll(RegExp(r'\s+'), ' '),
    portionName: portionName,
    portionGrams: grams,
    isLiquid: item['is_liquid'] == true,
    per100: per100,
  );
}

/// A portion name that is only an amount: "100 g", "250 ml", "1,5 l".
final _onlyAmount = RegExp(r'^\d+([.,]\d+)?\s*(g|ml|l)$', caseSensitive: false);

// -----------------------------------------------------------------------------
// Providers

/// The estimator of this build, or `null` when it has no AI server
/// (`MEAL_AI=server` with a valid `MEAL_AI_URL`, see [mealAiServerProvider]):
/// then the search shows no "Mit KI schätzen". Tests override it.
final foodEstimatorProvider = Provider<FoodEstimator?>((ref) {
  final server = ref.watch(mealAiServerProvider);
  return server == null ? null : ServerFoodEstimator(server);
});

/// Key for [foodEstimateProvider]: the search term (see
/// [estimateQueryText]) and the UI language.
typedef FoodEstimateKey = ({String query, String languageCode});

/// "Mit KI schätzen" for one search term and language.
///
/// The state is `null` until the user taps the button ([start]) – nothing is
/// ever sent without a tap. Then loading, the estimate or the failure (a
/// [FoodEstimateFailure]). An estimate is kept for the rest of the session,
/// so rebuilds, another search and coming back to this term never ask (and
/// pay) again; a failure is forgotten once nobody shows it.
class FoodEstimateRequest extends Notifier<AsyncValue<FoodEstimate>?> {
  FoodEstimateRequest(this.key);

  final FoodEstimateKey key;

  @override
  AsyncValue<FoodEstimate>? build() => null;

  /// Asks the server (again, after a failure). Does nothing while a request
  /// runs, after a successful one, or without an estimator.
  Future<void> start() async {
    if (state case AsyncLoading() || AsyncData()) return;
    final estimator = ref.read(foodEstimatorProvider);
    if (estimator == null) return;
    // An answer is paid for: keep it even if the user types on meanwhile.
    final keepWhileLoading = ref.keepAlive();
    state = const AsyncLoading();
    try {
      final estimate = await estimator.estimate(
        key.query,
        languageCode: key.languageCode,
      );
      if (!ref.mounted) return;
      ref.keepAlive();
      state = AsyncData(estimate);
    } on Object catch (error, stack) {
      if (!ref.mounted) return;
      state = AsyncError(
        error is FoodEstimateFailure ? error : const EstimateServerError(),
        stack,
      );
    } finally {
      keepWhileLoading.close();
    }
  }
}

final foodEstimateProvider = NotifierProvider.autoDispose
    .family<FoodEstimateRequest, AsyncValue<FoodEstimate>?, FoodEstimateKey>(
      FoodEstimateRequest.new,
    );
