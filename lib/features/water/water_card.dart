import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/pill_choices.dart';
import '../../l10n/app_localizations.dart';
import 'water_repository.dart';

/// Most glasses the card shows in its row; a bigger goal still counts.
const _maxGlasses = 12;

/// The calm blue of water: the meal palette that is blue.
MealPalette _waterPalette(AppColors colors) => colors.mealPalettes[4];

/// "Wasser" on "Heute": the water of [day] as a row of glasses that fill
/// with an animation ([WaterGlass]; tap a glass to fill up to it, tap the
/// last full one to empty it, the next empty one shows a "+"),
/// "1,25 / 2 L", "−" and "+ 250 ml". Reaching the goal shows a quiet
/// "Tagesziel erreicht"; more is never marked as too much. The ⚙ opens
/// goal and glass size.
class WaterCard extends ConsumerWidget {
  const WaterCard({super.key, required this.day});

  /// The day shown on "Heute" (`yyyy-MM-dd`).
  final String day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final palette = _waterPalette(colors);
    final locale = l10n.localeName;
    final ml = ref.watch(waterOfDayProvider(day)).value ?? 0;
    final goal = ref.watch(waterGoalProvider).value ?? defaultWaterGoalMl;
    final glass = ref.watch(waterGlassProvider).value ?? defaultWaterGlassMl;
    final repository = ref.read(waterRepositoryProvider);
    final glasses = (goal / glass).ceil().clamp(1, _maxGlasses);
    final full = (ml / glass).floor().clamp(0, glasses);
    final reached = ml >= goal;

    // Something to feel: a light tap for more water, a firmer one when the
    // goal is reached, a soft click for less.
    void feel(int target) {
      if (target < ml) {
        unawaited(HapticFeedback.selectionClick());
      } else if (target > ml) {
        unawaited(
          ml < goal && target >= goal
              ? HapticFeedback.mediumImpact()
              : HapticFeedback.lightImpact(),
        );
      }
    }

    void setTo(int value) {
      feel(value.clamp(0, maxWaterMlPerDay));
      unawaited(repository.set(day, value));
    }

    void add(int delta) {
      feel((ml + delta).clamp(0, maxWaterMlPerDay));
      unawaited(repository.add(day, delta));
    }

    return AppCard(
      tone: CardTone.water,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconSquare(
                icon: Icons.water_drop_rounded,
                background: palette.background,
                foreground: palette.icon,
                gradient: context.appSurfaces.mealIcon(palette),
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Text(l10n.waterTitle, style: theme.textTheme.titleSmall),
              ),
              Semantics(
                label: l10n.waterSemantics(
                  formatLitres(ml, locale),
                  formatLitres(goal, locale),
                ),
                excludeSemantics: true,
                child: Text(
                  l10n.waterAmountOfGoal(
                    formatLitres(ml, locale),
                    formatLitres(goal, locale),
                  ),
                  style: theme.textTheme.titleSmall!.copyWith(
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
              RoundIconButton(
                icon: Icons.tune_rounded,
                tooltip: l10n.waterSettingsTitle,
                iconSize: 20,
                background: colors.surfaceAlt,
                foreground: colors.inkMuted,
                onPressed: () => showWaterSettingsSheet(context),
              ),
            ],
          ),
          const SizedBox(height: Spacing.s),
          // The buttons below say the same for screen readers.
          ExcludeSemantics(
            child: Wrap(
              children: [
                for (var index = 0; index < glasses; index++)
                  WaterGlass(
                    key: ValueKey('water-glass-$index'),
                    fill: ((ml - index * glass) / glass).clamp(0.0, 1.0),
                    showPlus: index == (ml / glass).ceil() && ml < goal,
                    onTap: () => setTo(
                      index + 1 == full ? index * glass : (index + 1) * glass,
                    ),
                    // A small "plop" when the water arrives at the top.
                    onFilled: () => unawaited(HapticFeedback.selectionClick()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.s),
          Row(
            children: [
              RoundIconButton(
                icon: Icons.remove_rounded,
                tooltip: l10n.waterRemove(
                  formatInputNumber(glass.toDouble(), locale),
                ),
                background: colors.surfaceAlt,
                onPressed: ml == 0 ? null : () => add(-glass),
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: reached
                    ? Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: context.appSurfaces.accentOf(palette),
                          ),
                          const SizedBox(width: Spacing.xs),
                          Flexible(
                            child: Text(
                              l10n.waterGoalReached,
                              style: theme.textTheme.bodyMedium!.copyWith(
                                color: colors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              TonalButton(
                icon: Icons.add_rounded,
                label: l10n.waterAdd(
                  formatInputNumber(glass.toDouble(), locale),
                ),
                onPressed: ml >= maxWaterMlPerDay ? null : () => add(glass),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One glass of the row, drawn as a tumbler that fills with water.
///
/// A change of [fill] (0 = empty, 1 = full) lets the water rise or sink
/// with a small wave on its surface that calms down as it arrives; at rest
/// nothing moves. The next empty glass shows a "+". Without animations
/// (reduce motion) the water is simply there.
class WaterGlass extends StatelessWidget {
  const WaterGlass({
    super.key,
    required this.fill,
    required this.onTap,
    this.showPlus = false,
    this.onFilled,
  });

  /// How full the glass is: 0–1.
  final double fill;
  final bool showPlus;
  final VoidCallback onTap;

  /// Called when the water has risen to full (not on the first build).
  final VoidCallback? onFilled;

  static const _duration = Duration(milliseconds: 750);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final palette = _waterPalette(colors);
    final calm = MediaQuery.disableAnimationsOf(context);
    return InkResponse(
      onTap: onTap,
      radius: 24,
      child: SizedBox(
        width: 40,
        height: 52,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: fill),
          duration: calm ? Duration.zero : _duration,
          curve: Curves.easeOutCubic,
          onEnd: fill >= 1 ? onFilled : null,
          builder: (context, level, child) => CustomPaint(
            painter: _GlassPainter(
              level: level,
              // The surface waves while the water still moves.
              wave: (fill - level).abs().clamp(0.0, 1.0),
              water: context.appSurfaces.accentOf(palette),
              outline: level > 0
                  ? context.appSurfaces.accentOf(palette)
                  : colors.track,
              highlight: colors.surface,
            ),
            child: child,
          ),
          child: showPlus
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: colors.inkMuted,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({
    required this.level,
    required this.wave,
    required this.water,
    required this.outline,
    required this.highlight,
  });

  final double level;
  final double wave;
  final Color water;
  final Color outline;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    // A tumbler: wider at the top, rounded at the bottom.
    final w = size.width;
    final h = size.height;
    final top = h * 0.12;
    final bottom = h * 0.92;
    final glass = Path()
      ..moveTo(w * 0.14, top)
      ..lineTo(w * 0.86, top)
      ..lineTo(w * 0.76, bottom - 4)
      ..quadraticBezierTo(w * 0.75, bottom, w * 0.70, bottom)
      ..lineTo(w * 0.30, bottom)
      ..quadraticBezierTo(w * 0.25, bottom, w * 0.24, bottom - 4)
      ..close();

    if (level > 0) {
      // A full glass keeps a little room below the rim.
      final surface = bottom - (bottom - top) * 0.86 * level;
      final amplitude = 3.5 * wave;
      final phase = level * math.pi * 6;
      final water = Path()..moveTo(0, surface);
      for (var x = 0.0; x <= w; x += 2) {
        water.lineTo(
          x,
          surface + math.sin(x / w * math.pi * 2 + phase) * amplitude,
        );
      }
      water
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas
        ..save()
        ..clipPath(glass);
      canvas.drawPath(
        water,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [this.water.withValues(alpha: 0.55), this.water],
          ).createShader(Rect.fromLTRB(0, surface, w, bottom)),
      );
      // A soft light on the left side of the glass.
      canvas.drawLine(
        Offset(w * 0.30, top + 6),
        Offset(w * 0.33, bottom - 6),
        Paint()
          ..color = highlight.withValues(alpha: 0.35)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }
    canvas.drawPath(
      glass,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.level != level ||
      old.wave != wave ||
      old.water != water ||
      old.outline != outline ||
      old.highlight != highlight;
}

/// "Wasser einstellen": daily goal and glass size.
Future<void> showWaterSettingsSheet(BuildContext context) =>
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _WaterSettingsSheet(),
    );

class _WaterSettingsSheet extends ConsumerWidget {
  const _WaterSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    final goal = ref.watch(waterGoalProvider).value ?? defaultWaterGoalMl;
    final glass = ref.watch(waterGlassProvider).value ?? defaultWaterGlassMl;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.waterSettingsTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Spacing.l),
            Text(l10n.waterGoalLabel, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.s),
            PillChoices<int>(
              choices: [
                for (final ml in waterGoalChoicesMl)
                  PillChoice(l10n.waterLitres(formatLitres(ml, locale)), ml),
              ],
              selected: goal,
              onSelected: (ml) =>
                  unawaited(ref.read(waterGoalProvider.notifier).set(ml)),
            ),
            const SizedBox(height: Spacing.s),
            Text(l10n.waterGoalHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.l),
            Text(l10n.waterGlassLabel, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.s),
            PillChoices<int>(
              choices: [
                for (final ml in waterGlassChoicesMl)
                  PillChoice(
                    l10n.waterMl(formatInputNumber(ml.toDouble(), locale)),
                    ml,
                  ),
              ],
              selected: glass,
              onSelected: (ml) =>
                  unawaited(ref.read(waterGlassProvider.notifier).set(ml)),
            ),
          ],
        ),
      ),
    );
  }
}
