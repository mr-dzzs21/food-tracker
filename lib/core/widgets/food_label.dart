import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A dot on a food with its name and kcal beside it, for a [Stack] over a
/// photo: the dot sits on [at], the label right of it ([right]) or left.
class FoodLabel extends StatelessWidget {
  const FoodLabel({
    super.key,
    required this.name,
    required this.kcal,
    required this.at,
    required this.width,
    required this.right,
    required this.shown,
  });

  final String name;
  final String kcal;
  final Offset at;
  final double width;
  final bool right;

  /// 0 = not yet, 1 = there (a little over 1 while popping up).
  final double shown;

  static const _dot = 14.0;

  @override
  Widget build(BuildContext context) {
    if (shown <= 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final brand = context.appColors.brand;
    final dot = Container(
      width: _dot,
      height: _dot,
      decoration: BoxDecoration(
        color: brand,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFFFFF), width: 2.5),
        boxShadow: [
          BoxShadow(color: brand.withValues(alpha: 0.7), blurRadius: 10),
        ],
      ),
    );
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE0101614),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: name),
            TextSpan(
              text: '  $kcal',
              style: const TextStyle(
                color: Color(0xB3FFFFFF),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        maxLines: 1,
        style: theme.textTheme.labelMedium!.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: right
          ? [dot, const SizedBox(width: 6), pill]
          : [pill, const SizedBox(width: 6), dot],
    );
    return Positioned(
      top: at.dy,
      left: right ? at.dx - _dot / 2 : null,
      right: right ? null : width - at.dx - _dot / 2,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: Opacity(
          opacity: shown.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.6 + 0.4 * shown,
            alignment: right ? Alignment.centerLeft : Alignment.centerRight,
            child: row,
          ),
        ),
      ),
    );
  }
}
