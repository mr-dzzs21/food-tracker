import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/app_localizations.dart';

/// The user's meal photo as a rounded square.
class MealPhotoThumbnail extends StatelessWidget {
  const MealPhotoThumbnail({super.key, required this.photo, this.size = 96});

  /// The prepared JPEG.
  final Uint8List photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.input),
      child: Image.memory(
        photo,
        width: size,
        height: size,
        fit: BoxFit.cover,
        // Decode only as big as shown, not the whole photo.
        cacheWidth: pixels,
        semanticLabel: AppLocalizations.of(context).photoThumbnail,
        gaplessPlayback: true,
        // A photo that cannot be shown is no reason to stop: an empty tile.
        errorBuilder: (_, _, _) => ColoredBox(
          color: colors.surfaceAlt,
          child: SizedBox.square(dimension: size),
        ),
      ),
    );
  }
}

/// The small "Test-KI" pill: the suggestions come from the test AI, not
/// from a real one.
class TestAiBadge extends StatelessWidget {
  const TestAiBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.ratingMediumBg,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.m,
          vertical: Spacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.science_rounded, size: 16, color: colors.ratingMedium),
            const SizedBox(width: Spacing.xs),
            Flexible(
              child: Text(
                AppLocalizations.of(context).photoDemoBadge,
                style: Theme.of(context).textTheme.labelMedium!
                    .copyWith(color: colors.ratingMedium),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tinted hint with an icon, e.g. "Die KI schätzt – prüf die Mengen …".
class PhotoNote extends StatelessWidget {
  const PhotoNote({
    super.key,
    required this.icon,
    required this.text,
    this.warning = false,
  });

  final IconData icon;
  final String text;

  /// Amber instead of the calm tint: something the user must not miss.
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final background = warning ? colors.ratingMediumBg : colors.tonal;
    final iconColor = warning ? colors.ratingMedium : colors.onTonal;
    final textColor = warning ? colors.ink : colors.onTonal;
    return AppCard(
      color: background,
      padding: const EdgeInsets.all(Spacing.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, color: iconColor)),
          const SizedBox(width: Spacing.s),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// The review screen of the test AI says plainly that the suggestions have
/// nothing to do with the photo (the small "Test-KI" pill was missed in a
/// test: a burger photo got "Spaghetti" and the AI looked broken).
class TestAiNote extends StatelessWidget {
  const TestAiNote({super.key});

  @override
  Widget build(BuildContext context) => PhotoNote(
    icon: Icons.science_rounded,
    text: AppLocalizations.of(context).photoDemoReviewNote,
    warning: true,
  );
}

/// The small "KI-Schätzung" pill: the values of this food are the AI's
/// estimate, not checked data.
class AiEstimatePill extends StatelessWidget {
  const AiEstimatePill({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.ratingMediumBg,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.s, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 14, color: colors.ink),
            const SizedBox(width: Spacing.xs),
            Flexible(
              child: Text(
                AppLocalizations.of(context).aiEstimateLabel,
                style: Theme.of(context).textTheme.labelMedium!
                    .copyWith(color: colors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
