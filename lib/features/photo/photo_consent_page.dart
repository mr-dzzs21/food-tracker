import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/notice_page.dart';
import '../../core/widgets/page_header.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../goals/goals_repository.dart';

/// The consent page of KI-Foto as its own screen (opened from the Profile
/// switch). "Erlauben" stores the permission and closes the page with
/// `true`, "Nicht jetzt" closes it with `false`.
class PhotoConsentPage extends ConsumerWidget {
  const PhotoConsentPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PhotoConsentView(
      onAllow: () async {
        final navigator = Navigator.of(context);
        await ref.read(mealAiConsentProvider.notifier).allow();
        await navigator.maybePop(true);
      },
      onNotNow: () => Navigator.of(context).maybePop(false),
    );
  }
}

/// Explains in plain words what KI-Foto sends where, before the first photo
/// is sent (Apple App Review 5.1.2(i): disclose and ask before personal data
/// goes to a third-party AI; a sentence in the privacy policy is not
/// enough).
///
/// A whole page with the two choices always visible at the bottom. Nothing
/// is sent unless the user taps [onAllow].
class PhotoConsentView extends ConsumerWidget {
  const PhotoConsentView({
    super.key,
    required this.onAllow,
    required this.onNotNow,
  });

  final VoidCallback onAllow;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final restricted = ref.watch(aiAgeBlockedProvider);
    final goal = ref.watch(goalProvider);
    final blocked =
        restricted.value == true ||
        (goal.value?.age ?? aiMinimumAge) < aiMinimumAge;
    final loaded = restricted.hasValue && goal.hasValue;
    final theme = Theme.of(context);
    final points = [
      (
        Icons.cloud_upload_rounded,
        l10n.photoConsentWhoTitle,
        l10n.photoConsentWhoText,
      ),
      (
        Icons.photo_camera_rounded,
        l10n.photoConsentWhatTitle,
        l10n.photoConsentWhatText,
      ),
      (Icons.lock_rounded, l10n.photoConsentNotTitle, l10n.photoConsentNotText),
      (
        Icons.rule_rounded,
        l10n.photoConsentEstimateTitle,
        l10n.photoConsentEstimateText,
      ),
      (
        Icons.toggle_off_rounded,
        l10n.photoConsentWithdrawTitle,
        l10n.photoConsentWithdrawText,
      ),
    ];

    // On a short viewport keep both decisions reachable without making
    // the explanation disappear behind the sticky controls.
    final height = MediaQuery.sizeOf(context).height;
    final inline =
        height < 510 ||
        height < MediaQuery.textScalerOf(context).scale(16) * 21;
    final actions = BottomCtaBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (restricted.hasError || goal.hasError)
            Text(l10n.errorGeneric)
          else if (!loaded)
            const LinearProgressIndicator()
          else if (blocked)
            Text(l10n.photoConsentAgeBlock)
          else ...[
            Text(l10n.photoConsentAllowAge, style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.s),
            CtaButton(
              label: l10n.photoConsentAllow,
              icon: Icons.check_rounded,
              onPressed: onAllow,
            ),
          ],
          const SizedBox(height: Spacing.s),
          TonalButton(
            large: true,
            label: l10n.photoConsentNotNow,
            onPressed: onNotNow,
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: PageHeader(title: l10n.aiConsentHeader),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.s,
          Spacing.l,
          Spacing.xl,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.photoConsentTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: Spacing.s),
          Text(l10n.photoConsentIntro, style: theme.textTheme.bodyLarge),
          TextButton(
            onPressed: () => showNotice(context),
            child: Text(l10n.aboutPrivacyPolicy),
          ),
          const SizedBox(height: Spacing.l),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, (icon, title, text)) in points.indexed) ...[
                  if (index > 0) const SizedBox(height: Spacing.l),
                  _Point(icon: icon, title: title, text: text),
                ],
              ],
            ),
          ),
          if (inline) actions,
        ],
      ),
      bottomNavigationBar: inline ? null : actions,
    );
  }
}

/// One point of the explanation: icon, short title, one or two sentences.
class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: IconSquare(
              icon: icon,
              background: colors.tonal,
              foreground: colors.onTonal,
            ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(text, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
