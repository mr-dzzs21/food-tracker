import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';

/// The ways to add food at the top of "Essen hinzufügen": the big green
/// photo tile, small tiles side by side and a full-width row.

/// The big green "Foto machen" tile with a round food photo on the right.
///
/// The photo is decoration: with very large text or on a narrow screen it is
/// left out, so the text keeps the whole width.
class PhotoActionTile extends StatelessWidget {
  const PhotoActionTile({
    super.key,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  final String title;
  final String hint;
  final VoidCallback onTap;

  static const photoAsset = 'assets/images/meal_photo_tile.jpg';

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final radius = BorderRadius.circular(Radii.card + 2);

    return Semantics(
      button: true,
      label: '$title. $hint',
      excludeSemantics: true,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showPhoto = !largeText && constraints.maxWidth >= 320;
          final photoSize = constraints.maxWidth * 0.5;
          return Material(
            color: colors.heroTile,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              excludeFromSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 164),
                child: Stack(
                  children: [
                    if (showPhoto)
                      Positioned(
                        right: -photoSize * 0.18,
                        top: -photoSize * 0.12,
                        bottom: -photoSize * 0.12,
                        width: photoSize,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Color.lerp(
                                colors.heroTile,
                                Colors.black,
                                0.35,
                              )!,
                              width: 6,
                            ),
                            image: const DecorationImage(
                              image: AssetImage(photoAsset),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        18,
                        // Clear of the photo's left edge.
                        showPhoto ? photoSize * 0.86 : 18,
                        18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: colors.onHeroTile,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.photo_camera_rounded,
                              color: colors.heroTile,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: Spacing.m),
                          Text(
                            title,
                            style: theme.textTheme.headlineSmall!.copyWith(
                              color: colors.onHeroTile,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hint,
                            style: theme.textTheme.bodyMedium!.copyWith(
                              color: colors.onHeroTile,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One way to add food: a round icon, a title and a short hint.
///
/// [wide]: a full-width row with the icon on the left and an arrow on the
/// right; otherwise a tile with the icon on top (for two side by side).
class AddActionTile extends StatelessWidget {
  const AddActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    this.wide = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);
    final iconDisc = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: colors.tonal, shape: BoxShape.circle),
      child: Icon(icon, color: colors.onTonal, size: 22),
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 2),
        Text(hint, style: theme.textTheme.bodySmall),
      ],
    );

    return Semantics(
      button: true,
      label: '$title. $hint',
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        radius: Radii.card,
        padding: const EdgeInsets.all(Spacing.l),
        child: wide
            ? Row(
                children: [
                  iconDisc,
                  const SizedBox(width: Spacing.m),
                  Expanded(child: texts),
                  Icon(Icons.chevron_right_rounded, color: colors.inkMuted),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  iconDisc,
                  const SizedBox(height: Spacing.m),
                  texts,
                ],
              ),
      ),
    );
  }
}

/// Tiles side by side with equal heights; below each other with large text
/// or on a narrow screen.
class AddActionRow extends StatelessWidget {
  const AddActionRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (largeText || constraints.maxWidth < 320) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(height: Spacing.s),
                child,
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(width: Spacing.s),
                Expanded(child: child),
              ],
            ],
          ),
        );
      },
    );
  }
}
