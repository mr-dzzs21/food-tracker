import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../widgets/app_backdrop.dart';
import 'app_surfaces.dart';
import 'dark_style.dart';

// The visual language of the app (design "Abend", see
// .notes/design/design-abend.md): a cool light grey page with white cards in
// light mode; in dark mode one of three designs the user picks ([DarkStyle]:
// photo + glass, coloured cards, evening sky); one fresh green, very round
// shapes, the Plus Jakarta Sans font. Screens never type colours or radii themselves – they use the tokens
// here and the shared widgets in lib/core/widgets/.

/// The font of the whole app (bundled in assets/fonts/, licence in
/// PlusJakartaSans-OFL.txt).
const appFontFamily = 'Plus Jakarta Sans';

/// Numbers with equal widths, so "1.240" does not jump while it changes.
const tabularFigures = [FontFeature.tabularFigures()];

/// How long the calorie ring and the macro bars take to reach a new value.
const progressAnimationDuration = Duration(milliseconds: 700);

/// Short animations: the active tab pill, pressed cards, pills.
const shortAnimationDuration = Duration(milliseconds: 200);

/// A spring that overshoots its target by about 10 % and settles: rings and
/// bars that fill, buttons that bounce back.
const appSpringCurve = Curves.easeOutBack;

/// How long a ring or bar fills with [appSpringCurve].
const springAnimationDuration = Duration(milliseconds: 900);

/// Spacing steps. Use these instead of random numbers so the app looks even.
abstract final class Spacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Side padding of page headers (a bit more air than the cards).
  static const double page = 20;
}

/// Corner radii. The named ones say where they belong; `s`…`l` are general
/// steps for everything else.
abstract final class Radii {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;

  /// Segment pills (equal widths in one row).
  static const double segment = 14;

  /// Text fields and the big icon squares (meal icons).
  static const double input = 16;

  /// Buttons and the rating tiles on the product page.
  static const double button = 22;

  /// White cards.
  static const double card = 24;

  /// Top corners of bottom sheets, dialogs.
  static const double sheet = 28;

  /// The camera area on the Scan tab and the scanner page.
  static const double camera = 28;

  /// The big summary card (Today, Profile).
  static const double summary = 30;

  /// Fully round ends (pills, chips, the navigation bar).
  static const double pill = 999;
}

/// Background and icon colour of one meal's icon square.
@immutable
class MealPalette {
  const MealPalette(this.background, this.icon);

  final Color background;
  final Color icon;

  static MealPalette lerp(MealPalette a, MealPalette b, double t) =>
      MealPalette(
        Color.lerp(a.background, b.background, t)!,
        Color.lerp(a.icon, b.icon, t)!,
      );
}

/// All colours of the app, for light and dark mode.
///
/// Text colours were chosen so they have at least 4.5:1 contrast on the
/// backgrounds they are used on (checked in test/core/theme_test.dart).
///
/// Rating colours are only an *extra* hint. The app always shows an icon and a
/// word as well, so colour-blind people get the same information. Going over
/// the daily goal (or the reference intake) is never shown in a rating or
/// error colour.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.track,
    required this.ink,
    required this.inkMuted,
    required this.border,
    required this.brand,
    required this.ringStart,
    required this.ringEnd,
    required this.cta,
    required this.onCta,
    required this.tonal,
    required this.heroTile,
    required this.onHeroTile,
    required this.onTonal,
    required this.navBar,
    required this.navInactive,
    required this.navActive,
    required this.selected,
    required this.onSelected,
    required this.star,
    required this.snackAction,
    required this.shadow,
    required this.ratingLow,
    required this.ratingLowBg,
    required this.ratingMedium,
    required this.ratingMediumBg,
    required this.ratingHigh,
    required this.ratingHighBg,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.mealPalettes,
    required this.camera,
    required this.cameraScrim,
    required this.onCamera,
    required this.ringNight,
    required this.moon,
    required this.ringGlow,
    required this.sheet,
  });

  /// Page background behind cards.
  final Color background;

  /// Cards, sheets and dialogs.
  final Color surface;

  /// Text fields, unselected pills, rows inside sheets.
  final Color surfaceAlt;

  /// The empty part of the calorie ring and of the macro and week bars.
  final Color track;

  /// Main text and icons.
  final Color ink;

  /// Secondary text.
  final Color inkMuted;

  /// Thin lines: dividers, table rows (ink at 10 %).
  final Color border;

  /// The forest green: text buttons, focus border, plus points, selections.
  final Color brand;

  /// The two ends of the green gradient of the calorie ring (top left to
  /// bottom right); also today's bar in the statistics.
  final Color ringStart;
  final Color ringEnd;

  /// Main buttons ("Hinzufügen"), the "+" on meal cards.
  final Color cta;
  final Color onCta;

  /// Secondary buttons and the "Heute" pill.
  final Color tonal;
  final Color onTonal;

  /// The big green "Foto machen" tile on "Essen hinzufügen" and its text.
  final Color heroTile;
  final Color onHeroTile;

  /// The floating navigation bar and its icons that are not selected.
  final Color navBar;
  final Color navInactive;

  /// Icon and name of the open tab.
  final Color navActive;

  /// A selected pill or segment ("100 g", "Berechnen").
  final Color selected;
  final Color onSelected;

  /// The favourite star.
  final Color star;

  /// The "Rückgängig" button on a SnackBar (SnackBars use [cta] colours).
  final Color snackAction;

  /// Base colour of all shadows (alphas in the getters below); transparent
  /// in dark mode, where the surface colour alone sets cards apart.
  final Color shadow;

  /// Rating "niedrig": text/icon colour and its tile background.
  final Color ratingLow;
  final Color ratingLowBg;

  /// Rating "mittel".
  final Color ratingMedium;
  final Color ratingMediumBg;

  /// Rating "hoch".
  final Color ratingHigh;
  final Color ratingHighBg;

  /// Colours of the three macro nutrients (bars and dots).
  final Color protein;
  final Color carbs;
  final Color fat;

  /// Meal icon colours: peach, mint, lavender, butter, sky, rose. See
  /// `mealPaletteIndex` in the diary feature for which meal gets which.
  final List<MealPalette> mealPalettes;

  /// Behind the camera picture (until it arrives) on the Scan tab.
  final Color camera;

  /// The dark frame around the viewfinder and the pills on the camera
  /// picture (hint, torch). Dark enough that white text stays readable on
  /// any picture, even a white one.
  final Color cameraScrim;

  /// Text, icons and viewfinder corners on the camera picture.
  final Color onCamera;

  /// The dotted night part of the day ring (22–6 o'clock).
  final Color ringNight;

  /// The moon at the bottom of the day ring.
  final Color moon;

  /// A soft glow under the green part of the day ring; transparent = none.
  final Color ringGlow;

  /// Bottom sheets and dialogs: always opaque, also where cards are
  /// see-through.
  final Color sheet;

  BoxShadow _shadow(double alpha, double blur, double y) => BoxShadow(
    color: shadow.withValues(alpha: shadow.a * alpha),
    blurRadius: blur,
    offset: Offset(0, y),
  );

  /// Soft shadow under white cards (none in dark mode).
  List<BoxShadow> get cardShadow => [_shadow(0.05, 18, 6)];

  /// A card while it is pressed: closer to the page, so a smaller shadow.
  List<BoxShadow> get pressedShadow => [_shadow(0.04, 8, 2)];

  /// The big summary card.
  List<BoxShadow> get summaryShadow => [_shadow(0.07, 30, 10)];

  /// Round white buttons and white info chips.
  List<BoxShadow> get buttonShadow => [_shadow(0.08, 12, 4)];

  /// The floating navigation bar.
  List<BoxShadow> get navShadow => [_shadow(0.25, 30, 12)];

  /// The green glow under the main button.
  List<BoxShadow> get ctaShadow => [
    BoxShadow(
      color: cta.withValues(alpha: shadow.a * 0.3),
      blurRadius: 24,
      offset: const Offset(0, 12),
    ),
  ];

  // Colours with transparency are written as 0xAARRGGBB, e.g. ink at 10 %
  // = 0x1A17251E (0x1A = 26 = 10 % of 255).
  static const light = AppColors(
    background: Color(0xFFF1F4F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE9EEEB),
    track: Color(0xFFE2E8E4),
    ink: Color(0xFF0F1713),
    inkMuted: Color(0xFF56635C),
    border: Color(0x1A0F1713),
    brand: Color(0xFF17794D),
    ringStart: Color(0xFF2FAE72),
    ringEnd: Color(0xFF9BD770),
    cta: Color(0xFF17794D),
    onCta: Color(0xFFFFFFFF),
    tonal: Color(0xFFDCF2E5),
    heroTile: Color(0xFF17794D),
    onHeroTile: Color(0xFFFFFFFF),
    onTonal: Color(0xFF145C3B),
    navBar: Color(0xFFFFFFFF),
    navInactive: Color(0xFF5F6C65),
    navActive: Color(0xFF0F1713),
    selected: Color(0xFF0F1713),
    onSelected: Color(0xFFFFFFFF),
    star: Color(0xFFB7791F),
    snackAction: Color(0xFFC9F5DC),
    shadow: Color(0xFF0F1713),
    ratingLow: Color(0xFF1D5E3A),
    ratingLowBg: Color(0xFFDDF1E4),
    ratingMedium: Color(0xFF7A5200),
    ratingMediumBg: Color(0xFFFBEFD3),
    ratingHigh: Color(0xFF8E2E17),
    ratingHighBg: Color(0xFFFBE4DC),
    protein: Color(0xFFE5704D),
    carbs: Color(0xFFD9A63A),
    fat: Color(0xFF4A90D9),
    mealPalettes: [
      MealPalette(Color(0xFFFDEBD2), Color(0xFFA4521A)),
      MealPalette(Color(0xFFDDF1E4), Color(0xFF1F5C45)),
      MealPalette(Color(0xFFE6E2F7), Color(0xFF5B45B0)),
      MealPalette(Color(0xFFFFF2BF), Color(0xFF7A5E00)),
      MealPalette(Color(0xFFD8ECFF), Color(0xFF1F5FA8)),
      MealPalette(Color(0xFFFFE0EA), Color(0xFFA8325E)),
    ],
    camera: Color(0xFF0F1713),
    cameraScrim: Color(0x99000000),
    onCamera: Color(0xFFFFFFFF),
    ringNight: Color(0x8056635C),
    moon: Color(0xFF56635C),
    ringGlow: Color(0x00000000),
    sheet: Color(0xFFFFFFFF),
  );

  /// Vivid meal icons (gradients start with these colours), dark symbols.
  static const _vividMeals = [
    MealPalette(Color(0xFFFFB36B), Color(0xFF2A1203)),
    MealPalette(Color(0xFF7FE3A8), Color(0xFF06260F)),
    MealPalette(Color(0xFFB9A6FF), Color(0xFF140A33)),
    MealPalette(Color(0xFFFFE7A3), Color(0xFF2A1C03)),
    MealPalette(Color(0xFF9AD8FF), Color(0xFF04193A)),
    MealPalette(Color(0xFFFF9FC0), Color(0xFF33061A)),
  ];

  /// "Glas & Foto": tokens for the see-through cards over the blurred photo
  /// ([surface] is what a card looks like on average, for sheets and inputs).
  static const darkGlass = AppColors(
    background: Color(0xFF0A120E),
    surface: Color(0xFF1D2622),
    surfaceAlt: Color(0xFF27312C),
    track: Color(0xFF323D37),
    ink: Color(0xFFF2F7F3),
    inkMuted: Color(0xFFB4C2BA),
    border: Color(0x26F2F7F3),
    brand: Color(0xFF5BE39A),
    ringStart: Color(0xFF3FD486),
    ringEnd: Color(0xFFC9F77D),
    cta: Color(0xFF4CC38A),
    onCta: Color(0xFF07120D),
    tonal: Color(0xFF173A2A),
    heroTile: Color(0xFF1F7A52),
    onHeroTile: Color(0xFFFFFFFF),
    onTonal: Color(0xFFA6EBC6),
    navBar: Color(0xFF1D2622),
    navInactive: Color(0xFFB4C2BA),
    navActive: Color(0xFFF2F7F3),
    selected: Color(0xFFF2F7F3),
    onSelected: Color(0xFF0A120E),
    star: Color(0xFFF2C14E),
    snackAction: Color(0xFF0B3D26),
    shadow: Color(0x00000000),
    ratingLow: Color(0xFF9FE0B4),
    ratingLowBg: Color(0xFF163A25),
    ratingMedium: Color(0xFFFFD98A),
    ratingMediumBg: Color(0xFF3F3412),
    ratingHigh: Color(0xFFFFB4A0),
    ratingHighBg: Color(0xFF4A2219),
    protein: Color(0xFFFF9A7A),
    carbs: Color(0xFFF5CF6A),
    fat: Color(0xFF8CC4FF),
    mealPalettes: [
      MealPalette(Color(0xFF3A2A1F), Color(0xFFFFB98A)),
      MealPalette(Color(0xFF173626), Color(0xFF8EE0A8)),
      MealPalette(Color(0xFF2A2540), Color(0xFFC3B5FF)),
      MealPalette(Color(0xFF393117), Color(0xFFFFD966)),
      MealPalette(Color(0xFF16283D), Color(0xFF9CC8FF)),
      MealPalette(Color(0xFF3D1B28), Color(0xFFFFB0CB)),
    ],
    camera: Color(0xFF080B0A),
    cameraScrim: Color(0x99000000),
    onCamera: Color(0xFFFFFFFF),
    ringNight: Color(0x80FFFFFF),
    moon: Color(0xFFDDE5E0),
    ringGlow: Color(0x806EF0A0),
    sheet: Color(0xFF161E1A),
  );

  /// "Farbige Karten": almost black, every card in its own colour.
  static const darkColorful = AppColors(
    background: Color(0xFF0B0F0D),
    surface: Color(0xFF141917),
    surfaceAlt: Color(0xFF1E2521),
    track: Color(0xFF2A332E),
    ink: Color(0xFFF2F6F3),
    inkMuted: Color(0xFF9AA8A0),
    border: Color(0x1AF2F6F3),
    brand: Color(0xFF4CC38A),
    ringStart: Color(0xFF4CD68F),
    ringEnd: Color(0xFFD4FF6E),
    cta: Color(0xFF4CC38A),
    onCta: Color(0xFF0B0F0D),
    tonal: Color(0xFF143326),
    heroTile: Color(0xFF1F7A52),
    onHeroTile: Color(0xFFFFFFFF),
    onTonal: Color(0xFF9BE3BC),
    navBar: Color(0xFF171C1A),
    navInactive: Color(0xFF9AA8A0),
    navActive: Color(0xFFF2F6F3),
    selected: Color(0xFFF2F6F3),
    onSelected: Color(0xFF0B0F0D),
    star: Color(0xFFF2C14E),
    snackAction: Color(0xFF0B3D26),
    shadow: Color(0x00000000),
    ratingLow: Color(0xFF9FE0B4),
    ratingLowBg: Color(0xFF163A25),
    ratingMedium: Color(0xFFFFD98A),
    ratingMediumBg: Color(0xFF3F3412),
    ratingHigh: Color(0xFFFFB4A0),
    ratingHighBg: Color(0xFF4A2219),
    protein: Color(0xFFFF9A7A),
    carbs: Color(0xFFF5CF6A),
    fat: Color(0xFF8CC4FF),
    mealPalettes: _vividMeals,
    camera: Color(0xFF080B0A),
    cameraScrim: Color(0x99000000),
    onCamera: Color(0xFFFFFFFF),
    ringNight: Color(0x809AA8A0),
    moon: Color(0xFFC3CEC8),
    ringGlow: Color(0x664CD68F),
    sheet: Color(0xFF141917),
  );

  /// "Abendhimmel": evening sky, golden moon and night, tinted cards.
  static const darkSky = AppColors(
    background: Color(0xFF0D1224),
    surface: Color(0xFF1B1E38),
    surfaceAlt: Color(0xFF252945),
    track: Color(0xFF2F3456),
    ink: Color(0xFFF3F2FA),
    inkMuted: Color(0xFFB9B8D6),
    border: Color(0x1FF3F2FA),
    brand: Color(0xFF5FD39A),
    ringStart: Color(0xFF4CD68F),
    ringEnd: Color(0xFFB8F27E),
    cta: Color(0xFF4CC38A),
    onCta: Color(0xFF0A0E1C),
    tonal: Color(0xFF1D3B3A),
    heroTile: Color(0xFF1F7A52),
    onHeroTile: Color(0xFFFFFFFF),
    onTonal: Color(0xFFA6EBC6),
    navBar: Color(0xFF1A1B3A),
    navInactive: Color(0xFFB9B8D6),
    navActive: Color(0xFFF3F2FA),
    selected: Color(0xFFF3F2FA),
    onSelected: Color(0xFF0D1224),
    star: Color(0xFFFFD36B),
    snackAction: Color(0xFF0B3D26),
    shadow: Color(0x00000000),
    ratingLow: Color(0xFF9FE0B4),
    ratingLowBg: Color(0xFF163A25),
    ratingMedium: Color(0xFFFFD98A),
    ratingMediumBg: Color(0xFF3F3412),
    ratingHigh: Color(0xFFFFB4A0),
    ratingHighBg: Color(0xFF4A2219),
    protein: Color(0xFFFFAE96),
    carbs: Color(0xFFFFD98A),
    fat: Color(0xFFA9D3FF),
    mealPalettes: _vividMeals,
    camera: Color(0xFF080B0A),
    cameraScrim: Color(0x99000000),
    onCamera: Color(0xFFFFFFFF),
    ringNight: Color(0xBFFFECAA),
    moon: Color(0xFFFFE7A3),
    ringGlow: Color(0x8078F0AA),
    sheet: Color(0xFF1A1C36),
  );

  /// The tokens are fixed per brightness; there is nothing to change.
  @override
  AppColors copyWith() => this;

  /// Smoothly blends light and dark when the theme mode changes.
  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      track: mix(track, other.track),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      border: mix(border, other.border),
      brand: mix(brand, other.brand),
      ringStart: mix(ringStart, other.ringStart),
      ringEnd: mix(ringEnd, other.ringEnd),
      cta: mix(cta, other.cta),
      onCta: mix(onCta, other.onCta),
      tonal: mix(tonal, other.tonal),
      heroTile: mix(heroTile, other.heroTile),
      onHeroTile: mix(onHeroTile, other.onHeroTile),
      onTonal: mix(onTonal, other.onTonal),
      navBar: mix(navBar, other.navBar),
      navInactive: mix(navInactive, other.navInactive),
      navActive: mix(navActive, other.navActive),
      selected: mix(selected, other.selected),
      onSelected: mix(onSelected, other.onSelected),
      star: mix(star, other.star),
      snackAction: mix(snackAction, other.snackAction),
      shadow: mix(shadow, other.shadow),
      ratingLow: mix(ratingLow, other.ratingLow),
      ratingLowBg: mix(ratingLowBg, other.ratingLowBg),
      ratingMedium: mix(ratingMedium, other.ratingMedium),
      ratingMediumBg: mix(ratingMediumBg, other.ratingMediumBg),
      ratingHigh: mix(ratingHigh, other.ratingHigh),
      ratingHighBg: mix(ratingHighBg, other.ratingHighBg),
      protein: mix(protein, other.protein),
      carbs: mix(carbs, other.carbs),
      fat: mix(fat, other.fat),
      mealPalettes: [
        for (var i = 0; i < mealPalettes.length; i++)
          MealPalette.lerp(
            mealPalettes[i],
            other.mealPalettes[math.min(i, other.mealPalettes.length - 1)],
            t,
          ),
      ],
      camera: mix(camera, other.camera),
      cameraScrim: mix(cameraScrim, other.cameraScrim),
      onCamera: mix(onCamera, other.onCamera),
      ringNight: mix(ringNight, other.ringNight),
      moon: mix(moon, other.moon),
      ringGlow: mix(ringGlow, other.ringGlow),
      sheet: mix(sheet, other.sheet),
    );
  }
}

/// The text styles of the app (all Plus Jakarta Sans):
///
/// | Style          | Size/weight | Used for                            |
/// |----------------|-------------|-------------------------------------|
/// | headlineMedium | 30 / 800    | big numbers (calorie ring, goal)    |
/// | headlineSmall  | 26 / 800    | page and product titles             |
/// | titleLarge     | 20 / 800    | sub-page titles                     |
/// | titleMedium    | 18 / 800    | section titles, sheet titles        |
/// | titleSmall     | 15 / 800    | card titles, meal names             |
/// | bodyLarge      | 15 / 600    | body text, list rows, text fields   |
/// | bodyMedium     | 14 / 600    | default text                        |
/// | bodySmall      | 13 / 600    | secondary text (muted colour)       |
/// | labelLarge     | 15 / 800    | buttons                             |
/// | labelMedium    | 12 / 700    | small labels, overlines, chips      |
/// | labelSmall     | 11 / 700    | tiny captions                       |
TextTheme buildTextTheme(AppColors colors) {
  TextStyle style(
    double size,
    FontWeight weight, {
    Color? color,
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: appFontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color ?? colors.ink,
    letterSpacing: letterSpacing,
  );
  const extraBold = FontWeight.w800;
  const bold = FontWeight.w700;
  const semiBold = FontWeight.w600;
  return TextTheme(
    displayLarge: style(48, extraBold),
    displayMedium: style(40, extraBold),
    displaySmall: style(36, extraBold),
    headlineLarge: style(32, extraBold),
    headlineMedium: style(
      30,
      extraBold,
      letterSpacing: -0.9,
    ).copyWith(fontFeatures: tabularFigures, height: 1.05),
    // −0.02em like the mock-up.
    headlineSmall: style(
      26,
      extraBold,
      letterSpacing: -0.52,
    ).copyWith(height: 1.15),
    titleLarge: style(20, extraBold),
    titleMedium: style(18, extraBold),
    titleSmall: style(15, extraBold),
    bodyLarge: style(15, semiBold),
    bodyMedium: style(14, semiBold),
    bodySmall: style(13, semiBold, color: colors.inkMuted),
    labelLarge: style(15, extraBold),
    labelMedium: style(12, bold),
    labelSmall: style(11, bold),
  );
}

/// Builds the light or dark theme of the app.
/// The dark colours of [style].
AppColors darkColorsFor(DarkStyle style) => switch (style) {
  DarkStyle.glass => AppColors.darkGlass,
  DarkStyle.colorful => AppColors.darkColorful,
  DarkStyle.sky => AppColors.darkSky,
};

/// The theme for [brightness]; in the dark the design [darkStyle].
ThemeData buildTheme(
  Brightness brightness, {
  DarkStyle darkStyle = defaultDarkStyle,
}) {
  final colors = brightness == Brightness.light
      ? AppColors.light
      : darkColorsFor(darkStyle);
  final text = buildTextTheme(colors);
  final surfaces = surfacesFor(brightness, darkStyle);
  final pageColor = surfaces.backdrop == BackdropKind.solid
      ? colors.background
      : Colors.transparent;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: colors.brand,
        brightness: brightness,
      ).copyWith(
        primary: colors.brand,
        onPrimary: brightness == Brightness.light
            ? colors.surface
            : colors.background,
        primaryContainer: colors.tonal,
        onPrimaryContainer: colors.onTonal,
        secondary: colors.brand,
        secondaryContainer: colors.tonal,
        onSecondaryContainer: colors.onTonal,
        surface: colors.surface,
        onSurface: colors.ink,
        onSurfaceVariant: colors.inkMuted,
        surfaceContainerLowest: colors.surface,
        surfaceContainerLow: colors.surface,
        surfaceContainer: colors.surfaceAlt,
        surfaceContainerHigh: colors.surfaceAlt,
        surfaceContainerHighest: colors.surfaceAlt,
        outline: colors.inkMuted,
        outlineVariant: colors.border,
        inverseSurface: colors.cta,
        onInverseSurface: colors.onCta,
        inversePrimary: colors.snackAction,
        surfaceTint: Colors.transparent,
      );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.button),
  );
  const buttonPadding = EdgeInsets.symmetric(
    horizontal: Spacing.page,
    vertical: Spacing.m,
  );
  final buttonText = text.labelLarge;
  final sheetShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.sheet),
  );
  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: appFontFamily,
    textTheme: text,
    // On a photo or sky the pages are see-through: AppBackdrop lies behind.
    scaffoldBackgroundColor: pageColor,
    canvasColor: colors.surface,
    dividerColor: colors.border,
    splashFactory: InkRipple.splashFactory,
    splashColor: colors.ink.withValues(alpha: 0.06),
    highlightColor: colors.ink.withValues(alpha: 0.04),
    iconTheme: IconThemeData(color: colors.ink),
    extensions: [colors, surfaces],
    // iOS-style sliding pages on every platform (not the Android zoom),
    // each page on its own backdrop (photo, sky …).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: BackdropPageTransitionsBuilder(),
        TargetPlatform.iOS: BackdropPageTransitionsBuilder(),
        TargetPlatform.macOS: BackdropPageTransitionsBuilder(),
        TargetPlatform.linux: BackdropPageTransitionsBuilder(),
        TargetPlatform.windows: BackdropPageTransitionsBuilder(),
        TargetPlatform.fuchsia: BackdropPageTransitionsBuilder(),
      },
    ),
    // Rounded back arrow in every app bar (licence page, pickers).
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(Icons.arrow_back_rounded),
      closeButtonIconBuilder: (_) => const Icon(Icons.close_rounded),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: pageColor,
      foregroundColor: colors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.cta,
        foregroundColor: colors.onCta,
        disabledBackgroundColor: colors.ink.withValues(alpha: 0.12),
        disabledForegroundColor: colors.ink.withValues(alpha: 0.45),
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.tonal,
        foregroundColor: colors.onTonal,
        elevation: 0,
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        backgroundColor: colors.surface,
        side: BorderSide(color: colors.border),
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.brand,
        minimumSize: const Size(48, 48),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: colors.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.l,
        vertical: Spacing.l,
      ),
      labelStyle: text.labelMedium!.copyWith(color: colors.inkMuted),
      floatingLabelStyle: text.labelMedium!.copyWith(color: colors.brand),
      hintStyle: text.bodyLarge!.copyWith(color: colors.inkMuted),
      suffixStyle: text.bodyLarge!.copyWith(
        fontWeight: FontWeight.w800,
        color: colors.inkMuted,
      ),
      prefixIconColor: colors.inkMuted,
      suffixIconColor: colors.inkMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: colors.brand, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.surface
            : colors.inkMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.brand
            : colors.surfaceAlt,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.brand
            : colors.border,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.inkMuted,
      titleTextStyle: text.bodyLarge!.copyWith(fontWeight: FontWeight.w800),
      subtitleTextStyle: text.bodySmall,
      leadingAndTrailingTextStyle: text.bodyLarge,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.l),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.border, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.brand,
      linearTrackColor: colors.surfaceAlt,
      circularTrackColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.sheet,
      surfaceTintColor: Colors.transparent,
      shape: sheetShape,
      titleTextStyle: text.titleMedium,
      contentTextStyle: text.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.sheet,
      modalBackgroundColor: colors.sheet,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: colors.ink.withValues(alpha: 0.2),
      dragHandleSize: const Size(40, 5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: sheetShape,
      headerHeadlineStyle: text.headlineSmall,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: colors.surface,
      shape: sheetShape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.l),
      ),
      textStyle: text.bodyLarge,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: text.bodyLarge),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.cta,
      contentTextStyle: text.bodyMedium!.copyWith(color: colors.onCta),
      actionTextColor: colors.snackAction,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.l),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colors.cta,
        borderRadius: BorderRadius.circular(Radii.s),
      ),
      textStyle: text.labelMedium!.copyWith(color: colors.onCta),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.brand,
      selectionHandleColor: colors.brand,
      selectionColor: colors.brand.withValues(alpha: 0.3),
    ),
  );
}

/// Short access to the app colours: `context.appColors.ratingHigh`.
extension AppColorsContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}
