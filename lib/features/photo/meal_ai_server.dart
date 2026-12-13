import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../data/settings_repository.dart';
import '../products/nutrients.dart';
import 'app_attest.dart';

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
  static const proPath = '/v1/pro';
  static const attestChallengePath = '/v1/attest/challenge';
  static const attestRegisterPath = '/v1/attest/register';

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

  /// Mealtrack AI Pro: the App Store transactions go here, the status comes back.
  Uri get proEndpoint => origin.replace(path: proPath);
}

/// The connection to the app's AI server, shared by KI-Foto and "Mit KI
/// schätzen": the headers of the contract (docs/KI-FOTO.md), the timeout and
/// what "no connection" means. Each feature reads the answer itself.
///
/// With [attest] (iOS) every request is signed with App Attest; the key is
/// registered with the server before the first request. Without App Attest
/// (simulator, Android, Apple's service down) requests go out unsigned and
/// the server decides (its ATTEST_MODE).
class MealAiServer {
  MealAiServer({
    required this._client,
    required this.config,
    required this._installId,
    required this.appVersion,
    required this.platform,
    this._attest,
    this._now = DateTime.now,
    this.onFreeLeft,
  });

  /// Gets the free AI actions left that an AI answer reports (`free_left`,
  /// a number only without Pro; 0 for `pro_required`). The answers to
  /// [MealAiServerConfig.proPath] are not reported here: the Pro status
  /// reads them itself.
  final void Function(int freeLeft)? onFreeLeft;

  final http.Client _client;
  final MealAiInstallId _installId;
  final MealAiServerConfig config;
  final AppAttest? _attest;
  final DateTime Function() _now;

  /// A registration that is running, so parallel requests share it.
  Future<String?>? _registering;

  /// After a failed registration the app does not try again before this
  /// (no new key and no Apple request for every search).
  DateTime? _registerAgainAt;

  /// How long the app waits after a failed registration.
  static const registerRetryDelay = Duration(minutes: 10);

  /// For the two small requests of a registration.
  static const registerTimeout = Duration(seconds: 20);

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
    final response = await _post(
      endpoint,
      contentType: contentType,
      body: body,
      languageCode: languageCode,
      timeout: timeout,
      headers: headers,
    );
    final onFreeLeft = this.onFreeLeft;
    if (onFreeLeft != null && endpoint.path != MealAiServerConfig.proPath) {
      if (_freeLeftOf(response) case final freeLeft?) onFreeLeft(freeLeft);
    }
    return response;
  }

  /// `free_left` of a successful answer, or 0 for `pro_required`.
  static int? _freeLeftOf(http.Response response) {
    final status = response.statusCode;
    if (status != 200 && status != 402) return null;
    final json = decodeMealAiJson(response.bodyBytes);
    if (status == 402) {
      return readMealAiError(json).code == 'pro_required' ? 0 : null;
    }
    final freeLeft = json?['free_left'];
    return freeLeft is int && freeLeft >= 0 ? freeLeft : null;
  }

  Future<http.Response> _post(
    Uri endpoint, {
    required String contentType,
    required List<int> body,
    required String languageCode,
    required Duration timeout,
    Map<String, String> headers = const {},
  }) async {
    final installId = await _installId.get();
    Future<http.Response> send(Map<String, String> signature) => _send(
      endpoint,
      contentType: contentType,
      body: body,
      languageCode: languageCode,
      timeout: timeout,
      installId: installId,
      headers: {...headers, ...signature},
    );

    var signature = await _signature(endpoint, installId, body);
    final response = await send(signature);
    if (response.statusCode != 401 || signature.isEmpty) return response;
    // Once more after a refused signature: with a new key when the server
    // does not know this one, with a new signature when two requests crossed.
    switch (readMealAiError(decodeMealAiJson(response.bodyBytes)).reason) {
      case 'unknown_key':
        await _attest!.keys.clear();
      case 'invalid':
        break;
      default:
        return response;
    }
    signature = await _signature(endpoint, installId, body);
    if (signature.isEmpty) return response;
    return send(signature);
  }

  /// The App Attest headers for this request, or none (no App Attest, no
  /// key yet and registering failed, or the iPhone could not sign).
  Future<Map<String, String>> _signature(
    Uri endpoint,
    String installId,
    List<int> body,
  ) async {
    final attest = _attest;
    if (attest == null) return const {};
    try {
      final keyId =
          await attest.keys.keyFor(installId) ??
          await (_registering ??= _register(
            attest,
            installId,
          ).whenComplete(() => _registering = null));
      if (keyId == null) return const {};
      final assertion = await attest.device.generateAssertion(
        keyId,
        attestClientData(endpoint.path, installId, body),
      );
      return {
        'X-Attest-Key': keyId,
        'X-Attest-Assertion': base64Encode(assertion),
      };
    } on AppAttestException catch (error) {
      // A key the iPhone no longer has (for example after restoring a
      // backup): the next request makes a new one.
      if (error.invalidKey) await attest.keys.clear();
      return const {};
    }
  }

  /// Makes a key, lets Apple vouch for it and registers it with the server
  /// (docs/KI-FOTO.md, "App Attest"). Returns its id, or `null` when that
  /// did not work.
  Future<String?> _register(AppAttest attest, String installId) async {
    final again = _registerAgainAt;
    if (again != null && _now().isBefore(again)) return null;
    try {
      if (!await attest.device.isSupported()) return null;
      final challengeResponse = await _send(
        config.origin.replace(path: MealAiServerConfig.attestChallengePath),
        contentType: 'application/json',
        body: const [],
        languageCode: 'de',
        timeout: registerTimeout,
        installId: installId,
      );
      final challenge = decodeMealAiJson(
        challengeResponse.bodyBytes,
      )?['challenge'];
      if (challengeResponse.statusCode != 200 || challenge is! String) {
        throw const AppAttestException('failed');
      }
      final keyId = await attest.device.generateKey();
      final attestation = await attest.device.attestKey(keyId, challenge);
      final registered = await _send(
        config.origin.replace(path: MealAiServerConfig.attestRegisterPath),
        contentType: 'application/json',
        body: utf8.encode(
          jsonEncode({
            'keyId': keyId,
            'attestation': base64Encode(attestation),
            'challenge': challenge,
          }),
        ),
        languageCode: 'de',
        timeout: registerTimeout,
        installId: installId,
      );
      if (registered.statusCode != 200) {
        throw const AppAttestException('failed');
      }
      await attest.keys.save(installId, keyId);
      _registerAgainAt = null;
      return keyId;
    } on AppAttestException {
      _registerAgainAt = _now().add(registerRetryDelay);
      return null;
    } on MealAiConnectionFailure {
      // No connection: the request itself will say so.
      return null;
    }
  }

  Future<http.Response> _send(
    Uri endpoint, {
    required String contentType,
    required List<int> body,
    required String languageCode,
    required Duration timeout,
    required String installId,
    Map<String, String> headers = const {},
  }) async {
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

/// The `code`, `limit` and `reason` of an error answer
/// (`{"error": {"code": …, "message": …, "limit"?: n, "reason"?: …}}`);
/// `null` for what is missing. A limit is only taken when it is a positive
/// whole number. `reason` comes with `attestation_failed` (App Attest).
({String? code, int? limit, String? reason}) readMealAiError(
  Map<String, Object?>? json,
) {
  final error = json?['error'];
  if (error is! Map<String, Object?>) {
    return (code: null, limit: null, reason: null);
  }
  final code = error['code'];
  final limit = error['limit'];
  final reason = error['reason'];
  return (
    code: code is String ? code : null,
    limit: limit is int && limit > 0 ? limit : null,
    reason: reason is String ? reason : null,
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
