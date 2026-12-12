import ActivityKit
import SwiftUI
import WidgetKit

/// Tapping the activity opens "Heute" in the app. Flutter's deep linking
/// hands the path to go_router; `/today/now` also switches the Today page
/// back to today (lib/router.dart).
private let openTodayURL = URL(string: "foodtracker:///today/now")!

/// The Live Activity "Heute": a ring like on the Today page, kcal left and
/// the three macro bars – in the colours of the design chosen in the app
/// (light, or in the dark "Glas & Foto", "Farbige Karten", "Abendhimmel").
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
      // The island is always black (Apple): each design shows in its ring,
      // symbol and the thin edge – the moon of the evening sky, the sun of
      // the light design.
      let palette = AppPalette.island(design: state.design, appearance: state.appearance)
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
      .keylineTint(palette.keyline ?? palette.ringStart)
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
    let palette = AppPalette.lockScreen(
      design: state.design,
      appearance: state.appearance,
      scheme: colorScheme
    )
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
    .background(PaletteBackground(palette: palette))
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
  let palette: AppPalette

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
  let palette: AppPalette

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
  let palette: AppPalette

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

/// The ring with the design's symbol in the middle (a leaf; on the island
/// the moon of the evening sky or the sun of the light design).
private struct LeafRing: View {
  let progress: Double
  let lineWidth: CGFloat
  let palette: AppPalette

  var body: some View {
    GeometryReader { geometry in
      Ring(progress: progress, lineWidth: lineWidth, palette: palette)
        .overlay(
          Image(systemName: palette.symbol)
            .font(.system(size: geometry.size.width * 0.3, weight: .semibold))
            .foregroundStyle(palette.symbolColor ?? palette.ringStart)
        )
    }
  }
}

/// Track plus a green gradient arc from 12 o'clock, clockwise. Full (not
/// red) above the goal.
private struct Ring: View {
  let progress: Double
  let lineWidth: CGFloat
  let palette: AppPalette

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

/// The colours of the app's designs (lib/core/theme/app_theme.dart and
/// app_surfaces.dart): the light one, and the three dark ones.
private struct AppPalette {
  /// The background from top to bottom; [background] is its last colour
  /// (the tint iOS uses where the gradient does not reach).
  let gradient: [Color]
  /// A few stars in the sky ("Abendhimmel").
  let stars: Bool
  var ink: Color
  var inkMuted: Color
  let track: Color
  var ringStart: Color
  var ringEnd: Color
  let protein: Color
  let carbs: Color
  let fat: Color
  /// The fasting countdown and its bar.
  var fasting: Color
  /// The symbol in the middle of the big ring, and its colour (nil: the
  /// ring's first colour).
  var symbol = "leaf.fill"
  var symbolColor: Color? = nil
  /// The thin edge of the island.
  var keyline: Color? = nil

  var background: Color { gradient.last ?? .black }

  func color(for kind: String) -> Color {
    switch kind {
    case "protein": return protein
    case "carbs": return carbs
    default: return fat
    }
  }

  /// The lock screen: light in the app's light appearance (or when the app
  /// follows a light phone), otherwise the chosen dark design.
  static func lockScreen(design: String?, appearance: String?, scheme: ColorScheme) -> AppPalette {
    let dark = appearance == "dark" || (appearance != "light" && scheme == .dark)
    return dark ? forDesign(design) : light
  }

  /// The Dynamic Island is always black: the dark design's colours with
  /// its own ring, symbol and edge; the light design when the app is set to
  /// light.
  static func island(design: String?, appearance: String?) -> AppPalette {
    if appearance == "light" { return islandLight }
    switch design {
    case "glass": return islandGlass
    case "colorful": return islandColorful
    default: return islandSky
    }
  }

  /// "Abendhimmel": a golden ring like the moon, a violet edge.
  static var islandSky: AppPalette {
    var palette = sky
    palette.ringStart = Color(hex: 0xFFE7A3)
    palette.ringEnd = Color(hex: 0xFFB45C)
    palette.symbol = "moon.stars.fill"
    palette.symbolColor = Color(hex: 0xFFE7A3)
    palette.keyline = Color(hex: 0x8E7CFF)
    return palette
  }

  /// "Glas & Foto": warm greens of the photo, an olive edge.
  static var islandGlass: AppPalette {
    var palette = glass
    palette.ringStart = Color(hex: 0x9ED36A)
    palette.ringEnd = Color(hex: 0xF0D88A)
    palette.symbolColor = Color(hex: 0xB9DE7A)
    palette.keyline = Color(hex: 0x8FA35A)
    return palette
  }

  /// "Farbige Karten": strong green to yellow, a green edge.
  static var islandColorful: AppPalette {
    var palette = colorful
    palette.ringStart = Color(hex: 0x3FE08A)
    palette.ringEnd = Color(hex: 0xE4FF5C)
    palette.keyline = Color(hex: 0x3FE08A)
    return palette
  }

  /// The light design on black: its green ring, a sun, a light edge.
  static var islandLight: AppPalette {
    var palette = sky
    palette.ringStart = light.ringStart
    palette.ringEnd = light.ringEnd
    palette.ink = Color(hex: 0xF4F7F5)
    palette.inkMuted = Color(hex: 0xB4C2BA)
    palette.symbol = "sun.max.fill"
    palette.symbolColor = Color(hex: 0xFFD25E)
    palette.keyline = Color(hex: 0xE2E8E4)
    palette.fasting = Color(hex: 0xC3B5FF)
    return palette
  }

  static func forDesign(_ design: String?) -> AppPalette {
    switch design {
    case "glass": return glass
    case "colorful": return colorful
    default: return sky
    }
  }

  /// Light grey page, dark green ink.
  static let light = AppPalette(
    gradient: [Color(hex: 0xFFFFFF), Color(hex: 0xF1F4F2)],
    stars: false,
    ink: Color(hex: 0x0F1713),
    inkMuted: Color(hex: 0x56635C),
    track: Color(hex: 0xE2E8E4),
    ringStart: Color(hex: 0x2FAE72),
    ringEnd: Color(hex: 0x9BD770),
    protein: Color(hex: 0xE5704D),
    carbs: Color(hex: 0xD9A63A),
    fat: Color(hex: 0x4A90D9),
    fasting: Color(hex: 0x5B45B0)
  )

  /// "Glas & Foto": the warm green-brown of the blurred photo under its veil.
  static let glass = AppPalette(
    gradient: [Color(hex: 0x33301F), Color(hex: 0x1A2519), Color(hex: 0x0B140F)],
    stars: false,
    ink: Color(hex: 0xF2F7F3),
    inkMuted: Color(hex: 0xB4C2BA),
    track: Color(white: 1, opacity: 0.14),
    ringStart: Color(hex: 0x3FD486),
    ringEnd: Color(hex: 0xC9F77D),
    protein: Color(hex: 0xFF9A7A),
    carbs: Color(hex: 0xF5CF6A),
    fat: Color(hex: 0x8CC4FF),
    fasting: Color(hex: 0xC3B5FF)
  )

  /// "Farbige Karten": the green of the ring card on almost black.
  static let colorful = AppPalette(
    gradient: [Color(hex: 0x0F3D27), Color(hex: 0x0B1A13), Color(hex: 0x0B0F0D)],
    stars: false,
    ink: Color(hex: 0xF2F6F3),
    inkMuted: Color(hex: 0x9AA8A0),
    track: Color(hex: 0x2A332E),
    ringStart: Color(hex: 0x4CD68F),
    ringEnd: Color(hex: 0xD4FF6E),
    protein: Color(hex: 0xFF9A7A),
    carbs: Color(hex: 0xF5CF6A),
    fat: Color(hex: 0x8CC4FF),
    fasting: Color(hex: 0xB9A6FF)
  )

  /// "Abendhimmel": violet to night blue, golden fasting.
  static let sky = AppPalette(
    gradient: [Color(hex: 0x2B2457), Color(hex: 0x1A1B40), Color(hex: 0x0D1224)],
    stars: true,
    ink: Color(hex: 0xF3F2FA),
    inkMuted: Color(hex: 0xB9B8D6),
    track: Color(white: 1, opacity: 0.14),
    ringStart: Color(hex: 0x4CD68F),
    ringEnd: Color(hex: 0xB8F27E),
    protein: Color(hex: 0xFFAE96),
    carbs: Color(hex: 0xFFD98A),
    fat: Color(hex: 0xA9D3FF),
    fasting: Color(hex: 0xFFE7A3)
  )
}

/// The lock screen background of a design: its gradient, in the sky with a
/// few still stars.
private struct PaletteBackground: View {
  let palette: AppPalette

  /// Position (share of width and height) and size of each star.
  private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
    // Along the top and right edge, never over the words.
    (0.06, 0.07, 2), (0.30, 0.05, 1.5), (0.58, 0.06, 1.5), (0.72, 0.16, 2),
    (0.88, 0.10, 1.5), (0.95, 0.36, 2), (0.66, 0.32, 1), (0.82, 0.30, 1),
  ]

  var body: some View {
    ZStack {
      LinearGradient(colors: palette.gradient, startPoint: .top, endPoint: .bottom)
      if palette.stars {
        GeometryReader { geometry in
          ForEach(Array(Self.stars.enumerated()), id: \.offset) { _, star in
            Circle()
              .fill(Color.white.opacity(0.75))
              .frame(width: star.2 * 2, height: star.2 * 2)
              .position(x: geometry.size.width * star.0, y: geometry.size.height * star.1)
          }
        }
      }
    }
    .accessibilityHidden(true)
  }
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
