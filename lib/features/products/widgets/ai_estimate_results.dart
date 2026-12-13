import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/card_list.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../estimate/food_estimate.dart';
import '../../estimate/food_estimator.dart';
import '../../photo/ai_consent.dart';
import '../../pro/paywall_page.dart';
import '../product_repository.dart';
import 'food_result_row.dart';

/// "Mit KI schätzen" at the end of the search results, for foods no list
/// knows (bakery items without a barcode, like "Börekstange").
///
/// First only a small card with the button and a note on what leaves the
/// phone – nothing is sent before the tap. Then a loading indicator, and the
/// section "KI-Schätzung" with the AI's typical variants (or a friendly
/// error). Tapping a variant stores it as an AI estimate
/// (`FoodSource.aiEstimate`) and opens it with [onOpenFood]; next time the
/// search finds it on the device.
///
/// Show it only when there is an estimator ([foodEstimatorProvider]) and
/// [query] is a valid search term ([estimateQueryText]). The answer is kept
/// per term and language ([foodEstimateProvider]).
class AiEstimateResults extends ConsumerWidget {
  const AiEstimateResults({
    super.key,
    required this.query,
    required this.onOpenFood,
    this.chain,
  });

  /// The search term, already cleaned ([estimateQueryText]).
  final String query;

  /// The restaurant chain the term names ("McDonald's",
  /// [restaurantChainIn]): the card then asks about the chain.
  final String? chain;

  /// Called with the id of the stored food.
  final ValueChanged<int> onOpenFood;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = foodEstimateProvider((
      query: query,
      languageCode: l10n.localeName,
    ));
    // Nothing goes to the AI without the user's permission.
    Future<void> start() async {
      if (!await ensureAiConsent(context, ref) || !context.mounted) return;
      unawaited(ref.read(provider.notifier).start());
    }

    Future<void> open(EstimatedFood food) async {
      final id = await ref
          .read(productRepositoryProvider)
          .saveAiEstimateFood(
            name: food.name,
            isLiquid: food.isLiquid,
            nutrients: food.per100,
            servingSize: food.portionGrams,
            servingLabel: food.portionName,
          );
      if (context.mounted) onOpenFood(id);
    }

    final state = ref.watch(provider);
    if (state == null) {
      return _Prompt(chain: chain, onPressed: () => unawaited(start()));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.estimateSectionTitle),
        switch (state) {
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
                child: CardGroup(
                  children: [
                    for (final food in value.foods)
                      FoodResultRow.estimate(
                        food,
                        l10n: l10n,
                        onTap: () => unawaited(open(food)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l + Spacing.xs,
                  Spacing.s,
                  Spacing.l,
                  0,
                ),
                child: Text(
                  l10n.estimateResultNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          AsyncError(:final error) => _ErrorView(
            failure: error is FoodEstimateFailure
                ? error
                : const EstimateServerError(),
            onRetry: start,
          ),
          _ => const _Loading(),
        },
      ],
    );
  }
}

/// "Nicht das Richtige dabei?" with the button and the privacy note.
class _Prompt extends StatelessWidget {
  const _Prompt({required this.chain, required this.onPressed});

  final String? chain;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.xl, Spacing.l, 0),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chain == null
                  ? l10n.estimatePromptTitle
                  : l10n.estimateChainTitle(chain!),
              style: theme.textTheme.titleSmall,
            ),
            if (chain != null) ...[
              const SizedBox(height: Spacing.xs),
              Text(l10n.estimateChainText, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: Spacing.m),
            TonalButton(
              onPressed: onPressed,
              icon: Icons.auto_awesome_rounded,
              label: l10n.estimateButton,
            ),
            const SizedBox(height: Spacing.s),
            Text(l10n.estimatePrivacyNote, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.xl),
    child: Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: Spacing.m),
        Text(
          AppLocalizations.of(context).estimateLoading,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// The message for a failed estimate, with "Nochmal versuchen" where that
/// can help.
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.failure, required this.onRetry});

  final FoodEstimateFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StatusView(
      icon: switch (failure) {
        EstimateOffline() => Icons.cloud_off_rounded,
        EstimateNotFood() => Icons.search_off_rounded,
        EstimateDailyLimit() ||
        EstimateNetworkLimit() ||
        EstimateBudgetExhausted() => Icons.hourglass_empty_rounded,
        EstimateProRequired() => Icons.workspace_premium_rounded,
        EstimateServerError() => Icons.error_outline_rounded,
      },
      title: foodEstimateFailureMessage(failure, l10n),
      actionLabel: switch (failure) {
        EstimateProRequired() => l10n.proGetPro,
        _ when failure.canRetry => l10n.actionRetry,
        _ => null,
      },
      onAction: switch (failure) {
        EstimateProRequired() => () => openPaywall(context),
        _ when failure.canRetry => onRetry,
        _ => null,
      },
      compact: true,
    );
  }
}
