import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/icon_square.dart';
import '../../../l10n/app_localizations.dart';

/// The card "Erinnerungen einschalten?" on the Today tab: offered once the
/// user logs food (asked in context, not at app start). [onTurnOn] asks the
/// system for permission; the user can close the card for good
/// ([onDismiss]).
class ReminderPrompt extends StatelessWidget {
  const ReminderPrompt({
    super.key,
    required this.onTurnOn,
    required this.onDismiss,
  });

  final VoidCallback onTurnOn;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    return AppCard(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Spacing.m,
        Spacing.m,
        Spacing.xs,
        Spacing.m,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: IconSquare(
              icon: Icons.notifications_active_rounded,
              background: colors.tonal,
              foreground: colors.onTonal,
              size: 40,
              iconSize: 22,
            ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Spacing.s),
                Text(
                  l10n.todayRemindersCardTitle,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  l10n.todayRemindersCardText,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.s),
                TonalButton(
                  label: l10n.todayRemindersCardButton,
                  onPressed: onTurnOn,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            color: colors.inkMuted,
            tooltip: l10n.todayGoalCardDismiss,
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
