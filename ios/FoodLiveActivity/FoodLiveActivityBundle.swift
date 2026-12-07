import SwiftUI
import WidgetKit

/// The widget extension of Food Tracker. It only holds the Live Activity
/// "Heute" (no home screen widgets yet).
@main
struct FoodLiveActivityBundle: WidgetBundle {
  var body: some Widget {
    FoodLiveActivityWidget()
  }
}
