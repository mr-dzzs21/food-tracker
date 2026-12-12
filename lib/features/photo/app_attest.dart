import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/settings_repository.dart';

/// App Attest (iOS only): proves to the AI server that a request comes from
/// this app on a real iPhone. The app makes a key in the Secure Enclave,
/// Apple vouches for it once, and every AI request is signed with it. The
/// flow is in [MealAiServer] and docs/KI-FOTO.md ("App Attest"); the server
/// checks it in server/src/attest.ts.
abstract interface class AppAttestDevice {
  /// False in the simulator and on very old iPhones.
  Future<bool> isSupported();

  /// A new key in the Secure Enclave; returns its id (base64).
  Future<String> generateKey();

  /// Apple's attestation object for [keyId] over SHA-256 of [challenge].
  Future<Uint8List> attestKey(String keyId, String challenge);

  /// A signature of [keyId] over SHA-256 of [clientData].
  Future<Uint8List> generateAssertion(String keyId, Uint8List clientData);
}

/// What went wrong on the iPhone: [code] is `invalidKey` (the key is gone,
/// make a new one), `serverUnavailable` (Apple did not answer),
/// `unsupported` or `failed`.
class AppAttestException implements Exception {
  const AppAttestException(this.code);

  final String code;

  bool get invalidKey => code == 'invalidKey';

  @override
  String toString() => 'AppAttestException($code)';
}

/// The Swift side (ios/Runner/AppAttestChannel.swift).
class MethodChannelAppAttestDevice implements AppAttestDevice {
  const MethodChannelAppAttestDevice([
    this._channel = const MethodChannel(channelName),
  ]);

  static const channelName = 'food_tracker/app_attest';

  final MethodChannel _channel;

  @override
  Future<bool> isSupported() async =>
      await _call<bool>('isSupported', null) ?? false;

  @override
  Future<String> generateKey() async =>
      await _call<String>('generateKey', null) ??
      (throw const AppAttestException('failed'));

  @override
  Future<Uint8List> attestKey(String keyId, String challenge) async =>
      await _call<Uint8List>('attestKey', {
        'keyId': keyId,
        'challenge': challenge,
      }) ??
      (throw const AppAttestException('failed'));

  @override
  Future<Uint8List> generateAssertion(
    String keyId,
    Uint8List clientData,
  ) async =>
      await _call<Uint8List>('generateAssertion', {
        'keyId': keyId,
        'clientData': clientData,
      }) ??
      (throw const AppAttestException('failed'));

  Future<T?> _call<T>(String method, Object? arguments) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw AppAttestException(error.code);
    } on MissingPluginException {
      throw const AppAttestException('unsupported');
    }
  }
}

/// The registered key of this installation, kept in the preferences
/// together with the installation id it was registered for (a new id after
/// "Alle Daten löschen" needs a new key: the server ties keys to the id).
class AppAttestKeyStore {
  AppAttestKeyStore(this._preferences);

  static const key = 'app_attest_key';

  final SharedPreferencesAsync _preferences;

  /// The key id registered for [installId], or `null`.
  Future<String?> keyFor(String installId) async {
    final stored = await _preferences.getString(key);
    if (stored == null) return null;
    try {
      final json = jsonDecode(stored);
      if (json is Map<String, Object?> &&
          json['install'] == installId &&
          json['key'] is String) {
        return json['key']! as String;
      }
    } on FormatException {
      // A broken value counts as no key.
    }
    return null;
  }

  Future<void> save(String installId, String keyId) => _preferences.setString(
    key,
    jsonEncode({'install': installId, 'key': keyId}),
  );

  Future<void> clear() => _preferences.remove(key);
}

/// The bytes the app signs for an AI request: path, installation id and
/// body, as `assertionClientData` in server/src/attest.ts.
Uint8List attestClientData(String path, String installId, List<int> body) =>
    Uint8List.fromList([
      ...utf8.encode('$path\n${installId.toLowerCase()}\n'),
      ...body,
    ]);

/// App Attest for this build: only on iOS (Android gets Play Integrity
/// later). Tests override it.
final appAttestProvider = Provider<AppAttest?>((ref) {
  if (defaultTargetPlatform != TargetPlatform.iOS) return null;
  return AppAttest(
    device: const MethodChannelAppAttestDevice(),
    keys: AppAttestKeyStore(ref.watch(sharedPreferencesProvider)),
  );
});

/// The device and the stored key together, as [MealAiServer] uses them.
class AppAttest {
  AppAttest({required this.device, required this.keys});

  final AppAttestDevice device;
  final AppAttestKeyStore keys;
}
