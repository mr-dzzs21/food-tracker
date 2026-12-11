import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/licenses.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colours (1.0 – 21.0).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

/// [top] (may be translucent) painted over the opaque [bottom].
Color over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

void main() {
  group('DarkStyle', () {
    test(
      'the stored name gives the style; missing or unknown → Abendhimmel',
      () {
        expect(DarkStyle.fromName('glass'), DarkStyle.glass);
        expect(DarkStyle.fromName('colorful'), DarkStyle.colorful);
        expect(DarkStyle.fromName('sky'), DarkStyle.sky);
        expect(DarkStyle.fromName(null), DarkStyle.sky);
        expect(DarkStyle.fromName('abend'), DarkStyle.sky);
        expect(defaultDarkStyle, DarkStyle.sky);
      },
    );

    test('each style has its own dark colours', () {
      expect(darkColorsFor(DarkStyle.glass), AppColors.darkGlass);
      expect(darkColorsFor(DarkStyle.colorful), AppColors.darkColorful);
      expect(darkColorsFor(DarkStyle.sky), AppColors.darkSky);
      expect({
        for (final style in DarkStyle.values) darkColorsFor(style).background,
      }, hasLength(3));
    });
  });

  for (final (name, colors) in [
    ('light', AppColors.light),
    ('glass', AppColors.darkGlass),
    ('colorful', AppColors.darkColorful),
    ('sky', AppColors.darkSky),
  ]) {
    group('contrast ($name)', () {
      void expectReadable(
        Color text,
        Color background, {
        double minimum = 4.5,
        required String what,
      }) {
        expect(
          contrastRatio(text, background),
          greaterThanOrEqualTo(minimum),
          reason: '$what: $text on $background',
        );
      }

      test('text on the page, cards and inputs', () {
        final backgrounds = {
          'background': colors.background,
          'surface': colors.surface,
          'surfaceAlt': colors.surfaceAlt,
        };
        for (final MapEntry(key: where, value: background)
            in backgrounds.entries) {
          expectReadable(colors.ink, background, what: 'ink on $where');
          expectReadable(colors.inkMuted, background, what: 'muted on $where');
          expectReadable(colors.brand, background, what: 'brand on $where');
        }
        // The "Ziel festlegen" note and the tonal buttons.
        expectReadable(colors.inkMuted, colors.tonal, what: 'muted on tonal');
        // Sheets and dialogs are always opaque.
        expect(colors.sheet.a, 1);
        expectReadable(colors.ink, colors.sheet, what: 'ink on sheet');
        expectReadable(colors.inkMuted, colors.sheet, what: 'muted on sheet');
      });

      test('the night of the day ring: moon and dots are visible', () {
        expectReadable(colors.moon, colors.surface, minimum: 3, what: 'moon');
        expectReadable(
          over(colors.ringNight, colors.surface),
          colors.surface,
          minimum: 1.8,
          what: 'night dots',
        );
      });

      test('rating tiles: word, value and icon in the level colours', () {
        for (final (fg, bg) in [
          (colors.ratingLow, colors.ratingLowBg),
          (colors.ratingMedium, colors.ratingMediumBg),
          (colors.ratingHigh, colors.ratingHighBg),
        ]) {
          expectReadable(fg, bg, what: 'rating');
          expectReadable(colors.ink, bg, what: 'ink on rating background');
        }
        // "keine Angabe" tile.
        expectReadable(colors.inkMuted, colors.surfaceAlt, what: 'no data');
      });

      test('meal icons on their squares (graphics need 3:1)', () {
        for (final (i, palette) in colors.mealPalettes.indexed) {
          expectReadable(
            palette.icon,
            palette.background,
            minimum: 3,
            what: 'meal icon $i',
          );
        }
        expectReadable(colors.star, colors.surface, minimum: 3, what: 'star');
      });

      test('buttons, pills, navigation bar and links', () {
        expectReadable(colors.onCta, colors.cta, what: 'CTA');
        expectReadable(colors.onTonal, colors.tonal, what: 'tonal');
        expectReadable(colors.onHeroTile, colors.heroTile, what: 'photo tile');
        expectReadable(colors.onSelected, colors.selected, what: 'pill');
        expectReadable(colors.ink, colors.surfaceAlt, what: 'unselected pill');
        expectReadable(colors.navActive, colors.navBar, what: 'open tab');
        expectReadable(colors.navInactive, colors.navBar, what: 'tab icon');
        expectReadable(colors.snackAction, colors.cta, what: 'undo button');
      });

      test('text on the camera area, whatever the picture shows', () {
        expectReadable(colors.onCamera, colors.camera, what: 'camera');
        // The hint pill and the torch button lie on the picture: check the
        // worst cases, a white and a black picture.
        for (final picture in [const Color(0xFFFFFFFF), colors.camera]) {
          expectReadable(
            colors.onCamera,
            over(colors.cameraScrim, picture),
            what: 'on the camera scrim',
          );
        }
      });

      test('"Alle Daten löschen" in the rating colours', () {
        expectReadable(colors.ratingHigh, colors.surface, what: 'title');
        expectReadable(colors.ratingHigh, colors.ratingHighBg, what: 'icon');
      });
    });
  }

  group('theme', () {
    for (final (brightness, style) in [
      (Brightness.light, DarkStyle.sky),
      for (final style in DarkStyle.values) (Brightness.dark, style),
    ]) {
      test('uses the tokens and Plus Jakarta Sans ($brightness, $style)', () {
        final theme = buildTheme(brightness, darkStyle: style);
        final colors = theme.extension<AppColors>()!;
        expect(
          colors,
          brightness == Brightness.light
              ? AppColors.light
              : darkColorsFor(style),
        );
        expect(theme.bottomSheetTheme.backgroundColor, colors.sheet);
        expect(theme.colorScheme.primary, colors.brand);
        expect(theme.colorScheme.surface, colors.surface);
        expect(theme.textTheme.bodyMedium!.fontFamily, appFontFamily);
        expect(appFontFamily, 'Plus Jakarta Sans');
        expect(theme.textTheme.headlineMedium!.fontSize, 30);
        expect(theme.textTheme.headlineMedium!.fontWeight, FontWeight.w800);
        expect(theme.textTheme.headlineSmall!.fontSize, 26);
        expect(theme.textTheme.labelSmall!.fontSize, 11);
        // Main buttons use the CTA colours.
        final filled = theme.filledButtonTheme.style!;
        expect(filled.backgroundColor!.resolve({}), colors.cta);
        expect(filled.foregroundColor!.resolve({}), colors.onCta);
        // iOS-style page transitions everywhere.
        for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
          expect(
            theme.pageTransitionsTheme.builders[platform].runtimeType
                .toString(),
            'CupertinoPageTransitionsBuilder',
          );
        }
      });
    }

    test('the dark theme blends smoothly from the light one', () {
      final halfway = AppColors.light.lerp(AppColors.darkSky, 0.5);
      expect(halfway.mealPalettes, hasLength(6));
      expect(halfway.background, isNot(AppColors.light.background));
      expect(
        AppColors.light.lerp(AppColors.darkSky, 1).ink,
        AppColors.darkSky.ink,
      );
      expect(
        AppColors.darkGlass.lerp(AppColors.darkSky, 1).moon,
        AppColors.darkSky.moon,
      );
    });

    test('light mode keeps its look: night and moon as before', () {
      const light = AppColors.light;
      expect(light.moon, light.inkMuted);
      expect(light.ringNight.withValues(alpha: 1), light.inkMuted);
      expect(light.ringNight.a, closeTo(0.5, 0.01));
      expect(light.ringGlow.a, 0);
      expect(light.sheet, light.surface);
    });
  });

  test('the font licence is on the licence page', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerAppLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final font = entries.where((e) => e.packages.contains(appFontFamily));
    expect(font, isNotEmpty);
    expect(
      font.first.paragraphs.map((p) => p.text).join(' '),
      contains('SIL OPEN FONT LICENSE'),
    );
  });
}
