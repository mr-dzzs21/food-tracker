import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/dark_style.dart';
import '../../core/widgets/app_backdrop.dart';
import '../../core/widgets/pill_choices.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';

/// The name of [style] ("Abendhimmel").
String darkStyleName(DarkStyle style, AppLocalizations l10n) => switch (style) {
  DarkStyle.glass => l10n.darkStyleGlass,
  DarkStyle.colorful => l10n.darkStyleColorful,
  DarkStyle.sky => l10n.darkStyleSky,
};

/// "Darstellung": like the system, light or dark, and which of the three
/// dark designs – each as a small live preview. Every tap applies at once.
Future<void> showAppearanceSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => const _AppearanceSheet(),
);

class _AppearanceSheet extends ConsumerWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final style = ref.watch(darkStyleProvider).value ?? defaultDarkStyle;

    Future<void> chooseStyle(DarkStyle chosen) async {
      unawaited(HapticFeedback.selectionClick());
      await ref.read(darkStyleProvider.notifier).set(chosen);
      // Chosen while the app is light: show it.
      if (mode == ThemeMode.light) {
        await ref.read(themeModeProvider.notifier).set(ThemeMode.dark);
      }
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.l, 0, Spacing.l, Spacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.profileTheme, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: Spacing.l),
            PillChoices<ThemeMode>(
              choices: [
                PillChoice(l10n.settingSystem, ThemeMode.system),
                PillChoice(l10n.themeLight, ThemeMode.light),
                PillChoice(l10n.themeDark, ThemeMode.dark),
              ],
              selected: mode,
              onSelected: (chosen) =>
                  unawaited(ref.read(themeModeProvider.notifier).set(chosen)),
            ),
            const SizedBox(height: Spacing.xl),
            Text(l10n.appearanceDarkStyle, style: theme.textTheme.titleSmall),
            const SizedBox(height: Spacing.xs),
            Text(
              l10n.appearanceDarkStyleHint,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.m),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, option) in DarkStyle.values.indexed) ...[
                  if (index > 0) const SizedBox(width: Spacing.s),
                  Expanded(
                    child: _StyleTile(
                      style: option,
                      selected: option == style,
                      onTap: () => unawaited(chooseStyle(option)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One dark design: its live preview and its name, a ring and a check
/// when it is the chosen one.
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final DarkStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final name = darkStyleName(style, l10n);
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? l10n.darkStyleSelected(name) : name,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            AnimatedContainer(
              duration: shortAnimationDuration,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.l + 3),
                border: Border.all(
                  color: selected ? colors.brand : colors.border,
                  width: 2.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.l),
                child: AspectRatio(
                  aspectRatio: 0.62,
                  child: DarkStylePreview(style: style),
                ),
              ),
            ),
            const SizedBox(height: Spacing.s),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: colors.brand,
                  ),
                  const SizedBox(width: Spacing.xs),
                ],
                Flexible(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A tiny "Heute" in [style]: the backdrop, a ring, the three macro cards
/// and a meal – drawn with the real theme of that design.
class DarkStylePreview extends StatelessWidget {
  const DarkStylePreview({super.key, required this.style, this.light = false});

  final DarkStyle style;

  /// Shows the light design instead (the onboarding offers it too).
  final bool light;

  static final _themes = {
    for (final style in DarkStyle.values)
      style: buildTheme(Brightness.dark, darkStyle: style),
  };
  static final _light = buildTheme(Brightness.light);

  @override
  Widget build(BuildContext context) => Theme(
    data: light ? _light : _themes[style]!,
    child: Builder(
      builder: (context) {
        final colors = context.appColors;
        final surfaces = context.appSurfaces;
        final meal = colors.mealPalettes[1];
        Widget card(CardTone tone, {double height = 16, Widget? child}) =>
            Container(
              height: height,
              decoration: surfaces.cardDecoration(tone, radius: 5),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: child,
            );
        return AppBackdrop(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: surfaces.cardDecoration(CardTone.hero, radius: 8),
                  child: SizedBox.square(
                    dimension: 36,
                    child: CustomPaint(painter: _MiniRing(colors)),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (final (index, tone) in const [
                      CardTone.protein,
                      CardTone.carbs,
                      CardTone.fat,
                    ].indexed) ...[
                      if (index > 0) const SizedBox(width: 3),
                      Expanded(child: card(tone)),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                card(
                  CardTone.neutral,
                  height: 20,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: meal.background,
                      gradient: surfaces.mealIcon(meal),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _MiniRing extends CustomPainter {
  _MiniRing(this.colors);

  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect.deflate(2),
      math.pi * 0.75,
      math.pi * 1.5,
      false,
      paint..color = colors.track,
    );
    paint.shader = LinearGradient(colors: [colors.ringStart, colors.ringEnd])
        .createShader(rect);
    canvas.drawArc(
      rect.deflate(2),
      math.pi * 0.75,
      math.pi * 0.9,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_MiniRing oldDelegate) => oldDelegate.colors != colors;
}
