import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/app_attest.dart';
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

/// A Secure Enclave for the tests: keys are numbered, a "signature" is the
/// key id plus the signed bytes, so the test can see what was signed.
class FakeDevice implements AppAttestDevice {
  bool supported = true;
  int keys = 0;
  final attested = <String>[];
  AppAttestException? attestError;
  AppAttestException? assertionError;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<String> generateKey() async => 'key-${++keys}';

  @override
  Future<Uint8List> attestKey(String keyId, String challenge) async {
    if (attestError != null) throw attestError!;
    attested.add('$keyId:$challenge');
    return Uint8List.fromList(utf8.encode('attestation of $keyId'));
  }

  @override
  Future<Uint8List> generateAssertion(String keyId, Uint8List data) async {
    if (assertionError != null) throw assertionError!;
    return Uint8List.fromList([...utf8.encode('$keyId|'), ...data]);
  }
}

http.Response json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response attestFailed(String reason) => json({
  'error': {'code': 'attestation_failed', 'message': 'test', 'reason': reason},
}, 401);

void main() {
  late SharedPreferencesAsync preferences;
  late FakeDevice device;
  late List<http.Request> requests;
  late DateTime now;
  late String installId;

  /// What the server answers to an AI request (the attest addresses are
  /// answered by the test server itself, see [server]).
  late FutureOr<http.Response> Function(http.Request request) answerAi;
  late http.Response Function(http.Request request) answerRegister;
  var challenges = 0;

  setUp(() async {
    useInMemoryPreferences();
    preferences = SharedPreferencesAsync();
    device = FakeDevice();
    requests = [];
    now = DateTime(2026, 12, 12, 12);
    challenges = 0;
    installId = await MealAiInstallId(preferences, random: Random(7)).get();
    answerAi = (_) => json({'ok': true});
    answerRegister = (_) => json({'ok': true});
  });

  MealAiServer server({bool attest = true}) => MealAiServer(
    client: MockClient((request) async {
      requests.add(request);
      switch (request.url.path) {
        case MealAiServerConfig.attestChallengePath:
          return json({'challenge': 'challenge-${++challenges}'});
        case MealAiServerConfig.attestRegisterPath:
          return answerRegister(request);
        default:
          return answerAi(request);
      }
    }),
    config: MealAiServerConfig.from(url: 'https://meal-ai.example')!,
    installId: MealAiInstallId(preferences, random: Random(7)),
    appVersion: '0.2.0',
    platform: 'ios',
    attest: attest
        ? AppAttest(device: device, keys: AppAttestKeyStore(preferences))
        : null,
    now: () => now,
  );

  final body = utf8.encode('{"query":"Börek"}');

  Future<http.Response> estimate(MealAiServer server) => server.post(
    server.config.foodEstimateEndpoint,
    contentType: 'application/json',
    body: body,
    languageCode: 'de',
    timeout: const Duration(seconds: 10),
  );

  List<String> paths() => [for (final request in requests) request.url.path];

  /// The assertion header as the fake makes it: key id | signed bytes.
  String signed(String keyId) => base64Encode([
    ...utf8.encode('$keyId|'),
    ...attestClientData('/v1/food-estimate', installId, body),
  ]);

  test('registers a key before the first request and signs it', () async {
    final response = await estimate(server());
    expect(response.statusCode, 200);
    expect(paths(), [
      '/v1/attest/challenge',
      '/v1/attest/register',
      '/v1/food-estimate',
    ]);
    expect(requests[0].headers['X-Install-Id'], installId);
    expect(device.attested, ['key-1:challenge-1']);
    expect(jsonDecode(requests[1].body), {
      'keyId': 'key-1',
      'attestation': base64Encode(utf8.encode('attestation of key-1')),
      'challenge': 'challenge-1',
    });
    expect(requests[2].headers['X-Attest-Key'], 'key-1');
    expect(requests[2].headers['X-Attest-Assertion'], signed('key-1'));
  });

  test('signs over path, install id (lower case) and body', () {
    expect(
      utf8.decode(attestClientData('/v1/x', 'ABC-1', utf8.encode('{}'))),
      '/v1/x\nabc-1\n{}',
    );
  });

  test('uses the stored key afterwards, also in a new session', () async {
    await estimate(server());
    requests.clear();
    await estimate(server());
    expect(paths(), ['/v1/food-estimate']);
    expect(requests.single.headers['X-Attest-Key'], 'key-1');
    expect(device.keys, 1);
  });

  test('needs a new key for a new install id', () async {
    await AppAttestKeyStore(preferences).save('another-install', 'key-0');
    await estimate(server());
    expect(device.keys, 1);
    expect(requests.last.headers['X-Attest-Key'], 'key-1');
  });

  test(
    'sends unsigned without App Attest or when it is not supported',
    () async {
      await estimate(server(attest: false));
      device.supported = false;
      await estimate(server());
      expect(paths(), ['/v1/food-estimate', '/v1/food-estimate']);
      expect(
        requests.every((r) => !r.headers.containsKey('X-Attest-Key')),
        isTrue,
      );
    },
  );

  test('a failed registration is tried again only after 10 minutes', () async {
    answerRegister = (_) => attestFailed('nonce');
    final client = server();
    await estimate(client);
    expect(requests.last.headers.containsKey('X-Attest-Key'), isFalse);
    requests.clear();
    await estimate(client);
    expect(paths(), ['/v1/food-estimate']);

    now = now.add(MealAiServer.registerRetryDelay);
    answerRegister = (_) => json({'ok': true});
    requests.clear();
    await estimate(client);
    expect(paths(), [
      '/v1/attest/challenge',
      '/v1/attest/register',
      '/v1/food-estimate',
    ]);
    expect(requests.last.headers['X-Attest-Key'], 'key-2');
  });

  test('Apple not answering does not block the request', () async {
    device.attestError = const AppAttestException('serverUnavailable');
    final response = await estimate(server());
    expect(response.statusCode, 200);
    expect(requests.last.headers.containsKey('X-Attest-Key'), isFalse);
  });

  test('registers a new key when the server does not know the key', () async {
    await estimate(server());
    var refused = false;
    answerAi = (request) {
      if (!refused) {
        refused = true;
        return attestFailed('unknown_key');
      }
      return json({'ok': true});
    };
    requests.clear();
    final response = await estimate(server());
    expect(response.statusCode, 200);
    expect(paths(), [
      '/v1/food-estimate',
      '/v1/attest/challenge',
      '/v1/attest/register',
      '/v1/food-estimate',
    ]);
    expect(requests.last.headers['X-Attest-Key'], 'key-2');
    expect(await AppAttestKeyStore(preferences).keyFor(installId), 'key-2');
  });

  test('signs once more after "invalid" (two requests crossed)', () async {
    await estimate(server());
    var refused = false;
    answerAi = (request) {
      if (!refused) {
        refused = true;
        return attestFailed('invalid');
      }
      return json({'ok': true});
    };
    requests.clear();
    final response = await estimate(server());
    expect(response.statusCode, 200);
    expect(paths(), ['/v1/food-estimate', '/v1/food-estimate']);
    expect(requests.last.headers['X-Attest-Key'], 'key-1');
  });

  test('tries only once more, and not for other 401 answers', () async {
    answerAi = (_) => attestFailed('invalid');
    final first = await estimate(server());
    expect(first.statusCode, 401);
    expect(paths().where((p) => p == '/v1/food-estimate'), hasLength(2));

    answerAi = (_) => attestFailed('missing');
    requests.clear();
    await estimate(server());
    expect(paths(), ['/v1/food-estimate']);
  });

  test('a key the iPhone lost is forgotten', () async {
    await estimate(server());
    device.assertionError = const AppAttestException('invalidKey');
    requests.clear();
    await estimate(server());
    expect(requests.single.headers.containsKey('X-Attest-Key'), isFalse);
    expect(await AppAttestKeyStore(preferences).keyFor(installId), isNull);
  });

  test('parallel requests share one registration', () async {
    final client = server();
    await Future.wait([estimate(client), estimate(client), estimate(client)]);
    expect(device.keys, 1);
    expect(paths().where((p) => p == '/v1/attest/register'), hasLength(1));
  });

  group('MethodChannelAppAttestDevice', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(MethodChannelAppAttestDevice.channelName);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('passes the arguments and turns errors into their code', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'isSupported' => true,
              'generateKey' => 'abc=',
              'attestKey' => Uint8List.fromList([1]),
              _ => throw PlatformException(code: 'invalidKey'),
            };
          });
      const native = MethodChannelAppAttestDevice();
      expect(await native.isSupported(), isTrue);
      expect(await native.generateKey(), 'abc=');
      expect(await native.attestKey('abc=', 'c'), [1]);
      expect(calls.last.arguments, {'keyId': 'abc=', 'challenge': 'c'});
      await expectLater(
        native.generateAssertion('abc=', Uint8List(0)),
        throwsA(
          isA<AppAttestException>().having(
            (e) => e.invalidKey,
            'invalidKey',
            isTrue,
          ),
        ),
      );
    });

    test('without the Swift side (Android, tests) it is unsupported', () async {
      await expectLater(
        const MethodChannelAppAttestDevice().generateKey(),
        throwsA(
          isA<AppAttestException>().having(
            (e) => e.code,
            'code',
            'unsupported',
          ),
        ),
      );
    });
  });
}
