import 'package:material_ui/material_ui.dart';

import '../theme/app_surfaces.dart';
import '../theme/app_theme.dart';

/// A white card with round corners and a soft shadow – the basic container
/// of every screen. In the dark designs it is see-through or tinted by its
/// [tone] (see [AppSurfaces]).
///
/// With [onTap] the whole card is tappable and gives press feedback: it
/// shrinks to 98 % and its shadow gets closer (no animation when the system
/// asks for reduced motion).
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Spacing.l),
    this.radius = Radii.card,
    this.color,
    this.shadow,
    this.onTap,
    this.tone = CardTone.neutral,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Another background, e.g. a tinted note (then without shadow).
  /// Defaults to the surface colour.
  final Color? color;

  /// Another shadow than the card shadow (e.g. the summary card's).
  final List<BoxShadow>? shadow;
  final VoidCallback? onTap;

  /// What the card shows; tints it in "Farbige Karten" and "Abendhimmel".
  final CardTone tone;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final borderRadius = BorderRadius.circular(widget.radius);
    final content = Padding(padding: widget.padding, child: widget.child);
    final onTap = widget.onTap;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);
    final shadow = widget.color != null
        ? null
        : _pressed
        ? colors.pressedShadow
        : widget.shadow ?? colors.cardShadow;

    // Pressed: a little smaller at once; let go: springs back.
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: duration == Duration.zero
          ? Duration.zero
          : _pressed
          ? duration
          : const Duration(milliseconds: 320),
      curve: _pressed ? Curves.easeOut : appSpringCurve,
      child: AnimatedContainer(
        duration: duration,
        decoration: widget.color == null
            ? context.appSurfaces.cardDecoration(
                widget.tone,
                radius: widget.radius,
                shadow: shadow,
              )
            : BoxDecoration(color: widget.color, borderRadius: borderRadius),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: borderRadius,
          clipBehavior: Clip.antiAlias,
          child: onTap == null
              ? content
              : InkWell(
                  onTap: onTap,
                  onHighlightChanged: (pressed) =>
                      setState(() => _pressed = pressed),
                  child: content,
                ),
        ),
      ),
    );
  }
}

/// The big card at the top of "Heute" and "Profil": radius 30, more padding
/// and a deeper shadow than an [AppCard].
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.child});

  // The summary is the main card: tinted green where cards have colours.

  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    radius: Radii.summary,
    padding: const EdgeInsets.all(18),
    shadow: context.appColors.summaryShadow,
    tone: CardTone.hero,
    child: child,
  );
}
