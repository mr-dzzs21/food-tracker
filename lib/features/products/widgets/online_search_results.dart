import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/card_list.dart';
import '../../../core/widgets/status_view.dart';
import '../../../l10n/app_localizations.dart';
import '../off_product_mapper.dart';
import '../product_repository.dart';
import 'food_result_row.dart';

/// Open Food Facts search results for [query] ("Markenprodukte"), page by
/// page. Hits without kcal ("Kalorien unbekannt") are folded away behind a
/// small button – they are mostly half-filled entries nobody can log as
/// they are – unless no hit has kcal ([splitByKcal]).
///
/// Loads the first page when shown and one more page per tap on
/// "Mehr laden". The screens show it only for a text the user stopped typing
/// for a moment (OFF allows only a few searches per minute; the client also
/// spaces requests out and drops searches nobody needs any more). Shown
/// inside a scrolling list, so it is a plain [Column].
class OnlineSearchResults extends ConsumerStatefulWidget {
  const OnlineSearchResults({
    super.key,
    required this.query,
    required this.onOpen,
  });

  final String query;

  /// Called when the user taps a result.
  final ValueChanged<OffProduct> onOpen;

  @override
  ConsumerState<OnlineSearchResults> createState() =>
      _OnlineSearchResultsState();
}

class _OnlineSearchResultsState extends ConsumerState<OnlineSearchResults> {
  /// How many pages the user asked for so far.
  int _pageCount = 1;

  /// Whether the user opened the hits without kcal.
  bool _showWithoutKcal = false;

  @override
  void didUpdateWidget(OnlineSearchResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _pageCount = 1;
      _showWithoutKcal = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keys = [
      for (var page = 1; page <= _pageCount; page++)
        (query: widget.query, page: page, languageCode: l10n.localeName),
    ];
    // Watching every page keeps the loaded pages; only new pages load.
    final pages = [
      for (final key in keys) ref.watch(productSearchProvider(key)),
    ];

    final first = pages.first;
    if (first case AsyncError(:final error) when !first.isLoading) {
      return _ErrorView(
        error: error,
        onRetry: () => ref.invalidate(productSearchProvider(keys.first)),
      );
    }
    if (!first.hasValue) return const _Loading();

    final (:withKcal, :withoutKcal) = splitByKcal([
      for (final page in pages) ...?page.value?.products,
    ]);
    // Only hits without kcal: show them, an empty list would be worse.
    final foldable = withKcal.isNotEmpty && withoutKcal.isNotEmpty;
    final products = [
      ...withKcal,
      if (!foldable || _showWithoutKcal) ...withoutKcal,
    ];
    if (products.isEmpty) {
      return StatusView(
        icon: Icons.search_off_rounded,
        title: l10n.searchNoOnlineResults,
        message: l10n.searchNoResultsHint,
        compact: true,
      );
    }

    final last = pages.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
          child: CardGroup(
            children: [
              for (final product in products)
                FoodResultRow.offProduct(
                  product,
                  onTap: () => widget.onOpen(product),
                ),
            ],
          ),
        ),
        if (foldable)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.s),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _showWithoutKcal = !_showWithoutKcal),
                icon: Icon(
                  _showWithoutKcal
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(
                  _showWithoutKcal
                      ? l10n.searchHideWithoutKcal
                      : l10n.searchShowWithoutKcal(withoutKcal.length),
                ),
              ),
            ),
          ),
        switch (last) {
          AsyncError(:final error) when !last.isLoading => _ErrorView(
            error: error,
            onRetry: () => ref.invalidate(productSearchProvider(keys.last)),
          ),
          AsyncData(:final value) when value.hasMore => Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: Center(
              child: TonalButton(
                onPressed: () => setState(() => _pageCount++),
                icon: Icons.expand_more_rounded,
                label: l10n.searchLoadMore,
              ),
            ),
          ),
          AsyncData() => const SizedBox.shrink(),
          _ => const _Loading(),
        },
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.l + Spacing.xs,
            Spacing.s,
            Spacing.l,
            0,
          ),
          child: Text(
            l10n.productAttribution,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// The search results split into those with known kcal and those without
/// ("Kalorien unbekannt"), which cannot be logged before the user completes
/// them. The server's order (relevance) stays the same inside both groups.
({List<OffProduct> withKcal, List<OffProduct> withoutKcal}) splitByKcal(
  List<OffProduct> products,
) => (
  withKcal: [
    for (final product in products)
      if (product.nutrients.kcal != null) product,
  ],
  withoutKcal: [
    for (final product in products)
      if (product.nutrients.kcal == null) product,
  ],
);

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(Spacing.xl),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// The message for a failed search, with "Nochmal versuchen".
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = this.error;
    return StatusView(
      icon: error is Offline
          ? Icons.cloud_off_rounded
          : Icons.error_outline_rounded,
      title: error is AppFailure
          ? failureMessage(error, l10n)
          : l10n.errorGeneric,
      actionLabel: l10n.actionRetry,
      onAction: onRetry,
      compact: true,
    );
  }
}
