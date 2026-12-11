import ActivityKit
import Foundation

/// The Live Activity "Heute": kcal left and the three macros of the day, on
/// the Lock Screen and in the Dynamic Island.
///
/// This file belongs to two targets: the app (Runner, starts and updates the
/// activity for Flutter, see LiveActivityChannel.swift) and the widget
/// extension FoodLiveActivity (draws it). Both must decode the same state.
///
/// All texts arrive ready to show: Flutter formats and translates them
/// (de/en, "1.150" vs "1,150"), so the widget needs no localisation of its
/// own. The whole state stays far below ActivityKit's 4 KB limit.
@available(iOS 16.1, *)
struct FoodActivityAttributes: ActivityAttributes {
  /// One macro bar: "Eiweiß", "62/100 g", 0.62.
  struct Macro: Codable, Hashable {
    var name: String
    var value: String
    /// 0…1 of the goal (or the EU reference without a goal).
    var progress: Double
    /// "protein", "carbs" or "fat" – picks the bar colour.
    var kind: String
  }

  /// The running fast: the widget counts down by itself from [startedAt]
  /// to [endsAt] (seconds since 1970, from Flutter).
  struct Fasting: Codable, Hashable {
    var startedAt: Double
    var endsAt: Double
    /// "Fasten · 16:8".
    var title: String
    /// "Ziel um 12:00".
    var goal: String
    /// "Fasten geschafft", once the time is over.
    var done: String

    var start: Date { Date(timeIntervalSince1970: startedAt) }
    var end: Date { Date(timeIntervalSince1970: endsAt) }
  }

  struct ContentState: Codable, Hashable {
    /// 0…1: how full the ring is (full, never red, above the goal).
    var progress: Double
    /// "850 kcal übrig", "120 kcal über dem Ziel" or "1.150 kcal gegessen".
    var headline: String
    /// Only the number for the small Dynamic Island: "850" / "+120".
    var short: String
    /// "1.150 von 2.000 kcal".
    var detail: String
    var macros: [Macro]
    /// Shown after midnight, when the numbers belong to yesterday.
    var staleText: String
    /// One sentence for VoiceOver.
    var accessibilityLabel: String
    /// Only while a fast runs (missing in the JSON otherwise). Not tied to
    /// the day: it stays after midnight.
    var fasting: Fasting?
    /// The app's dark design: "glass", "colorful" or "sky" (missing from
    /// older app versions: "sky").
    var design: String?
    /// The app's appearance: "light", "dark" or "system" (follow the phone).
    var appearance: String?
  }

  /// The diary day (yyyy-MM-dd) the activity shows. After midnight the app
  /// ends it and starts a new one for the new day.
  var day: String
}
