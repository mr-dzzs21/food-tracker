import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/theme/app_surfaces.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/core/widgets/app_card.dart';
import 'package:food_tracker/core/widgets/icon_square.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_test.dart' show contrastRatio, over;

// Cards in the dark designs: see-through or tinted by what they show
// (protein, water …). Text on them must stay readable wherever they lie.

void main() {
  group('AppSurfaces', () {
    test('light: white cards with the soft shadow, plain meal icons', () {
      const surfaces = AppSurfaces.light;
      expect(surfaces.backdrop, BackdropKind.solid);
      final card = surfaces.cardDecoration(
        CardTone.protein,
        radius: 20,
        shadow: AppColors.light.cardShadow,
      );
      expect(card.color, AppColors.light.surface);
      expect(card.gradient, isNull);
      expect(card.border, isNull);
      expect(card.boxShadow, AppColors.light.cardShadow);
      expect(surfaces.mealIcon(AppColors.light.mealPalettes.first), isNull);
    });

    test('each dark style has its backdrop', () {
      expect(
        surfacesFor(Brightness.dark, DarkStyle.glass).backdrop,
        BackdropKind.photo,
      );
      expect(
        surfacesFor(Brightness.dark, DarkStyle.colorful).backdrop,
        BackdropKind.solid,
      );
      expect(
        surfacesFor(Brightness.dark, DarkStyle.sky).backdrop,
        BackdropKind.sky,
      );
      for (final style in DarkStyle.values) {
        expect(surfacesFor(Brightness.light, style), AppSurfaces.light);
      }
    });

    test('Abendhimmel: tinted cards with a fine edge, vivid meal icons', () {
      const surfaces = AppSurfaces.sky;
      final card = surfaces.cardDecoration(CardTone.protein, radius: 20);
      expect(card.gradient, isA<LinearGradient>());
      expect(card.border, isNotNull);
      expect(
        surfaces.cardDecoration(CardTone.neutral, radius: 20).gradient,
        isNull,
      );
      expect(
        surfaces.mealIcon(AppColors.darkSky.mealPalettes.first),
        isA<LinearGradient>(),
      );
    });

    test('drawings use the bright colour where meal icons are vivid', () {
      final water = AppColors.darkSky.mealPalettes[4];
      expect(AppSurfaces.sky.accentOf(water), water.background);
      final light = AppColors.light.mealPalettes[4];
      expect(AppSurfaces.light.accentOf(light), light.icon);
    });

    test('switching styles snaps halfway (no half photo, half sky)', () {
      expect(AppSurfaces.glass.lerp(AppSurfaces.sky, 0.4), AppSurfaces.glass);
      expect(AppSurfaces.glass.lerp(AppSurfaces.sky, 0.6), AppSurfaces.sky);
    });

    test('text stays readable on every card of every dark style', () {
      for (final style in DarkStyle.values) {
        final colors = darkColorsFor(style);
        final surfaces = surfacesFor(Brightness.dark, style);
        final behind = surfaces.lightestBackdrop;
        for (final tone in CardTone.values) {
          final card = surfaces.cardDecoration(tone, radius: 20);
          final top = card.gradient == null
              ? card.color!
              : (card.gradient! as LinearGradient).colors.first;
          final bottom = over(top, behind);
          for (final (what, text) in [
            ('ink', colors.ink),
            ('muted', colors.inkMuted),
          ]) {
            expect(
              contrastRatio(text, bottom),
              greaterThanOrEqualTo(4.5),
              reason: '$what on $tone card ($style)',
            );
          }
        }
      }
    });
  });

  group('widgets', () {
    Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, darkStyle: DarkStyle.sky),
        themeMode: ThemeMode.dark,
        darkTheme: buildTheme(Brightness.dark, darkStyle: DarkStyle.sky),
        home: Scaffold(body: Center(child: child)),
      ),
    );

    BoxDecoration? decorationWithGradient(WidgetTester tester) {
      for (final box in tester.widgetList<DecoratedBox>(
        find.byType(DecoratedBox),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration && decoration.gradient != null) {
          return decoration;
        }
      }
      return null;
    }

    testWidgets('AppCard takes the tint of its tone', (tester) async {
      await pump(
        tester,
        const AppCard(tone: CardTone.water, child: Text('Wasser')),
      );
      expect(decorationWithGradient(tester), isNotNull);
      expect(find.text('Wasser'), findsOneWidget);
    });

    testWidgets('IconSquare paints a gradient when given one', (tester) async {
      await pump(
        tester,
        const IconSquare(
          icon: Icons.water_drop_rounded,
          background: Color(0xFF9AD8FF),
          foreground: Color(0xFF04193A),
          gradient: LinearGradient(
            colors: [Color(0xFF9AD8FF), Color(0xFF3F86F0)],
          ),
        ),
      );
      expect(decorationWithGradient(tester), isNotNull);
    });
  });
}
