import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/links.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/eating_disorder_help.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../l10n/app_localizations.dart';
import '../photo/meal_recognizer.dart';
import '../products/basic_foods.dart';

/// About the app: version, licences, data source, disclaimers, help.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final version = ref.watch(appVersionProvider);

    final colors = context.appColors;

    return Scaffold(
      appBar: PageHeader(title: l10n.aboutTitle),
      body: ListView(
        padding: const EdgeInsets.only(top: Spacing.s, bottom: Spacing.xxl),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: AppCard(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                children: [
                  ExcludeSemantics(
                    child: IconSquare(
                      icon: Icons.eco_rounded,
                      background: colors.tonal,
                      foreground: colors.onTonal,
                      size: 64,
                      iconSize: 36,
                      radius: Radii.button,
                    ),
                  ),
                  const SizedBox(height: Spacing.m),
                  Text(
                    l10n.appTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: Spacing.xs),
                  Text(
                    l10n.aboutVersion(version),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          _Section(
            title: l10n.aboutLegalTitle,
            children: [
              _LinkButton(
                icon: Icons.privacy_tip_rounded,
                label: l10n.aboutPrivacyPolicy,
                onPressed: () =>
                    openLink(context, privacyPolicyUri(l10n.localeName)),
              ),
              _LinkButton(
                icon: Icons.description_rounded,
                label: l10n.aboutLegalNotice,
                onPressed: () => openLink(context, legalNoticeUri),
              ),
            ],
          ),
          _Section(
            title: l10n.aboutOpenSource,
            children: [
              Text(l10n.aboutOpenSourceText),
              _LinkButton(
                icon: Icons.code_rounded,
                label: l10n.aboutSourceCode,
                onPressed: () => openLink(context, Uri.parse(repositoryUrl)),
              ),
            ],
          ),
          // Required by the licences: Open Food Facts (ODbL / CC BY-SA, also
          // for the typical values made from its products) and the BLS
          // (CC BY 4.0: source, licence and what was changed).
          _Section(
            title: l10n.aboutDataSourceTitle,
            children: [
              Text(l10n.aboutDataSourceText),
              _LinkButton(
                icon: Icons.open_in_new_rounded,
                label: l10n.aboutOpenOff,
                onPressed: () =>
                    openLink(context, Uri.https('world.openfoodfacts.org')),
              ),
              const SizedBox(height: Spacing.m),
              Text(l10n.aboutBlsText),
              _LinkButton(
                icon: Icons.open_in_new_rounded,
                label: l10n.blsOpenWebsite,
                onPressed: () => openLink(context, blsWebsite),
              ),
              _LinkButton(
                icon: Icons.description_rounded,
                label: l10n.aboutBlsLicence,
                onPressed: () => openLink(context, ccByLicence),
              ),
              const SizedBox(height: Spacing.m),
              Text(l10n.aboutUsdaText),
              const SizedBox(height: Spacing.s),
              Text(l10n.aboutOffAveragesText),
              const SizedBox(height: Spacing.s),
              Text(l10n.aboutFoodPicturesText),
            ],
          ),
          _Section(
            title: l10n.aboutNotesTitle,
            children: [
              Text(l10n.disclaimerShort),
              const SizedBox(height: Spacing.s),
              Text(l10n.disclaimerGoals),
            ],
          ),
          _Section(
            title: l10n.aboutPrivacyTitle,
            children: [
              Text(l10n.aboutPrivacyText),
              // Only builds with an AI can send meal photos.
              if (ref.watch(mealRecognizerProvider).isAvailable) ...[
                const SizedBox(height: Spacing.s),
                Text(l10n.aboutPrivacyPhotoText),
              ],
            ],
          ),
          _Section(
            title: l10n.helpEdTitle,
            children: const [EatingDisorderHelp(showTitle: false)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.xl,
              Spacing.l,
              0,
            ),
            child: TonalButton(
              large: true,
              icon: Icons.description_rounded,
              label: l10n.aboutLicenses,
              onPressed: () => showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
                applicationVersion: version,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled white card with text (and links) in it.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CardSection(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// A link below a text, aligned with the text's start.
class _LinkButton extends StatelessWidget {
  const _LinkButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Spacing.xs),
    child: TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
      ),
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    ),
  );
}
