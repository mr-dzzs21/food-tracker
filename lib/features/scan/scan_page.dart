import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/search_field.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_view.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../products/product_repository.dart';
import '../products/widgets/food_tile.dart';
import 'widgets/barcode_scanner_view.dart';

/// Tab "Scannen": camera, text search and recently viewed products.
///
/// The camera does not start by itself: the camera area shows "Zum Scannen
/// tippen" until the user taps it (the owner found a camera that is always
/// on annoying). Leaving the tab turns it off again.
///
/// A scanned barcode opens the product page. The camera stops while that
/// page is open and starts again when the user comes back (see
/// [BarcodeScannerView]) – scanning one product after another needs no new
/// tap.
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends ConsumerState<ScanPage> {
  final _search = TextEditingController();

  /// The user tapped "Zum Scannen tippen" (and has not left the tab since).
  bool _cameraOn = false;

  /// A product page opened by the scanner covers this page. Then the camera
  /// stays on for the next product.
  bool _scannedProductOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab, or a page this tab did not open from the camera, hides
    // this page (TickerMode off): the camera goes off. build() follows, so
    // no setState is needed here.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible) {
      // Back here: the scanned product's page is closed – also when its
      // future never completes (go_router drops it on pushReplacement,
      // e.g. "Selbst eintragen").
      _scannedProductOpen = false;
    } else if (!_scannedProductOpen) {
      _cameraOn = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openProduct(String code) async {
    _scannedProductOpen = true;
    try {
      await context.push<void>(Routes.product(code));
    } finally {
      _scannedProductOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scanner = ref.watch(scannerViewProvider);
    final recent = ref.watch(recentlyViewedFoodsProvider);

    return Scaffold(
      appBar: PageHeader(title: l10n.tabScan, large: true),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
              child: SizedBox(
                // About half of the screen for the camera, the rest stays
                // for the search and the list.
                height: constraints.maxHeight * 0.45,
                child: CameraArea(
                  child: _cameraOn
                      ? scanner(_openProduct)
                      : _StartCameraButton(
                          onPressed: () => setState(() => _cameraOn = true),
                        ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: Spacing.xl),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Spacing.l,
                      Spacing.l,
                      Spacing.l,
                      0,
                    ),
                    child: SearchField(
                      controller: _search,
                      hintText: l10n.searchFieldHint,
                      onSubmitted: (query) =>
                          context.push(Routes.search(query)),
                    ),
                  ),
                  SectionHeader(l10n.scanRecentlyViewedTitle),
                  switch (recent) {
                    AsyncData(value: final foods) when foods.isEmpty =>
                      StatusView(
                        icon: Icons.history_rounded,
                        title: l10n.scanRecentlyViewedEmpty,
                        compact: true,
                      ),
                    AsyncData(value: final foods) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.l,
                      ),
                      child: CardGroup(
                        children: [
                          for (final food in foods)
                            FoodTile.food(
                              food,
                              onTap: () => context.push(Routes.food(food.id)),
                            ),
                        ],
                      ),
                    ),
                    AsyncError() => StatusView(
                      icon: Icons.error_outline_rounded,
                      title: l10n.errorGeneric,
                      actionLabel: l10n.actionRetry,
                      onAction: () =>
                          ref.invalidate(recentlyViewedFoodsProvider),
                      compact: true,
                    ),
                    _ => const SizedBox.shrink(),
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The camera area before the camera runs: one big button, "Zum Scannen
/// tippen".
class _StartCameraButton extends StatelessWidget {
  const _StartCameraButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: colors.camera,
      child: InkWell(
        onTap: onPressed,
        child: Semantics(
          button: true,
          excludeSemantics: true,
          label: l10n.scanTapToStart,
          hint: l10n.scanTapToStartHint,
          // Scrollable when large text needs more room than the area has.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 56,
                        color: colors.onCamera,
                      ),
                      const SizedBox(height: Spacing.m),
                      Text(
                        l10n.scanTapToStart,
                        style: textTheme.titleMedium!.copyWith(
                          color: colors.onCamera,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        l10n.scanTapToStartHint,
                        style: textTheme.bodySmall!.copyWith(
                          color: colors.onCamera.withValues(alpha: 0.75),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
