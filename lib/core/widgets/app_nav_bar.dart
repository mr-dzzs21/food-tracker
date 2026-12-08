import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// One tab of the [AppNavBar].
@immutable
class AppNavDestination {
  const AppNavDestination({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// The app's own bottom navigation bar (replaces Material's NavigationBar):
/// a pill with the tabs that floats 18 px above the bottom edge (and the
/// safe area), and the round green "+" ([onAdd]) on its own to the right.
///
/// Every tab shows its icon with its name below; the open tab in the full
/// text colour, the others muted. Adding food is the most frequent action,
/// so the "+" is one tap away on every tab. It is not a tab, so it sits
/// apart from them (like the separate button of the iOS tab bar).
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

  /// Diameter of the green "+": as tall as the bar.
  static const double addSize = height;

  /// Space between the pill and the "+".
  static const double gap = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // The labels grow with the text size, but only up to 1.4×: the bar
    // keeps its height (iOS does not scale tab labels at all).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: margin),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: height,
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                  decoration: BoxDecoration(
                    color: colors.navBar,
                    borderRadius: BorderRadius.circular(height / 2),
                    boxShadow: colors.navShadow,
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < destinations.length; i++)
                        Expanded(
                          child: _NavItem(
                            destination: destinations[i],
                            selected: i == selectedIndex,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: gap),
              _AddButton(label: addLabel, onTap: onAdd),
            ],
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

/// The round green "+" to the right of the tabs.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        // The same floating shadow as the pill next to it.
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: colors.navShadow,
          ),
          child: Material(
            color: colors.cta,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              excludeFromSemantics: true,
              onTap: onTap,
              child: SizedBox.square(
                dimension: AppNavBar.addSize,
                child: Icon(Icons.add_rounded, color: colors.onCta, size: 32),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
