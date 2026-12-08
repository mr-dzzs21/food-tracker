import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';

/// The small "KI-Schätzung" pill: the values of this food are the AI's
/// estimate, not checked data. Used in the food search and on the KI-Foto
/// review screen.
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
