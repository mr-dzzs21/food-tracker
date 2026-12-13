import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'meal_ai_server.dart';
import 'meal_recognition.dart';
import 'meal_recognizer.dart';

/// The real KI-Foto: sends the photo to the app's own server (a Cloudflare
/// Worker, see server/), which asks Claude and answers with suggestions.
/// The API key of Anthropic is only on the server.
///
/// Follows the contract in docs/KI-FOTO.md: the JPEG as body, 10 s to
/// connect (see `connectTimeout` in core/app_info.dart), 30 s in total, no
/// automatic retry – the screen offers "Nochmal versuchen" instead. Every
/// error becomes a [MealPhotoFailure]. Headers and connection: [MealAiServer].
class ServerMealRecognizer extends MealRecognizer {
  ServerMealRecognizer(this.server, {this.timeout = totalTimeout});

  /// The whole request, from sending to the last byte of the answer.
  static const totalTimeout = Duration(seconds: 30);

  final MealAiServer server;
  final Duration timeout;

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    try {
      final response = await server.post(
        server.config.endpoint,
        contentType: 'image/jpeg',
        body: jpeg,
        languageCode: languageCode,
        timeout: timeout,
      );
      return parseMealRecognitionResponse(
        response.statusCode,
        response.bodyBytes,
      );
    } on MealAiConnectionFailure catch (failure) {
      throw failure.timedOut ? const MealAiTimeout() : const MealAiOffline();
    }
  }
}

/// The suggestions in a server answer, or the matching [MealPhotoFailure]
/// (thrown). Answers the app cannot read are a [MealAiServerError].
MealRecognition parseMealRecognitionResponse(int status, List<int> body) {
  final json = decodeMealAiJson(body);
  if (status == 200) {
    if (json == null) throw const MealAiServerError();
    return _parseRecognition(json);
  }
  final (:code, :limit, reason: _) = readMealAiError(json);
  throw mealPhotoFailureForError(status, code, limit: limit);
}

/// The failure for an error answer of the server: by its `code` (the
/// contract's table in docs/KI-FOTO.md), or by the HTTP status when there is
/// no known code (for example an HTML error page of Cloudflare).
MealPhotoFailure mealPhotoFailureForError(
  int status,
  String? code, {
  int? limit,
}) {
  return switch (code) {
    'bad_request' || 'too_large' => const UnreadablePhoto(),
    'budget_exhausted' => const MonthlyBudgetExhausted(),
    'pro_required' => const MealAiProRequired(),
    'not_food' || 'refused' => const NoFoodOnPhoto(),
    // ip_limit: too many photos from one network today (rare, see
    // server/README.md); for the user the same as the daily limit.
    'daily_limit' || 'ip_limit' => DailyPhotoLimitReached(limit: limit ?? 5),
    'upstream_timeout' => const MealAiTimeout(),
    'attestation_failed' ||
    'unavailable' ||
    'server_error' => const MealAiServerError(),
    _ => switch (status) {
      400 || 413 => const UnreadablePhoto(),
      402 => const MonthlyBudgetExhausted(),
      422 => const NoFoodOnPhoto(),
      429 => DailyPhotoLimitReached(limit: limit ?? 5),
      504 => const MealAiTimeout(),
      _ => const MealAiServerError(),
    },
  };
}

MealRecognition _parseRecognition(Map<String, Object?> json) {
  final items = json['items'];
  if (items is! List<Object?>) throw const MealAiServerError();
  if (items.isEmpty) throw const NoFoodOnPhoto();
  final foods = [for (final item in items) ?_parseItem(item)];
  // Items that were there but unreadable: the answer does not fit the
  // contract.
  if (foods.isEmpty) throw const MealAiServerError();
  final remaining = json['remaining_today'];
  return MealRecognition(
    items: foods,
    remainingToday: remaining is num && remaining >= 0
        ? remaining.toInt()
        : null,
  );
}

RecognizedFood? _parseItem(Object? item) {
  if (item is! Map<String, Object?>) return null;
  final name = item['name'];
  final grams = readMealAiNumber(item['grams']);
  if (name is! String || name.trim().isEmpty || grams == null || grams <= 0) {
    return null;
  }
  final min = readMealAiNumber(item['min_grams']) ?? grams;
  final max = readMealAiNumber(item['max_grams']) ?? grams;
  return RecognizedFood(
    name: name.trim(),
    grams: grams,
    minGrams: min.clamp(0, grams).toDouble(),
    maxGrams: max < grams ? grams : max,
    confidence: switch (item['confidence']) {
      'high' => RecognitionConfidence.high,
      'medium' => RecognitionConfidence.medium,
      _ => RecognitionConfidence.low,
    },
    isLiquid: item['is_liquid'] == true,
    kind: item['kind'] == 'dish' ? RecognizedKind.dish : RecognizedKind.food,
    per100: readMealAiPer100(item['per_100']),
    position: _readPosition(item['x'], item['y']),
  );
}

/// Where the food is on the photo: both numbers 0–1, else `null`.
Offset? _readPosition(Object? x, Object? y) {
  final dx = readMealAiNumber(x);
  final dy = readMealAiNumber(y);
  if (dx == null || dy == null) return null;
  return Offset(dx.clamp(0, 1).toDouble(), dy.clamp(0, 1).toDouble());
}
