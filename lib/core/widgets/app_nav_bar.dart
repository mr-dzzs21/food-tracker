import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../motion.dart';
import '../theme/app_surfaces.dart';
import '../theme/app_theme.dart';
import 'press_scale.dart';

/// One tab of the [AppNavBar].
@immutable
class AppNavDestination {
  const AppNavDestination({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// The app's own bottom navigation bar (replaces Material's NavigationBar):
/// a pill that floats 18 px above the bottom edge (and the safe area).
///
/// Every tab shows its icon with its name below; the open tab in the full
/// text colour, the others muted. In the middle sits the round green "+"
/// ([onAdd]): adding food is the most frequent action, so it is one tap
/// away on every tab, right under the thumb (the owner wanted it in the
/// middle). The first half of [destinations] goes left of it, the rest
/// right of it.
///
/// Use it as `Scaffold.bottomNavigationBar`: the page then ends above it.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.addLabel,
    required this.onAdd,
  });

  final List<AppNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Screen reader label and tooltip of the "+" ("Essen hinzufügen").
  final String addLabel;
  final VoidCallback onAdd;

  /// Height of the bar.
  static const double height = 64;

  /// Space between the bar and the screen edges.
  static const double margin = 18;

  /// Diameter of the green "+".
  static const double addSize = 50;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // On a photo or sky: frosted glass (the only live blur on the screen).
    final frosted = context.appSurfaces.backdrop != BackdropKind.solid;
    final half = (destinations.length + 1) ~/ 2;
    Widget tab(int index) => Expanded(
      child: _NavItem(
        destination: destinations[index],
        selected: index == selectedIndex,
        onTap: () {
          if (index != selectedIndex) Haptics.tap();
          onSelected(index);
        },
      ),
    );
    // The labels grow with the text size, but only up to 1.4×: the bar
    // keeps its height (iOS does not scale tab labels at all).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: margin),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: margin),
          child: _Frosted(
            frosted: frosted,
            radius: height / 2,
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              decoration: BoxDecoration(
                color: frosted
                    ? colors.navBar.withValues(alpha: 0.78)
                    : colors.navBar,
                borderRadius: BorderRadius.circular(height / 2),
                boxShadow: colors.navShadow,
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < half; i++) tab(i),
                  Expanded(
                    child: Center(
                      child: _AddButton(
                        label: addLabel,
                        onTap: () {
                          Haptics.light();
                          onAdd();
                        },
                      ),
                    ),
                  ),
                  for (var i = half; i < destinations.length; i++) tab(i),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final foreground = selected ? colors.navActive : colors.navInactive;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: destination.label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(destination.icon, color: foreground, size: 22),
            const SizedBox(height: 3),
            // A long name (or large text) shrinks instead of overflowing.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                destination.label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round green "+" in the middle of the bar. A soft glow pulses around
/// it now and then (only with ambient motion, see [AmbientMotion]).
class _AddButton extends StatefulWidget {
  const _AddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmbientMotion.of(context)) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            // A ring of light that grows and fades in the first half.
            final t = (_pulse.value * 2).clamp(0.0, 1.0);
            return DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  if (_pulse.isAnimating && t < 1)
                    BoxShadow(
                      color: colors.cta.withValues(alpha: 0.45 * (1 - t)),
                      spreadRadius: 10 * t,
                    ),
                ],
              ),
              child: child,
            );
          },
          child: PressScale(
            child: Material(
              color: colors.cta,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                excludeFromSemantics: true,
                onTap: widget.onTap,
                child: SizedBox.square(
                  dimension: AppNavBar.addSize,
                  child: Icon(Icons.add_rounded, color: colors.onCta, size: 30),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Blurs what lies behind [child] (clipped to its round shape) when
/// [frosted]; otherwise just [child].
class _Frosted extends StatelessWidget {
  const _Frosted({
    required this.frosted,
    required this.radius,
    required this.child,
  });

  final bool frosted;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!frosted) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: child,
      ),
    );
  }
}
