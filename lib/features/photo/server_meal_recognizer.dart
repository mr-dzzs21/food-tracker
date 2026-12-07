import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../data/settings_repository.dart';
import '../products/nutrients.dart';
import 'meal_recognition.dart';
import 'meal_recognizer.dart';

/// Where the app's KI-Foto server is: from
/// `--dart-define=MEAL_AI_URL=https://…` (and the optional
/// `--dart-define=MEAL_AI_KEY=…`), see docs/KI-FOTO.md and server/README.md.
class MealAiServerConfig {
  const MealAiServerConfig({required this.endpoint, this.appKey});

  /// The config for these dart-define values, or `null` when the URL is
  /// missing or not an `https://` address (then the app has no AI and hides
  /// the "Foto" button).
  static MealAiServerConfig? from({required String url, String appKey = ''}) {
    final base = Uri.tryParse(url.trim());
    if (base == null || base.scheme != 'https' || base.host.isEmpty) {
      return null;
    }
    return MealAiServerConfig(
      endpoint: Uri(
        scheme: 'https',
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: path,
      ),
      appKey: appKey.trim().isEmpty ? null : appKey.trim(),
    );
  }

  /// The address on the server (server/src/index.ts).
  static const path = '/v1/meal-recognition';

  final Uri endpoint;

  /// Sent as `X-App-Key`. Only a stopgap against casual misuse until App
  /// Attest / Play Integrity: a key inside an app can be extracted.
  final String? appKey;
}

/// The real KI-Foto: sends the photo to the app's own server (a Cloudflare
/// Worker, see server/), which asks Claude and answers with suggestions.
/// The API key of Anthropic is only on the server.
///
/// Follows the contract in docs/KI-FOTO.md: the JPEG as body, 10 s to
/// connect (see `connectTimeout` in core/app_info.dart), 30 s in total, no
/// automatic retry – the screen offers "Nochmal versuchen" instead. Every
/// error becomes a [MealPhotoFailure].
class ServerMealRecognizer extends MealRecognizer {
  ServerMealRecognizer({
    required this._client,
    required this.config,
    required this._installId,
    required this.appVersion,
    required this.platform,
    this.timeout = totalTimeout,
  });

  /// The whole request, from sending to the last byte of the answer.
  static const totalTimeout = Duration(seconds: 30);

  final http.Client _client;
  final MealAiInstallId _installId;
  final MealAiServerConfig config;

  /// For example `0.2.0`, sent as `X-App-Version`.
  final String appVersion;

  /// `ios` or `android`, sent as `X-Platform`.
  final String platform;
  final Duration timeout;

  @override
  Future<MealRecognition> recognize(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    final installId = await _installId.get();
    final abort = Completer<void>();
    final request =
        http.AbortableRequest(
            'POST',
            config.endpoint,
            abortTrigger: abort.future,
          )
          ..headers.addAll({
            'Content-Type': 'image/jpeg',
            'Accept': 'application/json',
            'Accept-Language': languageCode == 'en' ? 'en' : 'de',
            'X-App-Version': appVersion,
            'X-Platform': platform,
            'X-Install-Id': installId,
            'X-App-Key': ?config.appKey,
          })
          ..bodyBytes = jpeg;

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      // Stops the upload or download that is still running.
      abort.complete();
      throw const MealAiTimeout();
    } on http.RequestAbortedException {
      // Must come before ClientException (its parent class).
      throw const MealAiTimeout();
    } on SocketException {
      throw const MealAiOffline();
    } on TlsException {
      // No secure connection (for example behind a Wi-Fi login page).
      throw const MealAiOffline();
    } on http.ClientException {
      // No connection, also after 10 s without one (connectTimeout).
      throw const MealAiOffline();
    }
    return parseMealRecognitionResponse(
      response.statusCode,
      response.bodyBytes,
    );
  }
}

/// The suggestions in a server answer, or the matching [MealPhotoFailure]
/// (thrown). Answers the app cannot read are a [MealAiServerError].
MealRecognition parseMealRecognitionResponse(int status, List<int> body) {
  final json = _decode(body);
  if (status == 200) {
    if (json == null) throw const MealAiServerError();
    return _parseRecognition(json);
  }
  final error = json?['error'];
  final code = error is Map<String, Object?> ? error['code'] : null;
  final limit = error is Map<String, Object?> ? error['limit'] : null;
  throw mealPhotoFailureForError(
    status,
    code is String ? code : null,
    limit: limit is int && limit > 0 ? limit : null,
  );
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

Map<String, Object?>? _decode(List<int> body) {
  try {
    final json = jsonDecode(utf8.decode(body));
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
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
  final grams = _number(item['grams']);
  if (name is! String || name.trim().isEmpty || grams == null || grams <= 0) {
    return null;
  }
  final min = _number(item['min_grams']) ?? grams;
  final max = _number(item['max_grams']) ?? grams;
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
    per100: _parsePer100(item['per_100']),
  );
}

/// The AI's estimate per 100 g/ml. Saturated fat and fibre are not part of
/// it, so they stay unknown (`null`, never 0).
Nutrients? _parsePer100(Object? json) {
  if (json is! Map<String, Object?>) return null;
  double? value(String key) {
    final number = _number(json[key]);
    return number == null || number < 0 ? null : number;
  }

  final kcal = value('kcal');
  if (kcal == null) return null;
  return Nutrients(
    kcal: kcal,
    protein: value('protein'),
    carbs: value('carbs'),
    sugars: value('sugar'),
    fat: value('fat'),
    salt: value('salt'),
  );
}

double? _number(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : null;
