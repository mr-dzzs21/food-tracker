import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A dot on a food with its name and kcal beside it, for a [Stack] over a
/// photo: the dot sits on [at], the label right of it ([right]) or left.
///
/// With several foods, [pill] says where around the dot the name goes, so
/// that no name covers another (see [placeFoodLabels]).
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
          if (kcal.isNotEmpty)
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

/// One name per food for a photo, ready for [FoodLabel].
typedef PlacedFoodLabel = ({String name, String kcal, Rect? pill});

/// Places the names of [foods] on a photo of the size [box]: each right at
/// its own dot, none over another name or another food's dot.
///
/// With few foods that is the name and its kcal. When they would not fit,
/// all labels become shorter together: first without the kcal and without
/// what follows a comma ("Hähnchenstücke, paniert"), then narrower. The full
/// names and the kcal are in the list below the photo. A `null` pill means
/// there is no room at all (very many foods or very large text).
List<PlacedFoodLabel> placeFoodLabels(
  BuildContext context, {
  required List<({String name, String kcal, Offset at})> foods,
  required Size box,
}) {
  final dots = [for (final food in foods) food.at];
  const steps = [
    (withKcal: true, share: 0.62, all: true),
    (withKcal: false, share: 0.5, all: true),
    (withKcal: false, share: 0.36, all: true),
    (withKcal: false, share: 0.27, all: true),
    (withKcal: false, share: 0.27, all: false),
  ];
  for (final (:withKcal, :share, :all) in steps) {
    final texts = [
      for (final food in foods)
        FoodLabel.measure(
          context,
          name: withKcal ? food.name : food.name.split(',').first.trim(),
          kcal: withKcal ? food.kcal : '',
          maxWidth: box.width * share,
        ),
    ];
    final pills = _arrange(
      dots,
      [for (final text in texts) text.size],
      box,
      all: all,
    );
    if (pills == null) continue;
    return [
      for (final (i, text) in texts.indexed)
        (name: text.name, kcal: withKcal ? foods[i].kcal : '', pill: pills[i]),
    ];
  }
  return const [];
}

/// How far [dot] is from the nearest edge of [pill] (0 = inside it).
double _distance(Rect pill, Offset dot) =>
    (Offset(
              dot.dx.clamp(pill.left, pill.right),
              dot.dy.clamp(pill.top, pill.bottom),
            ) -
            dot)
        .distance;

/// Picks one of the places around each dot, so that no name is in the way of
/// another. The food with the fewest free places goes next; when one has none
/// left, the choice before it is taken back. With [all], the answer is `null`
/// unless every food gets a place; without it, a food may stay without one.
List<Rect?>? _arrange(
  List<Offset> dots,
  List<Size> sizes,
  Size box, {
  required bool all,
}) {
  const edge = 4.0, beside = 11.0, gap = 2.0;
  final places = [
    for (var i = 0; i < dots.length; i++)
      _placesAround(i, dots, sizes[i], box, edge: edge, beside: beside),
  ];
  final chosen = List<Rect?>.filled(dots.length, null);
  // Enough for a full table, and never a noticeable wait.
  var tries = 3000;

  bool place(Set<int> open) {
    if (open.isEmpty) return true;
    late int next;
    List<Rect>? free;
    for (final i in open) {
      final options = [
        for (final pill in places[i])
          if (!chosen.any(
            (other) => other?.overlaps(pill.inflate(gap)) ?? false,
          ))
            pill,
      ];
      if (free == null || options.length < free.length) {
        next = i;
        free = options;
      }
    }
    final rest = {...open}..remove(next);
    if (free!.isEmpty) return !all && place(rest);
    for (final pill in free) {
      if (tries-- <= 0) return false;
      chosen[next] = pill;
      if (place(rest)) return true;
      chosen[next] = null;
    }
    return false;
  }

  return place({for (var i = 0; i < dots.length; i++) i}) ? chosen : null;
}

/// The places for a name of the size [size] around dot [i], best first: beside
/// it, then above and below it, then diagonal.
List<Rect> _placesAround(
  int i,
  List<Offset> dots,
  Size size,
  Size box, {
  required double edge,
  required double beside,
}) {
  final Size(:width, :height) = size;
  final maxLeft = box.width - edge - width;
  if (maxLeft < edge) return const [];
  final dot = dots[i];
  final right = dot.dx + beside, left = dot.dx - beside - width;
  final above = dot.dy - beside - height, below = dot.dy + beside;
  final middle = dot.dy - height / 2;
  final sides = dot.dx < box.width * 0.55 ? [right, left] : [left, right];
  return [
    for (final (x, y) in [
      for (final x in sides) (x, middle),
      // Above and below, the name may slide along the dot.
      for (final part in [0.5, 0.3, 0.7, 0.1, 0.9]) ...[
        ((dot.dx - width * part).clamp(edge, maxLeft).toDouble(), above),
        ((dot.dx - width * part).clamp(edge, maxLeft).toDouble(), below),
      ],
      for (final x in sides) ...[
        (x, middle - height * 0.4),
        (x, middle + height * 0.4),
      ],
      // A little further away, when a neighbour's name needs the room.
      for (final part in [0.5, 0.3, 0.7, 0.1, 0.9]) ...[
        ((dot.dx - width * part).clamp(edge, maxLeft).toDouble(), above - 5),
        ((dot.dx - width * part).clamp(edge, maxLeft).toDouble(), below + 5),
      ],
    ])
      if (Rect.fromLTWH(x, y, width, height) case final pill
          when pill.left >= edge &&
              pill.right <= box.width - edge &&
              pill.top >= edge &&
              pill.bottom <= box.height - edge &&
              dots.indexed.every(
                (other) =>
                    other.$1 == i ||
                    // Clearly the name of this food, not of a neighbour. For
                    // close neighbours as near is enough; two dots almost on
                    // one spot only must stay visible.
                    _distance(pill, other.$2) >
                        switch ((other.$2 - dot).distance) {
                          < 22 => 5,
                          < 40 => _distance(pill, dot) - 1,
                          _ => _distance(pill, dot) + 1,
                        },
              ))
        pill,
  ];
}
