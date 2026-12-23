import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A dot on a food with its name and kcal beside it, for a [Stack] over a
/// photo: the dot sits on [at], the label right of it ([right]) or left.
///
/// With several foods, [pill] says where the name goes instead, so that no
/// name covers another; a thin line then leads from the dot to it.
class FoodLabel extends StatelessWidget {
  const FoodLabel({
    super.key,
    required this.name,
    required this.kcal,
    required this.at,
    required this.width,
    required this.right,
    required this.shown,
    this.pill,
    this.dotOnly = false,
  });

  final String name;
  final String kcal;
  final Offset at;
  final double width;
  final bool right;

  /// 0 = not yet, 1 = there (a little over 1 while popping up).
  final double shown;

  /// The place of the name on the photo; `null` = right beside the dot.
  final Rect? pill;

  /// No room for the name: the dot alone.
  final bool dotOnly;

  static const pillKey = ValueKey('food-label-pill');
  static const _dot = 14.0;
  static const _padding = EdgeInsets.symmetric(horizontal: 10, vertical: 6);

  static TextSpan _text(BuildContext context, String name, String kcal) =>
      TextSpan(
        style: Theme.of(context).textTheme.labelMedium!.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w800,
        ),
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
      );

  /// The size of the name with [kcal], and the name shortened with "…" when
  /// it would be wider than [maxWidth].
  static ({Size size, String name}) measure(
    BuildContext context, {
    required String name,
    required String kcal,
    required double maxWidth,
  }) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    Size sizeOf(String text) {
      painter
        ..text = _text(context, text, kcal)
        ..layout();
      // One pixel of air: rounding must never cut the last letter.
      return Size(
        painter.width.ceilToDouble() + _padding.horizontal + 1,
        painter.height.ceilToDouble() + _padding.vertical,
      );
    }

    var shortened = name;
    var size = sizeOf(name);
    for (
      var length = name.characters.length - 1;
      size.width > maxWidth && length > 0;
      length--
    ) {
      shortened = '${name.characters.take(length).toString().trimRight()}…';
      size = sizeOf(shortened);
    }
    painter.dispose();
    return (size: size, name: shortened);
  }

  @override
  Widget build(BuildContext context) {
    if (shown <= 0) return const SizedBox.shrink();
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
    if (dotOnly) {
      return Positioned(
        left: at.dx - _dot / 2,
        top: at.dy - _dot / 2,
        child: Opacity(opacity: shown.clamp(0.0, 1.0), child: dot),
      );
    }
    final label = Container(
      key: pillKey,
      padding: _padding,
      decoration: BoxDecoration(
        color: const Color(0xE0101614),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text.rich(_text(context, name, kcal), maxLines: 1),
    );
    if (pill case final pill?) {
      return Positioned.fill(
        child: Opacity(
          opacity: shown.clamp(0.0, 1.0),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _Leader(from: at, to: pill),
                ),
              ),
              Positioned(
                left: at.dx - _dot / 2,
                top: at.dy - _dot / 2,
                child: Transform.scale(scale: 0.6 + 0.4 * shown, child: dot),
              ),
              Positioned.fromRect(
                rect: pill,
                child: Transform.scale(scale: 0.6 + 0.4 * shown, child: label),
              ),
            ],
          ),
        ),
      );
    }
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: right
          ? [dot, const SizedBox(width: 6), label]
          : [label, const SizedBox(width: 6), dot],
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

/// The thin line from the dot to the nearest edge of its name.
class _Leader extends CustomPainter {
  const _Leader({required this.from, required this.to});

  final Offset from;
  final Rect to;

  @override
  void paint(Canvas canvas, Size size) {
    final end = Offset(
      from.dx.clamp(to.left + 8, to.right - 8),
      from.dy.clamp(to.top, to.bottom),
    );
    canvas.drawLine(
      from,
      end,
      Paint()
        ..color = const Color(0xE6FFFFFF)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Leader oldDelegate) =>
      oldDelegate.from != from || oldDelegate.to != to;
}

/// Places one name per dot in [box] so that no name covers another or a dot,
/// each as close to its dot as possible (beside it when there is room).
/// `null` = no room left (very many foods or very large text): the dot alone,
/// the name is in the list below the photo.
List<Rect?> placeFoodLabels({
  required List<Offset> dots,
  required List<Size> sizes,
  required Size box,
}) {
  const edge = 6.0, gap = 4.0, beside = 13.0, step = 4.0;
  final placed = List<Rect?>.filled(dots.length, null);
  final marks = [
    for (final dot in dots) Rect.fromCircle(center: dot, radius: 9),
  ];
  final order = [for (var i = 0; i < dots.length; i++) i]
    ..sort((a, b) => dots[a].dy.compareTo(dots[b].dy));
  for (final i in order) {
    final dot = dots[i];
    final Size(:width, :height) = sizes[i];
    if (width > box.width - 2 * edge) continue;
    final rightFirst = dot.dx < box.width * 0.55;
    // Other dots stay visible if possible; only then may a name cover them.
    for (final avoidDots in [true, false]) {
      Rect? best;
      var bestCost = double.infinity;
      for (var top = edge; top + height <= box.height - edge; top += step) {
        final away = (top + height / 2 - dot.dy).abs();
        if (away >= bestCost) continue;
        for (final (left, extra) in [
          (dot.dx + beside, rightFirst ? 0.0 : 6.0),
          (dot.dx - beside - width, rightFirst ? 6.0 : 0.0),
          (dot.dx - width / 2, 3.0),
        ]) {
          final x = left.clamp(edge, box.width - edge - width);
          final rect = Rect.fromLTWH(x, top, width, height);
          final cost = away + extra + (x - left).abs() / 2;
          if (cost >= bestCost || rect.overlaps(marks[i])) continue;
          final room = rect.inflate(gap);
          if (placed.any((other) => other != null && other.overlaps(room))) {
            continue;
          }
          if (avoidDots && marks.any((mark) => mark.overlaps(rect))) continue;
          best = rect;
          bestCost = cost;
        }
      }
      if (best != null) {
        placed[i] = best;
        break;
      }
    }
  }
  return placed;
}
