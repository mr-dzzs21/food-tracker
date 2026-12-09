import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// The kcal bars of the "Statistik" tab: one bar per day (week, month) or
/// per week (three months), the label below each bar, optionally the value
/// above it, and – with a goal – a dashed goal line.
///
/// All bars have the same calm green – also above the goal (no red, no
/// warning). The bar of today (or of this week) has the green gradient of
/// the calorie ring. Every bar can be tapped ([onTap]) and is its own button
/// for screen readers ([semantics]).
class StatsBars extends StatelessWidget {
  const StatsBars({
    super.key,
    required this.values,
    required this.labels,
    required this.semantics,
    this.valueLabels,
    this.goal,
    this.highlightIndex,
    this.onTap,
  });

  /// kcal of each bar; `null` when nothing was logged.
  final List<double?> values;

  /// Below each bar ("Mo", "15", "46"); an empty text leaves it blank.
  final List<String> labels;

  /// Above each bar ("1.850"), or `null` for no values (many thin bars).
  final List<String>? valueLabels;

  /// What a screen reader says for each bar.
  final List<String> semantics;

  /// Daily goal in kcal, or `null` (no goal line).
  final double? goal;

  /// Today's bar (or this week's), `null` when it is not in the period.
  final int? highlightIndex;

  /// A bar was tapped.
  final ValueChanged<int>? onTap;

  /// Height of the drawing. Text is outside of it, so a fixed height is fine
  /// also with large text sizes.
  static const double chartHeight = 160;

  /// Opacity of the other bars (the highlighted one is solid).
  static const double barAlpha = 0.35;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final small = theme.textTheme.labelSmall!.copyWith(color: colors.inkMuted);
    Widget row(List<String> texts, {required bool above}) => Row(
      children: [
        for (final (index, text) in texts.indexed)
          Expanded(
            // Shrinks "1.850" instead of overflowing at large text sizes.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                maxLines: 1,
                style: index == highlightIndex
                    ? small.copyWith(
                        color: colors.brand,
                        fontWeight: FontWeight.w800,
                      )
                    : small.copyWith(
                        fontWeight: above ? FontWeight.w700 : null,
                      ),
              ),
            ),
          ),
      ],
    );

    return Column(
      children: [
        if (valueLabels case final labels?) ...[
          ExcludeSemantics(child: row(labels, above: true)),
          const SizedBox(height: Spacing.xs),
        ],
        SizedBox(
          height: chartHeight,
          width: double.infinity,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: StatsBarsPainter(
                    values: [for (final value in values) value ?? 0],
                    goal: goal,
                    highlightIndex: highlightIndex,
                    barColor: colors.brand.withValues(alpha: barAlpha),
                    highlightColors: [colors.ringStart, colors.ringEnd],
                    trackColor: colors.track,
                    goalColor: colors.inkMuted,
                  ),
                ),
              ),
              // One tap area and screen-reader button per bar.
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < values.length; index++)
                      Expanded(
                        child: Semantics(
                          button: onTap != null,
                          label: semantics[index],
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onTap == null ? null : () => onTap!(index),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.s),
        ExcludeSemantics(child: row(labels, above: false)),
      ],
    );
  }
}

/// Draws the bars of [StatsBars]. Public so tests can check the colours.
class StatsBarsPainter extends CustomPainter {
  const StatsBarsPainter({
    required this.values,
    required this.goal,
    required this.highlightIndex,
    required this.barColor,
    required this.highlightColors,
    required this.trackColor,
    required this.goalColor,
  });

  /// kcal of each bar (0 when nothing was logged).
  final List<double> values;

  /// Daily goal in kcal, or `null` (no goal line).
  final double? goal;

  /// The bar of today or this week, `null` when not in the period.
  final int? highlightIndex;

  final Color barColor;

  /// The highlighted bar: a gradient from the first colour (bottom) to the
  /// second (top).
  final List<Color> highlightColors;

  /// The thin line at the bottom of each bar, so empty ones stay visible.
  final Color trackColor;
  final Color goalColor;

  /// Free space above the highest bar or the goal line, as a fraction.
  static const double _headroom = 0.1;
  static const double _trackHeight = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    // Thin bars (a month) need relatively less space between them.
    final barWidth = math.min(slot * (values.length > 14 ? 0.7 : 0.6), 32.0);
    final top = [goal ?? 0, ...values].reduce(math.max) * (1 + _headroom);

    for (final (index, value) in values.indexed) {
      final left = index * slot + (slot - barWidth) / 2;
      final radius = Radius.circular(math.min(barWidth / 3, 8));
      // Track first: a day without entries shows only this line.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            left,
            size.height - _trackHeight,
            barWidth,
            _trackHeight,
          ),
          const Radius.circular(_trackHeight / 2),
        ),
        Paint()..color = trackColor,
      );
      if (top <= 0 || value <= 0) continue;
      // At least the track's height, so tiny values are still visible.
      final height = math.max(size.height * value / top, _trackHeight);
      // Round tops only; the bottom stands on the track.
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, size.height - height, barWidth, height),
          topLeft: radius,
          topRight: radius,
          bottomLeft: const Radius.circular(_trackHeight / 2),
          bottomRight: const Radius.circular(_trackHeight / 2),
        ),
        _barPaint(
          index == highlightIndex,
          Rect.fromLTWH(left, size.height - height, barWidth, height),
        ),
      );
    }

    final goalKcal = goal;
    if (goalKcal != null && goalKcal > 0 && top > 0) {
      _drawDashedLine(canvas, size.width, size.height * (1 - goalKcal / top));
    }
  }

  Paint _barPaint(bool highlighted, Rect bar) {
    if (!highlighted) return Paint()..color = barColor;
    return Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: highlightColors,
      ).createShader(bar);
  }

  void _drawDashedLine(Canvas canvas, double width, double y) {
    const dash = 6.0;
    const gap = 4.0;
    final paint = Paint()
      ..color = goalColor
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(StatsBarsPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      oldDelegate.goal != goal ||
      oldDelegate.highlightIndex != highlightIndex ||
      oldDelegate.barColor != barColor ||
      !listEquals(oldDelegate.highlightColors, highlightColors) ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.goalColor != goalColor;
}
