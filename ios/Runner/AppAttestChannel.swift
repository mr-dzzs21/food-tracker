import CryptoKit
import DeviceCheck
import Flutter
import Foundation

/// The bridge for App Attest (lib/features/photo/app_attest.dart): a key in
/// the iPhone's Secure Enclave that Apple vouches for, and signatures with it
/// for the AI server (server/src/attest.ts).
///
/// Methods (channel `food_tracker/app_attest`):
/// - `isSupported` → Bool (false in the simulator and on very old iPhones)
/// - `generateKey` → the new key's id (base64)
/// - `attestKey` `{"keyId", "challenge"}` → Apple's attestation object; the
///   hash Apple gets is SHA-256 of the challenge's UTF-8 bytes
/// - `generateAssertion` `{"keyId", "clientData"}` → the assertion; the hash
///   Apple gets is SHA-256 of `clientData`
///
/// Error codes: `invalidKey` (make a new key), `serverUnavailable` (Apple's
/// service did not answer, try later), `unsupported`, `failed`.
final class AppAttestChannel: NSObject {
  static let channelName = "food_tracker/app_attest"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = AppAttestChannel()
    channel.setMethodCallHandler { call, result in
      instance.handle(call, result: result)
    }
  }

  private let service = DCAppAttestService.shared

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "isSupported":
      result(service.isSupported)

    case "generateKey":
      service.generateKey { keyId, error in
        Self.answer(result, keyId, error)
      }

    case "attestKey":
      guard let keyId = arguments["keyId"] as? String,
        let challenge = arguments["challenge"] as? String
      else {
        result(FlutterError(code: "failed", message: "keyId and challenge are required", details: nil))
        return
      }
      let hash = Data(SHA256.hash(data: Data(challenge.utf8)))
      service.attestKey(keyId, clientDataHash: hash) { attestation, error in
        Self.answer(result, attestation.map(FlutterStandardTypedData.init(bytes:)), error)
      }

    case "generateAssertion":
      guard let keyId = arguments["keyId"] as? String,
        let clientData = arguments["clientData"] as? FlutterStandardTypedData
      else {
        result(FlutterError(code: "failed", message: "keyId and clientData are required", details: nil))
        return
      }
      let hash = Data(SHA256.hash(data: clientData.data))
      service.generateAssertion(keyId, clientDataHash: hash) { assertion, error in
        Self.answer(result, assertion.map(FlutterStandardTypedData.init(bytes:)), error)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Flutter wants its answer on the main thread; App Attest calls back elsewhere.
  private static func answer(_ result: @escaping FlutterResult, _ value: Any?, _ error: Error?) {
    DispatchQueue.main.async {
      if let value, error == nil {
        result(value)
      } else {
        result(flutterError(error))
      }
    }
  }

  private static func flutterError(_ error: Error?) -> FlutterError {
    var code = "failed"
    if let error = error as? DCError {
      switch error.code {
      case .invalidKey, .invalidInput: code = "invalidKey"
      case .serverUnavailable: code = "serverUnavailable"
      case .featureUnsupported: code = "unsupported"
      default: code = "failed"
      }
    }
    return FlutterError(code: code, message: error?.localizedDescription, details: nil)
  }
}
