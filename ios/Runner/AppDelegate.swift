import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Erinnerungen (flutter_local_notifications): Flutter bekommt Taps auf
    // Mitteilungen und darf sie auch zeigen, während die App offen ist.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Live Activity "Heute" (Sperrbildschirm und Dynamic Island).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivityChannel") {
      LiveActivityChannel.register(with: registrar)
    }
    // App Attest: signatures for the AI server.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppAttestChannel") {
      AppAttestChannel.register(with: registrar)
    }
  }
}
