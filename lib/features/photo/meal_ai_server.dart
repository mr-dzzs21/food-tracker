import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../data/settings_repository.dart';
import '../products/nutrients.dart';

/// Where the app's AI server is: from `--dart-define=MEAL_AI_URL=https://…`
/// (and the optional `--dart-define=MEAL_AI_KEY=…`), see docs/KI-FOTO.md and
/// server/README.md. The same server answers KI-Foto ([endpoint]) and "Mit KI
/// schätzen" in the search ([foodEstimateEndpoint]).
class MealAiServerConfig {
  const MealAiServerConfig({required this.origin, this.appKey});

  /// The config for these dart-define values, or `null` when the URL is
  /// missing or not an `https://` address (then the app has no AI: no "Foto"
  /// button, no "Mit KI schätzen").
  static MealAiServerConfig? from({required String url, String appKey = ''}) {
    final base = Uri.tryParse(url.trim());
    if (base == null || base.scheme != 'https' || base.host.isEmpty) {
      return null;
    }
    return MealAiServerConfig(
      origin: Uri(
        scheme: 'https',
        host: base.host,
        port: base.hasPort ? base.port : null,
      ),
      appKey: appKey.trim().isEmpty ? null : appKey.trim(),
    );
  }

  /// The addresses on the server (server/src/index.ts).
  static const path = '/v1/meal-recognition';
  static const foodEstimatePath = '/v1/food-estimate';
  static const labelPath = '/v1/label-reading';
  static const recipePath = '/v1/recipe-ideas';
  static const productPhotoPath = '/v1/product-photo';

  /// Scheme, host and port of the server; any path of the define is ignored.
  final Uri origin;

  /// Sent as `X-App-Key`. Only a stopgap against casual misuse until App
  /// Attest / Play Integrity: a key inside an app can be extracted.
  final String? appKey;

  /// KI-Foto: the photo goes here.
  Uri get endpoint => origin.replace(path: path);

  /// "Mit KI schätzen": the search text goes here.
  Uri get foodEstimateEndpoint => origin.replace(path: foodEstimatePath);

  /// "Foto vom Etikett": the photo of a nutrition table goes here.
  Uri get labelEndpoint => origin.replace(path: labelPath);

  /// "Rezepte": the meal, the targets and the wishes go here.
  Uri get recipeEndpoint => origin.replace(path: recipePath);

  /// "Foto hinzufügen": the photo of a product's package goes here.
  Uri get productPhotoEndpoint => origin.replace(path: productPhotoPath);
}

/// The connection to the app's AI server, shared by KI-Foto and "Mit KI
/// schätzen": the headers of the contract (docs/KI-FOTO.md), the timeout and
/// what "no connection" means. Each feature reads the answer itself.
class MealAiServer {
  MealAiServer({
    required this._client,
    required this.config,
    required this._installId,
    required this.appVersion,
    required this.platform,
  });

  final http.Client _client;
  final MealAiInstallId _installId;
  final MealAiServerConfig config;

  /// For example `0.2.0`, sent as `X-App-Version`.
  final String appVersion;

  /// `ios` or `android`, sent as `X-Platform`.
  final String platform;

  /// Sends [body] to [endpoint] and returns the answer, whatever its status.
  ///
  /// [languageCode] is the UI language (`Accept-Language`, so names come back
  /// in it). [timeout] covers the whole request, from sending to the last
  /// byte; connecting has its own 10 s (`connectTimeout` in
  /// core/app_info.dart). No automatic retry: the screens offer "Nochmal
  /// versuchen" instead.
  ///
  /// [headers] are added to the contract's headers (for example
  /// `X-Barcode`).
  ///
  /// Throws [MealAiConnectionFailure] when no answer arrives.
  Future<http.Response> post(
    Uri endpoint, {
    required String contentType,
    required List<int> body,
    required String languageCode,
    required Duration timeout,
    Map<String, String> headers = const {},
  }) async {
    final installId = await _installId.get();
    final abort = Completer<void>();
    final request =
        http.AbortableRequest('POST', endpoint, abortTrigger: abort.future)
          ..headers.addAll({
            'Content-Type': contentType,
            'Accept': 'application/json',
            'Accept-Language': languageCode == 'en' ? 'en' : 'de',
            'X-App-Version': appVersion,
            'X-Platform': platform,
            'X-Install-Id': installId,
            'X-App-Key': ?config.appKey,
            ...headers,
          })
          ..bodyBytes = body;

    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      // Stops the upload or download that is still running.
      abort.complete();
      throw const MealAiConnectionFailure(timedOut: true);
    } on http.RequestAbortedException {
      // Must come before ClientException (its parent class).
      throw const MealAiConnectionFailure(timedOut: true);
    } on SocketException {
      throw const MealAiConnectionFailure(timedOut: false);
    } on TlsException {
      // No secure connection (for example behind a Wi-Fi login page).
      throw const MealAiConnectionFailure(timedOut: false);
    } on http.ClientException {
      // No connection, also after 10 s without one (connectTimeout).
      throw const MealAiConnectionFailure(timedOut: false);
    }
  }
}

/// No answer from the AI server: no connection ("offline") or not in time
/// ([timedOut]). Each feature turns it into its own failure.
class MealAiConnectionFailure implements Exception {
  const MealAiConnectionFailure({required this.timedOut});

  final bool timedOut;
}

/// The body of a server answer as a JSON object, or `null` (not JSON, an HTML
/// error page of Cloudflare, …).
Map<String, Object?>? decodeMealAiJson(List<int> body) {
  try {
    final json = jsonDecode(utf8.decode(body));
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}

/// The `code` and `limit` of an error answer
/// (`{"error": {"code": …, "message": …, "limit"?: n}}`); `null` for what is
/// missing. A limit is only taken when it is a positive whole number.
({String? code, int? limit}) readMealAiError(Map<String, Object?>? json) {
  final error = json?['error'];
  if (error is! Map<String, Object?>) return (code: null, limit: null);
  final code = error['code'];
  final limit = error['limit'];
  return (
    code: code is String ? code : null,
    limit: limit is int && limit > 0 ? limit : null,
  );
}

/// A finite JSON number as a double, otherwise `null`.
double? readMealAiNumber(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : null;

/// The AI's estimate per 100 g/ml (`per_100`), or `null` without kcal.
/// Saturated fat and fibre are not part of it, so they stay unknown (`null`,
/// never 0); negative numbers count as unknown too.
Nutrients? readMealAiPer100(Object? json) {
  if (json is! Map<String, Object?>) return null;
  double? value(String key) {
    final number = readMealAiNumber(json[key]);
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
