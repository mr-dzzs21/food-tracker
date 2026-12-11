import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'dark_style.dart';

/// What lies behind the pages (see `AppBackdrop`).
enum BackdropKind {
  /// The page colour ([AppColors.background]).
  solid,

  /// The blurred food photo with a dark veil ("Glas & Foto").
  photo,

  /// The evening sky with stars ("Abendhimmel").
  sky,
}

/// What a card shows; in "Farbige Karten" and "Abendhimmel" it gets its own
/// tint. Everywhere else every tone looks like [neutral].
enum CardTone { neutral, hero, protein, carbs, fat, water, fasting }

/// How cards and the page background look in a design: the part of the
/// theme that is more than single colours ([AppColors]).
@immutable
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const AppSurfaces({
    required this.backdrop,
    required this.card,
    required this.lightestBackdrop,
    this.cardBorder,
    this.tones = const {},
    this.vividMealIcons = false,
  });

  final BackdropKind backdrop;

  /// A card without a tint; may be see-through.
  final Color card;

  /// The lightest colour that can lie behind a card. Text colours are
  /// checked against cards painted over it (test/core/app_surfaces_test).
  final Color lightestBackdrop;

  /// A fine edge that makes see-through cards stand out; null = none.
  final Color? cardBorder;

  /// The tint of a tone, from the top left to the bottom right corner.
  final Map<CardTone, List<Color>> tones;

  /// Meal icons as a gradient of their colour (else a flat square).
  final bool vividMealIcons;

  /// The look of a card showing [tone], with corners of [radius].
  BoxDecoration cardDecoration(
    CardTone tone, {
    required double radius,
    List<BoxShadow>? shadow,
  }) {
    final tint = tones[tone];
    final border = cardBorder;
    return BoxDecoration(
      color: tint == null ? card : null,
      gradient: tint == null
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: tint,
            ),
      borderRadius: BorderRadius.circular(radius),
      border: border == null ? null : Border.all(color: border),
      boxShadow: shadow,
    );
  }

  /// The gradient of a meal icon square in [palette], or null for a flat
  /// square.
  Gradient? mealIcon(MealPalette palette) => vividMealIcons
      ? LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.background,
            Color.lerp(palette.background, const Color(0xFF000000), 0.28)!,
          ],
        )
      : null;

  /// The strong colour of [palette] for drawings and progress (water in the
  /// glasses, the fasting ring): its icon colour, or – where meal icons are
  /// vivid squares with a dark symbol – its bright square colour.
  Color accentOf(MealPalette palette) =>
      vividMealIcons ? palette.background : palette.icon;

  /// White cards on the light grey page – as before the dark designs.
  static const light = AppSurfaces(
    backdrop: BackdropKind.solid,
    card: Color(0xFFFFFFFF),
    lightestBackdrop: Color(0xFFF1F4F2),
  );

  /// "Glas & Foto": milky see-through cards over the photo. The photo is
  /// darkened (asset at most #A0A0A0) and veiled with at least 72 % of
  /// #050C09 (see `AppBackdrop`).
  static const glass = AppSurfaces(
    backdrop: BackdropKind.photo,
    card: Color(0x14FFFFFF),
    lightestBackdrop: Color(0xFF303533),
    cardBorder: Color(0x26FFFFFF),
  );

  /// "Farbige Karten": opaque cards, each tinted by what it shows.
  static const colorful = AppSurfaces(
    backdrop: BackdropKind.solid,
    card: Color(0xFF141917),
    lightestBackdrop: Color(0xFF0B0F0D),
    tones: {
      CardTone.hero: [Color(0xFF0F3D27), Color(0xFF0A1A13)],
      CardTone.protein: [Color(0xFF3D1D15), Color(0xFF251310)],
      CardTone.carbs: [Color(0xFF3A2E10), Color(0xFF221B0B)],
      CardTone.fat: [Color(0xFF112A40), Color(0xFF0B1A28)],
      CardTone.water: [Color(0xFF0F2A44), Color(0xFF0A1A2C)],
      CardTone.fasting: [Color(0xFF2A2350), Color(0xFF17132E)],
    },
    vividMealIcons: true,
  );

  /// "Abendhimmel": the sky shines through slightly tinted cards. The
  /// lightest sky colour is the top of the gradient.
  static const sky = AppSurfaces(
    backdrop: BackdropKind.sky,
    card: Color(0x0FFFFFFF),
    lightestBackdrop: Color(0xFF2B2457),
    cardBorder: Color(0x17FFFFFF),
    tones: {
      CardTone.hero: [Color(0x4D289664), Color(0x4D142846)],
      CardTone.protein: [Color(0x33FF785F), Color(0x388C2D3C)],
      CardTone.carbs: [Color(0x2EFFC850), Color(0x33825F19)],
      CardTone.fat: [Color(0x386EAAFF), Color(0x3D284696)],
      CardTone.water: [Color(0x3D5AA0FF), Color(0x3D1E3C8C)],
      CardTone.fasting: [Color(0x42A082FF), Color(0x42462D96)],
    },
    vividMealIcons: true,
  );

  /// Nothing to change: a design is switched as a whole.
  @override
  AppSurfaces copyWith() => this;

  /// A photo cannot turn into a sky gradually: the new design takes over
  /// halfway through the theme animation.
  @override
  AppSurfaces lerp(AppSurfaces? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// The surfaces for [brightness]; in the dark those of [style].
AppSurfaces surfacesFor(Brightness brightness, DarkStyle style) =>
    brightness == Brightness.light
    ? AppSurfaces.light
    : switch (style) {
        DarkStyle.glass => AppSurfaces.glass,
        DarkStyle.colorful => AppSurfaces.colorful,
        DarkStyle.sky => AppSurfaces.sky,
      };

extension AppSurfacesContext on BuildContext {
  AppSurfaces get appSurfaces => Theme.of(this).extension<AppSurfaces>()!;
}
