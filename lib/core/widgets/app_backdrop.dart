import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/app_surfaces.dart';
import '../theme/app_theme.dart';

/// The blurred, darkened food photo of "Glas & Foto" (made from
/// meal_photo_tile.jpg; brightest channel at most #A0, see
/// .notes/design/dunkel/blur.swift and cap.swift).
const backdropPhotoAsset = 'assets/images/backdrop_glass.jpg';

/// What lies behind a page: the page colour, the blurred photo under a dark
/// veil, or the evening sky with stars ([AppSurfaces.backdrop]). Opaque, so
/// one page never shines through another.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return switch (context.appSurfaces.backdrop) {
      BackdropKind.solid => ColoredBox(color: colors.background, child: child),
      BackdropKind.photo => ColoredBox(
        color: colors.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              backdropPhotoAsset,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
            // At least 72 % of the dark green: text on the see-through cards
            // stays readable on the brightest part of the photo.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xB8050C09),
                    Color(0xCC050C09),
                    Color(0xEB040907),
                  ],
                ),
              ),
            ),
            child,
          ],
        ),
      ),
      BackdropKind.sky => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2B2457),
              Color(0xFF1A1B40),
              Color(0xFF0D1224),
              Color(0xFF070A13),
            ],
            stops: [0, 0.3, 0.65, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [const StarField(), child],
        ),
      ),
    };
  }
}

/// The iOS page slide, with each page on its own [AppBackdrop].
class BackdropPageTransitionsBuilder extends PageTransitionsBuilder {
  const BackdropPageTransitionsBuilder();

  static const _cupertino = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // The first page of a tab lies on the backdrop of the tab bar's page;
    // every other page brings its own, so the page below never shows.
    final firstOfTab =
        route.isFirst &&
        route.navigator != Navigator.of(context, rootNavigator: true);
    return _cupertino.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      firstOfTab ? child : AppBackdrop(child: child),
    );
  }
}

/// A few stars in the upper part of the sky that slowly twinkle (still when
/// the system asks for reduced motion, or without [AmbientMotion]).
class StarField extends StatefulWidget {
  const StarField({super.key});

  @override
  State<StarField> createState() => StarFieldState();
}

class StarFieldState extends State<StarField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _twinkle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  /// Whether the stars are twinkling now (for tests).
  bool get twinkling => _twinkle.isAnimating;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  void _update() {
    final move = AmbientMotion.of(context);
    if (move && !_twinkle.isAnimating) {
      _twinkle.repeat();
    } else if (!move && _twinkle.isAnimating) {
      _twinkle.stop();
    }
  }

  @override
  void dispose() {
    _twinkle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _update();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _StarPainter(_twinkle)),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.twinkle) : super(repaint: twinkle);

  final Animation<double> twinkle;

  /// Position (share of the width and of the upper 40 % of the height),
  /// radius and phase of each star.
  static const _stars = [
    (0.10, 0.06, 1.0, 0.0),
    (0.31, 0.15, 0.8, 0.35),
    (0.54, 0.04, 1.0, 0.7),
    (0.77, 0.12, 0.8, 0.15),
    (0.90, 0.28, 1.0, 0.55),
    (0.20, 0.36, 0.7, 0.85),
    (0.66, 0.38, 0.7, 0.25),
    (0.44, 0.27, 0.6, 0.6),
    (0.05, 0.52, 0.6, 0.45),
    (0.84, 0.58, 0.7, 0.9),
    (0.36, 0.66, 0.5, 0.1),
    (0.60, 0.74, 0.6, 0.65),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFFFFFFF);
    final height = size.height * 0.4;
    for (final (x, y, radius, phase) in _stars) {
      final wave = math.sin((twinkle.value + phase) * 2 * math.pi);
      paint.color = Color.fromRGBO(255, 255, 255, 0.45 + 0.4 * wave.abs());
      canvas.drawCircle(Offset(x * size.width, y * height), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => false;
}
