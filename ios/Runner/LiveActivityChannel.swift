import ActivityKit
import Flutter
import Foundation
import UIKit

/// The bridge for the Live Activity "Heute" (lib/features/live_activity/).
///
/// Flutter decides when to start, update and end it; this class only does
/// what it is told. Live Activities need iOS 16.2 and an iPhone – everywhere
/// else `availability` says "unsupported" and nothing happens.
///
/// Methods (channel `food_tracker/live_activity`):
/// - `availability` → "enabled", "disabled" (off in the iOS settings) or
///   "unsupported"
/// - `current` → `{"id", "day"}` of the running activity, or nil
/// - `start` `{"day", "staleAt", "state"}` → ends every old activity at once,
///   then starts a new one
/// - `update` `{"staleAt", "state"}` → new numbers for the running activity
/// - `end` → ends every activity at once
///
/// `state` is the JSON of `FoodActivityAttributes.ContentState`, `staleAt`
/// the next local midnight in milliseconds since 1970.
final class LiveActivityChannel: NSObject {
  static let channelName = "food_tracker/live_activity"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = LiveActivityChannel()
    channel.setMethodCallHandler { call, result in
      instance.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *), UIDevice.current.userInterfaceIdiom == .phone else {
      result(call.method == "availability" ? "unsupported" : nil)
      return
    }
    let arguments = call.arguments as? [String: Any] ?? [:]
    Task { @MainActor in
      do {
        result(try await LiveActivities.handle(call.method, arguments))
      } catch LiveActivityError.badArguments {
        result(
          FlutterError(
            code: "bad_arguments",
            message: "Missing day, state or staleAt",
            details: nil
          )
        )
      } catch {
        result(
          FlutterError(
            code: "live_activity_failed",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }
}

@available(iOS 16.2, *)
private enum LiveActivities {
  typealias FoodActivity = Activity<FoodActivityAttributes>

  @MainActor
  static func handle(_ method: String, _ arguments: [String: Any]) async throws -> Any? {
    switch method {
    case "availability":
      return ActivityAuthorizationInfo().areActivitiesEnabled ? "enabled" : "disabled"
    case "current":
      guard let activity = running.first else { return nil }
      return ["id": activity.id, "day": activity.attributes.day]
    case "start":
      guard let day = arguments["day"] as? String else {
        throw LiveActivityError.badArguments
      }
      let content = try content(from: arguments)
      // Also removes activities that already ended (after 8 hours) but are
      // still on the Lock Screen: only one "Heute" at a time.
      await endAll()
      let activity = try FoodActivity.request(
        attributes: FoodActivityAttributes(day: day),
        content: content,
        pushType: nil
      )
      return activity.id
    case "update":
      let content = try content(from: arguments)
      for activity in running {
        await activity.update(content)
      }
      return nil
    case "end":
      await endAll()
      return nil
    default:
      return FlutterMethodNotImplemented
    }
  }

  /// Activities that still show numbers (also stale ones after midnight).
  private static var running: [FoodActivity] {
    FoodActivity.activities.filter {
      $0.activityState == .active || $0.activityState == .stale
    }
  }

  private static func endAll() async {
    for activity in FoodActivity.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  private static func content(
    from arguments: [String: Any]
  ) throws -> ActivityContent<FoodActivityAttributes.ContentState> {
    guard
      let json = arguments["state"] as? String,
      let data = json.data(using: .utf8),
      let staleAt = arguments["staleAt"] as? NSNumber
    else { throw LiveActivityError.badArguments }
    let state = try JSONDecoder().decode(
      FoodActivityAttributes.ContentState.self,
      from: data
    )
    return ActivityContent(
      state: state,
      staleDate: Date(timeIntervalSince1970: staleAt.doubleValue / 1000)
    )
  }
}

private enum LiveActivityError: Error {
  case badArguments
}
