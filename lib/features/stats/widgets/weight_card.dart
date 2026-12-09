import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../stats_period.dart';
import 'stats_cards.dart';

/// A weight change with its sign: "−0,8", "+1,2", "±0".
String signedKg(double change, String locale) {
  final rounded = (change * 10).round() / 10;
  if (rounded == 0) return '±0';
  final number = formatKg(rounded.abs(), locale);
  return rounded < 0 ? '−$number' : '+$number';
}

/// "Gewicht": the latest weight, the change in the period, the way to the
/// target weight and a line of the weights of the period. Without any
/// weight a short invitation; "+ Gewicht eintragen" in both cases.
class WeightCard extends StatelessWidget {
  const WeightCard({
    super.key,
    required this.period,
    required this.weights,
    required this.latest,
    required this.target,
    required this.onAdd,
  });

  final StatsPeriod period;

  /// The weights of [period], oldest first.
  final List<WeightEntry> weights;

  /// The latest weight of all, `null` when none was ever entered.
  final WeightEntry? latest;

  /// Target weight in kg, `null` when none is set.
  final double? target;

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);
    final latest = this.latest;
    final target = this.target;
    final button = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TonalButton(
        label: l10n.weightAdd,
        icon: Icons.add_rounded,
        onPressed: onAdd,
      ),
    );

    if (latest == null) {
      return StatsCard(
        title: l10n.weightTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.weightEmpty, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Spacing.m),
            button,
          ],
        ),
      );
    }

    String date(String day) => DateFormat.MMMd(locale).format(parseDayKey(day));
    final lines = <String>[
      if (weights.length >= 2)
        l10n.weightChangeSince(
          signedKg(weights.last.kg - weights.first.kg, locale),
          date(weights.first.day),
        ),
      if (target != null)
        (latest.kg - target).abs() < 0.1
            ? l10n.weightTargetReached(formatKg(target, locale))
            : l10n.weightToTarget(
                formatKg((latest.kg - target).abs(), locale),
                formatKg(target, locale),
              ),
    ];

    return StatsCard(
      title: l10n.weightTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.weightKg(formatKg(latest.kg, locale)),
            style: theme.textTheme.headlineSmall!.copyWith(
              fontFeatures: tabularFigures,
            ),
          ),
          Text(l10n.weightLatestOn(date(latest.day)), style: muted),
          for (final line in lines) ...[
            const SizedBox(height: Spacing.xs),
            Text(line, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: Spacing.m),
          if (weights.isEmpty)
            Text(l10n.weightNoneInPeriod, style: muted)
          else
            Semantics(
              label: l10n.weightChartSemantics(
                [
                  for (final w in weights)
                    '${date(w.day)}: ${l10n.weightKg(formatKg(w.kg, locale))}',
                ].join(', '),
              ),
              container: true,
              excludeSemantics: true,
              child: _WeightChart(
                period: period,
                weights: weights,
                target: target,
              ),
            ),
          const SizedBox(height: Spacing.m),
          button,
        ],
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({
    required this.period,
    required this.weights,
    required this.target,
  });

  final StatsPeriod period;
  final List<WeightEntry> weights;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final days = period.days;
    final span = math.max(days.length - 1, 1);
    final points = [
      for (final w in weights) (x: days.indexOf(w.day) / span, kg: w.kg),
    ];
    final values = [for (final w in weights) w.kg, ?target];
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    // At least 2 kg high, so small changes do not look dramatic.
    if (high - low < 2) {
      final middle = (high + low) / 2;
      low = middle - 1;
      high = middle + 1;
    }
    final small = theme.textTheme.labelSmall!.copyWith(color: colors.inkMuted);
    // A fixed height: inside the card's column the height is open.
    return SizedBox(
      height: WeightChartPainter.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: WeightChartPainter.height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatKg(high, l10n.localeName), style: small),
                Text(formatKg(low, l10n.localeName), style: small),
              ],
            ),
          ),
          const SizedBox(width: Spacing.s),
          Expanded(
            child: SizedBox(
              height: WeightChartPainter.height,
              child: CustomPaint(
                painter: WeightChartPainter(
                  points: points,
                  low: low,
                  high: high,
                  target: target,
                  lineColor: colors.brand,
                  targetColor: colors.inkMuted,
                  gridColor: colors.track,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The weight line: dots for the weights, joined, and the target as a
/// dashed line. Public so tests can check what is drawn.
class WeightChartPainter extends CustomPainter {
  const WeightChartPainter({
    required this.points,
    required this.low,
    required this.high,
    required this.target,
    required this.lineColor,
    required this.targetColor,
    required this.gridColor,
  });

  static const double height = 120;

  /// x from 0 (first day of the period) to 1 (last day), and the weight.
  final List<({double x, double kg})> points;
  final double low;
  final double high;
  final double? target;
  final Color lineColor;
  final Color targetColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 6.0;
    double y(double kg) =>
        inset + (size.height - 2 * inset) * (1 - (kg - low) / (high - low));
    double x(double fraction) => inset + (size.width - 2 * inset) * fraction;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas
      ..drawLine(Offset(0, y(high)), Offset(size.width, y(high)), grid)
      ..drawLine(Offset(0, y(low)), Offset(size.width, y(low)), grid);

    final target = this.target;
    if (target != null) {
      final paint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.5;
      const dash = 6.0;
      const gap = 4.0;
      for (var dx = 0.0; dx < size.width; dx += dash + gap) {
        canvas.drawLine(
          Offset(dx, y(target)),
          Offset(math.min(dx + dash, size.width), y(target)),
          paint,
        );
      }
    }

    final offsets = [for (final p in points) Offset(x(p.x), y(p.kg))];
    if (offsets.length > 1) {
      canvas.drawPath(
        Path()..addPolygon(offsets, false),
        Paint()
          ..color = lineColor
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    final dot = Paint()..color = lineColor;
    for (final offset in offsets) {
      canvas.drawCircle(offset, 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(WeightChartPainter oldDelegate) =>
      !listEquals(oldDelegate.points, points) ||
      oldDelegate.low != low ||
      oldDelegate.high != high ||
      oldDelegate.target != target ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.targetColor != targetColor ||
      oldDelegate.gridColor != gridColor;
}
