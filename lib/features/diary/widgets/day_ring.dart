import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../diary_repository.dart';
import '../meal_style.dart';

/// One meal on the [DayRing]: the meal and when it was eaten.
@immutable
class RingMeal {
  const RingMeal({required this.slot, required this.minute});

  final MealSlot slot;

  /// Minutes after midnight (0–1439).
  final int minute;
}

/// The meals of [day] that have entries, each at the time its first entry
/// was logged, sorted by time.
///
/// An entry logged on another day than [day] (a day filled in later) says
/// nothing about when it was eaten: its meal then sits at a usual time
/// ([_usualMinute]).
List<RingMeal> ringMealsOf(List<DayEntry> entries, String day) {
  final slots = <int, MealSlot>{};
  final firstMinute = <int, int>{};
  for (final item in entries) {
    final id = item.slot.id;
    slots[id] = item.slot;
    final created = item.entry.createdAt.toLocal();
    if (dayKeyOf(created) != day) continue;
    final minute = minuteOfDay(created);
    final previous = firstMinute[id];
    if (previous == null || minute < previous) firstMinute[id] = minute;
  }
  return [
    for (final MapEntry(key: id, value: slot) in slots.entries)
      RingMeal(slot: slot, minute: firstMinute[id] ?? _usualMinute(slot)),
  ]..sort((a, b) => a.minute.compareTo(b.minute));
}

/// When a meal is usually eaten. Not its start time: that is when the app
/// starts to suggest it (breakfast from 4:00), so the meal is put an hour
/// later for the user's own meals.
int _usualMinute(MealSlot slot) => switch (slot.builtIn) {
  'breakfast' => 8 * 60,
  'lunch' => 12 * 60 + 30,
  'dinner' => 19 * 60,
  'snacks' => 15 * 60 + 30,
  _ => math.min((slot.startMinute ?? 11 * 60) + 60, 23 * 60 + 59),
};

/// The time of day as a full ring ("Tagesring"): the day from 6 to 22 o'clock
/// runs over the top, the night closes the ring at the bottom (dotted, with
/// a moon). The part of the day that is over is green, the meals sit on the
/// ring at the time they were eaten, and a dot marks "now" on today.
///
/// [center] (the kcal number) is drawn in the middle.
class DayRing extends StatelessWidget {
  const DayRing({
    super.key,
    required this.meals,
    required this.greenUntil,
    required this.now,
    required this.center,
  });

  /// The meals on the ring, sorted by time (see [ringMealsOf]).
  final List<RingMeal> meals;

  /// The day is green up to this minute after midnight: the current time on
  /// today, the whole day on past days, `null` (nothing) on future days.
  final int? greenUntil;

  /// Where the "jetzt" dot sits (minute after midnight); `null` on other days
  /// than today.
  final int? now;

  final Widget center;

  /// The day part starts and ends here (minutes after midnight).
  static const dayStart = 6 * 60;
  static const dayEnd = 22 * 60;

  /// Largest diameter of the ring box.
  static const double maxSize = 300;

  static const double strokeWidth = 9;
  static const double beadSize = 34;

  /// Room around the ring for the labels outside it ("jetzt", the hours).
  static const double labelRoom = 30;

  /// The angle of a time of day in degrees, clockwise from 12 o'clock:
  /// 2 o'clock at the bottom (180°), 14 o'clock at the top (360°). So 6
  /// o'clock lies at 240° (lower left) and 22 o'clock at 480° = 120° (lower
  /// right), and the day part is symmetric.
  static double angleOf(int minute) => 180 + (minute / 60 - 2) * 15;

  /// How far the day part (6 to 22 o'clock) reaches around the ring: 240°.
  static double get daySweepDegrees => angleOf(dayEnd) - angleOf(dayStart);

  /// [minute] as a point on a circle around [center] with [radius].
  static Offset pointAt(Offset center, double radius, int minute) {
    final radians = angleOf(minute) * math.pi / 180;
    return center +
        Offset(radius * math.sin(radians), -radius * math.cos(radians));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final theme = Theme.of(context);
    final materialL10n = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    String timeText(int minute) => materialL10n.formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      alwaysUse24HourFormat: use24h,
    );
    final labelStyle = theme.textTheme.labelMedium!.copyWith(
      color: colors.inkMuted,
      fontFeatures: tabularFigures,
    );
    // With very large text the labels inside the ring would cover the
    // number: the times are still in the meal cards and the semantics.
    final innerLabels = MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    final animate = !MediaQuery.disableAnimationsOf(context);

    final semantics = meals.isEmpty
        ? l10n.dayRingEmpty
        : l10n.dayRingMeals(
            meals
                .map(
                  (meal) => l10n.dayRingMeal(
                    mealSlotName(meal.slot, l10n),
                    timeText(meal.minute),
                  ),
                )
                .join(', '),
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final size = math.min(width, maxSize);
        final center = Offset(width / 2, size / 2);
        final radius = size / 2 - labelRoom;

        Widget at(Offset point, Widget child) => Positioned(
          left: point.dx,
          top: point.dy,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: child,
          ),
        );

        // "now" and the fixed times can coincide near 06:00 and 22:00.
        // Measure the actual labels (including AM/PM and the text scale)
        // rather than assuming a fixed minimum time between them.
        final height = size - labelRoom + 16;
        final labels = <Widget>[];
        final occupied = <Rect>[];
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        void label(String text, TextStyle style, Offset point) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
            textScaler: scaler,
          )..layout();
          final extent = painter.size;
          painter.dispose();
          if (extent.width > width) return;
          final x = point.dx.clamp(extent.width / 2, width - extent.width / 2);
          final anchor = Offset(
            x.toDouble(),
            math.max(extent.height / 2, point.dy),
          );
          final rect = Rect.fromCenter(
            center: anchor,
            width: extent.width,
            height: extent.height,
          );
          if (rect.bottom > height || occupied.any(rect.overlaps)) {
            return;
          }
          occupied.add(rect.inflate(4));
          labels.add(at(anchor, Text(text, style: style)));
        }

        final now = this.now;
        if (now != null) {
          label(
            l10n.dayRingNow,
            labelStyle.copyWith(
              color: colors.brand,
              fontWeight: FontWeight.w800,
            ),
            pointAt(center, radius + 24, now),
          );
        }
        for (final minute in const [dayStart, dayEnd]) {
          label(
            timeText(minute),
            labelStyle,
            pointAt(center, radius + 28, minute).translate(0, 9),
          );
        }
        if (innerLabels) {
          for (final meal in meals) {
            label(
              timeText(meal.minute),
              labelStyle,
              pointAt(center, radius - beadSize / 2 - 19, meal.minute),
            );
          }
        }

        // The number must not reach the time labels inside the ring.
        final innerSize = 2 * (radius - beadSize / 2 - (innerLabels ? 40 : 8));
        return Semantics(
          container: true,
          label: semantics,
          child: SizedBox(
            width: width,
            // The moon at the bottom needs less room than the labels at the
            // sides.
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: TweenAnimationBuilder<double>(
                      // The green part grows from 6 o'clock when the ring
                      // appears, later from the old value.
                      tween: Tween(
                        begin: dayStart.toDouble(),
                        end: (greenUntil ?? dayStart).toDouble(),
                      ),
                      duration: animate
                          ? springAnimationDuration
                          : Duration.zero,
                      curve: appSpringCurve,
                      builder: (context, green, _) => CustomPaint(
                        painter: DayRingPainter(
                          center: center,
                          radius: radius,
                          greenUntil: green,
                          now: now,
                          startColor: colors.ringStart,
                          endColor: colors.ringEnd,
                          trackColor: colors.track,
                          nightColor: colors.ringNight,
                          glowColor: colors.ringGlow,
                          strokeWidth: strokeWidth,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: center.dx - innerSize / 2,
                  top: center.dy - innerSize / 2,
                  width: innerSize,
                  height: innerSize,
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: this.center),
                  ),
                ),
                ExcludeSemantics(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The moon at the bottom of the night part.
                      at(
                        pointAt(center, radius, 2 * 60),
                        // The dots leave a gap for it (see DayRingPainter).
                        SizedBox.square(
                          dimension: 24,
                          child: Icon(
                            Icons.nightlight_round,
                            size: 14,
                            color: colors.moon,
                          ),
                        ),
                      ),
                      for (final (index, meal) in meals.indexed)
                        at(
                          pointAt(center, radius, meal.minute),
                          _Pop(
                            // After the green part has started to grow.
                            delay: Duration(milliseconds: 250 + 120 * index),
                            animate: animate,
                            child: _MealBead(slot: meal.slot),
                          ),
                        ),
                      ...labels,
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A meal on the ring: its icon in a small round disc, cut out of the ring
/// by a border in the card colour.
class _MealBead extends StatelessWidget {
  const _MealBead({required this.slot});

  final MealSlot slot;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: DayRing.beadSize,
      height: DayRing.beadSize,
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        shape: BoxShape.circle,
        border: Border.all(color: colors.surface, width: 3),
      ),
      child: Icon(mealIconOf(slot), size: 16, color: colors.brand),
    );
  }
}

/// Draws the ring of [DayRing]: the dotted night, the track of the day, its
/// green part and the "now" dot.
///
/// Public so tests can check what is green.
class DayRingPainter extends CustomPainter {
  const DayRingPainter({
    required this.center,
    required this.radius,
    required this.greenUntil,
    required this.now,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
    required this.nightColor,
    required this.strokeWidth,
    this.glowColor = const Color(0x00000000),
  });

  final Offset center;
  final double radius;

  /// Minute after midnight up to which the day is green (may be animated,
  /// so a double).
  final double greenUntil;
  final int? now;
  final Color startColor;
  final Color endColor;
  final Color trackColor;
  final Color nightColor;

  /// A soft glow under the green part; transparent = none.
  final Color glowColor;
  final double strokeWidth;

  /// The green part of the day, 0.0 (nothing) to 1.0 (6 to 22 o'clock).
  double get greenFraction =>
      ((greenUntil - DayRing.dayStart) / (DayRing.dayEnd - DayRing.dayStart))
          .clamp(0.0, 1.0);

  static double _canvasRadians(double degrees) =>
      (degrees - 90) * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final dayStartAngle = DayRing.angleOf(DayRing.dayStart);
    final daySweep = DayRing.daySweepDegrees;

    // The night: small dots from 22 to 6 o'clock (the next morning).
    final night = Paint()..color = nightColor;
    final nightStart = DayRing.angleOf(DayRing.dayEnd) + 5;
    final nightEnd = dayStartAngle + 360 - 5;
    final step = 8 / radius * 180 / math.pi; // one dot every 8 px
    // No dots under the moon at 2 o'clock (half its 24 px plus a dot).
    final moonAngle = DayRing.angleOf(2 * 60);
    final moonGap = 16 / radius * 180 / math.pi;
    for (var angle = nightStart; angle <= nightEnd; angle += step) {
      final fromMoon = ((angle - moonAngle) % 360 + 540) % 360 - 180;
      if (fromMoon.abs() < moonGap) continue;
      final radians = _canvasRadians(angle);
      canvas.drawCircle(
        center + Offset(math.cos(radians), math.sin(radians)) * radius,
        1.4,
        night,
      );
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      _canvasRadians(dayStartAngle),
      daySweep * math.pi / 180,
      false,
      stroke..color = trackColor,
    );

    final green = greenFraction;
    if (green > 0 && glowColor.a > 0) {
      canvas.drawArc(
        rect,
        _canvasRadians(dayStartAngle),
        daySweep * green * math.pi / 180,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 6
          ..strokeCap = StrokeCap.round
          ..color = glowColor
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    if (green > 0) {
      stroke.shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [startColor, endColor],
      ).createShader(rect);
      canvas.drawArc(
        rect,
        _canvasRadians(dayStartAngle),
        daySweep * green * math.pi / 180,
        false,
        stroke,
      );
    }

    final now = this.now;
    if (now != null) {
      final point = DayRing.pointAt(center, radius, now);
      canvas
        ..drawCircle(
          point,
          13,
          Paint()..color = endColor.withValues(alpha: 0.2),
        )
        ..drawCircle(point, 7, Paint()..color = endColor);
    }
  }

  @override
  bool shouldRepaint(DayRingPainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.radius != radius ||
      oldDelegate.greenUntil != greenUntil ||
      oldDelegate.now != now ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.nightColor != nightColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Rebuilds [builder] at the start of every minute with the current time, so
/// the "jetzt" dot and the green part move on while "Heute" is open.
class MinuteTicker extends StatefulWidget {
  const MinuteTicker({super.key, required this.now, required this.builder});

  /// Where the current time comes from (the app's clock, fixed in tests).
  final DateTime Function() now;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<MinuteTicker> createState() => _MinuteTickerState();
}

class _MinuteTickerState extends State<MinuteTicker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    final now = widget.now();
    final next = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));
    _timer = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.now());
}

/// Lets a meal bead "pop" onto the ring when it first appears: from
/// nothing, a little too big, then its size ([appSpringCurve]).
class _Pop extends StatelessWidget {
  const _Pop({required this.delay, required this.animate, required this.child});

  final Duration delay;
  final bool animate;
  final Widget child;

  static const _pop = Duration(milliseconds: 450);

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    final total = delay + _pop;
    // The delay is the first part of one animation (no timer).
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: appSpringCurve,
      ),
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}
