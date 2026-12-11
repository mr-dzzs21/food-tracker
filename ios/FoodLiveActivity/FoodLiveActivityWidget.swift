import ActivityKit
import SwiftUI
import WidgetKit

/// Tapping the activity opens "Heute" in the app. Flutter's deep linking
/// hands the path to go_router; `/today/now` also switches the Today page
/// back to today (lib/router.dart).
private let openTodayURL = URL(string: "foodtracker:///today/now")!

/// The Live Activity "Heute": a ring like on the Today page, kcal left and
/// the three macro bars – in the app's "Garten" colours, light and dark.
///
/// Above the goal the ring is simply full and the text stays neutral
/// ("120 kcal über dem Ziel"), never red. After midnight (stale) the numbers
/// of yesterday are hidden behind "Öffne die App für heute".
///
/// While a fast runs its countdown takes the place of the macro bars (the
/// macros do not change while fasting), also after midnight, and the small
/// Dynamic Island shows the time left instead of the kcal.
struct FoodLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: FoodActivityAttributes.self) { context in
      LockScreenView(state: context.state, isStale: context.isStale)
        .widgetURL(openTodayURL)
    } dynamicIsland: { context in
      let state = context.state
      let stale = context.isStale
      let palette = GardenPalette.island
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          LeafRing(progress: stale ? 0 : state.progress, lineWidth: 6, palette: palette)
            .frame(width: 44, height: 44)
            .padding(.leading, 4)
            .accessibilityHidden(true)
        }
        DynamicIslandExpandedRegion(.center) {
          Headline(state: state, isStale: stale, palette: palette)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        DynamicIslandExpandedRegion(.bottom) {
          if let fasting = state.fasting {
            FastingRow(fasting: fasting, palette: palette)
              .padding(.top, 6)
          } else if !stale {
            MacroRow(macros: state.macros, palette: palette)
              .padding(.top, 6)
              .accessibilityHidden(true)
          }
        }
      } compactLeading: {
        if let fasting = state.fasting, Date() < fasting.end {
          Image(systemName: "moon.stars.fill")
            .foregroundStyle(palette.fasting)
            .accessibilityHidden(true)
        } else {
          Ring(progress: stale ? 0 : state.progress, lineWidth: 3.5, palette: palette)
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
        }
      } compactTrailing: {
        Group {
          if let fasting = state.fasting, Date() < fasting.end {
            // A fixed width: a timer text would take all the room it gets.
            Text(timerInterval: fasting.start...fasting.end, countsDown: true)
              .font(.caption.weight(.semibold))
              .monospacedDigit()
              .foregroundStyle(palette.ink)
              .multilineTextAlignment(.trailing)
              .frame(width: 56, alignment: .trailing)
              .accessibilityLabel("\(fasting.title), \(fasting.goal)")
          } else if stale {
            Image(systemName: "arrow.up.forward.app")
              .foregroundStyle(palette.ringEnd)
              .accessibilityLabel(state.staleText)
          } else {
            // Only the number ("850"), so the island stays about as wide
            // as without the app. The words are in the expanded view.
            Text(state.short)
              .font(.caption.weight(.semibold))
              .monospacedDigit()
              .foregroundStyle(palette.ink)
              .lineLimit(1)
              .minimumScaleFactor(0.8)
              .accessibilityLabel(state.accessibilityLabel)
          }
        }
      } minimal: {
        if let fasting = state.fasting, Date() < fasting.end {
          Image(systemName: "moon.stars.fill")
            .foregroundStyle(palette.fasting)
            .accessibilityLabel("\(fasting.title), \(fasting.goal)")
        } else {
          Ring(progress: stale ? 0 : state.progress, lineWidth: 3.5, palette: palette)
            .frame(width: 18, height: 18)
            .accessibilityLabel(stale ? state.staleText : state.accessibilityLabel)
        }
      }
      .widgetURL(openTodayURL)
      .keylineTint(palette.ringStart)
    }
  }
}

// MARK: - Lock Screen

private struct LockScreenView: View {
  let state: FoodActivityAttributes.ContentState
  let isStale: Bool

  @Environment(\.colorScheme) private var colorScheme
  /// Grows with the text size (Dynamic Type).
  @ScaledMetric(relativeTo: .title3) private var ringSize: CGFloat = 54

  var body: some View {
    let palette = colorScheme == .dark ? GardenPalette.dark : GardenPalette.light
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 14) {
        LeafRing(progress: isStale ? 0 : state.progress, lineWidth: 7, palette: palette)
          .frame(width: min(ringSize, 72), height: min(ringSize, 72))
        Headline(state: state, isStale: isStale, palette: palette)
        Spacer(minLength: 0)
      }
      if let fasting = state.fasting {
        FastingRow(fasting: fasting, palette: palette)
      } else if !isStale {
        MacroRow(macros: state.macros, palette: palette)
      }
    }
    .padding(16)
    .activityBackgroundTint(palette.background)
    .activitySystemActionForegroundColor(palette.ink)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
  }

  /// The day (or the stale hint), then the fast.
  private var label: String {
    let day = isStale ? state.staleText : state.accessibilityLabel
    guard let fasting = state.fasting else { return day }
    return "\(day) \(fasting.title), \(fasting.goal)."
  }
}

// MARK: - Parts

/// "850 kcal übrig" over "1.150 von 2.000 kcal" – or the stale hint.
private struct Headline: View {
  let state: FoodActivityAttributes.ContentState
  let isStale: Bool
  let palette: GardenPalette

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      if isStale {
        Text(state.staleText)
          .font(.headline)
          .foregroundStyle(palette.ink)
      } else {
        Text(state.headline)
          .font(.title3.weight(.semibold))
          .foregroundStyle(palette.ink)
        Text(state.detail)
          .font(.subheadline)
          .foregroundStyle(palette.inkMuted)
      }
    }
    .monospacedDigit()
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isStale ? state.staleText : state.accessibilityLabel)
  }
}

/// Eiweiß, Kohlenhydrate and Fett side by side: name, bar, "62/100 g".
private struct MacroRow: View {
  let macros: [FoodActivityAttributes.Macro]
  let palette: GardenPalette

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      ForEach(macros, id: \.kind) { macro in
        VStack(alignment: .leading, spacing: 4) {
          Text(macro.name)
            .font(.caption.weight(.semibold))
            .foregroundStyle(palette.ink)
          Bar(progress: macro.progress, color: palette.color(for: macro.kind), track: palette.track)
            .frame(height: 6)
          Text(macro.value)
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(palette.inkMuted)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
}

/// The fast: "Fasten · 16:8" with the time left (counted down by iOS, no
/// update needed), a bar from the start to the goal and "Ziel um 12:00".
/// After the goal "Fasten geschafft" – when iOS draws it again; until then
/// the timer simply stands at 0:00.
private struct FastingRow: View {
  let fasting: FoodActivityAttributes.Fasting
  let palette: GardenPalette

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Image(systemName: "moon.stars.fill")
          .font(.caption)
          .foregroundStyle(palette.fasting)
        Text(fasting.title)
          .font(.caption.weight(.semibold))
          .foregroundStyle(palette.ink)
        Spacer(minLength: 4)
        if Date() < fasting.end {
          Text(timerInterval: fasting.start...fasting.end, countsDown: true)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(palette.ink)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 96, alignment: .trailing)
        } else {
          Text(fasting.done)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.ink)
        }
      }
      ProgressView(timerInterval: fasting.start...fasting.end, countsDown: false) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .progressViewStyle(.linear)
      .tint(palette.fasting)
      Text(fasting.goal)
        .font(.caption2)
        .foregroundStyle(palette.inkMuted)
    }
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(fasting.title), \(fasting.goal)")
  }
}

/// The ring with a small leaf in the middle (the app's garden theme).
private struct LeafRing: View {
  let progress: Double
  let lineWidth: CGFloat
  let palette: GardenPalette

  var body: some View {
    GeometryReader { geometry in
      Ring(progress: progress, lineWidth: lineWidth, palette: palette)
        .overlay(
          Image(systemName: "leaf.fill")
            .font(.system(size: geometry.size.width * 0.3, weight: .semibold))
            .foregroundStyle(palette.ringStart)
        )
    }
  }
}

/// Track plus a green gradient arc from 12 o'clock, clockwise. Full (not
/// red) above the goal.
private struct Ring: View {
  let progress: Double
  let lineWidth: CGFloat
  let palette: GardenPalette

  var body: some View {
    ZStack {
      Circle()
        .stroke(palette.track, lineWidth: lineWidth)
      Circle()
        .trim(from: 0, to: min(max(progress, 0), 1))
        .stroke(
          LinearGradient(
            colors: [palette.ringStart, palette.ringEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          ),
          style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
        .rotationEffect(.degrees(-90))
    }
    .padding(lineWidth / 2)
  }
}

/// A rounded bar, full above the target – same colour, no warning.
private struct Bar: View {
  let progress: Double
  let color: Color
  let track: Color

  var body: some View {
    GeometryReader { geometry in
      let fraction = min(max(progress, 0), 1)
      ZStack(alignment: .leading) {
        Capsule().fill(track)
        if fraction > 0 {
          Capsule()
            .fill(color)
            .frame(width: max(geometry.size.width * fraction, geometry.size.height))
        }
      }
    }
  }
}

// MARK: - Colours

/// The "Garten" colours of the app (lib/core/theme/app_theme.dart).
private struct GardenPalette {
  let background: Color
  let ink: Color
  let inkMuted: Color
  let track: Color
  let ringStart: Color
  let ringEnd: Color
  let protein: Color
  let carbs: Color
  let fat: Color
  /// The calm violet of the fasting card in the app.
  let fasting: Color

  func color(for kind: String) -> Color {
    switch kind {
    case "protein": return protein
    case "carbs": return carbs
    default: return fat
    }
  }

  /// Warm cream, dark green ink.
  static let light = GardenPalette(
    background: Color(hex: 0xF6F3EC),
    ink: Color(hex: 0x17251E),
    inkMuted: Color(hex: 0x5E6D64),
    track: Color(hex: 0xE3E7DE),
    ringStart: Color(hex: 0x2E8B57),
    ringEnd: Color(hex: 0x9BD770),
    protein: Color(hex: 0x5B8DEF),
    carbs: Color(hex: 0xF2B544),
    fat: Color(hex: 0xC78BE0),
    fasting: Color(hex: 0x5B45B0)
  )

  /// Dark green surface, light ink.
  static let dark = GardenPalette(
    background: Color(hex: 0x1D241F),
    ink: Color(hex: 0xECEFE8),
    inkMuted: Color(hex: 0xA3B1A8),
    track: Color(hex: 0x2C352F),
    ringStart: Color(hex: 0x3FAE6A),
    ringEnd: Color(hex: 0xA8E07F),
    protein: Color(hex: 0x8AB8F0),
    carbs: Color(hex: 0xF2C14E),
    fat: Color(hex: 0xD7A6EB),
    fasting: Color(hex: 0xC3B5FF)
  )

  /// The Dynamic Island is always black: the dark colours.
  static let island = dark
}

private extension Color {
  init(hex: UInt32) {
    self.init(
      .sRGB,
      red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255,
      opacity: 1
    )
  }
}
