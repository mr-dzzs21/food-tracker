import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/links.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/pill_choices.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/day_label.dart';
import '../diary/diary_repository.dart';
import '../diary/widgets/amount_field.dart';

import 'basic_foods.dart';
import 'food_form_page.dart';
import 'food_picture.dart';
import 'food_source.dart';
import 'nutrient_format.dart';
import 'nutrients.dart';
import 'product_photo_upload.dart';
import 'product_repository.dart';
import 'simple_foods_repository.dart';
import 'widgets/food_picture_view.dart';
import 'widgets/nutrition_table.dart';
import 'widgets/rating_section.dart';

/// Product details: health rating, nutrients, portion picker and
/// "Hinzufügen" to the diary.
///
/// Opened either with a [barcode] (looked up in the cache, then at
/// Open Food Facts; [fromSearch] when it comes from a search hit, see
/// [Routes.product]) or with the [foodId] of a food already stored on the
/// device. [day] and [mealId] say where "Hinzufügen" puts the food; when they
/// are null, today and the meal that fits the time of day are used.
///
/// After "Hinzufügen" the page closes with the result `true`.
class ProductPage extends ConsumerWidget {
  const ProductPage.barcode({
    super.key,
    required String this.barcode,
    this.day,
    this.mealId,
    this.fromSearch = false,
  }) : foodId = null;

  const ProductPage.food({
    super.key,
    required int this.foodId,
    this.day,
    this.mealId,
  }) : barcode = null,
       fromSearch = false;

  final String? barcode;
  final int? foodId;
  final String? day;
  final int? mealId;
  final bool fromSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final barcode = this.barcode;
    if (barcode != null) {
      return _BarcodeLookup(
        barcode: barcode,
        day: day,
        mealId: mealId,
        fromSearch: fromSearch,
      );
    }
    // The two constructors make sure that either barcode or foodId is set.
    return _StoredFood(foodId: foodId!, day: day, mealId: mealId);
  }
}

/// Looks the barcode up (device first, then Open Food Facts).
class _BarcodeLookup extends ConsumerWidget {
  const _BarcodeLookup({
    required this.barcode,
    required this.fromSearch,
    this.day,
    this.mealId,
  });

  final String barcode;
  final bool fromSearch;
  final String? day;
  final int? mealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (
      barcode: barcode,
      languageCode: AppLocalizations.of(context).localeName,
      trusted: fromSearch,
    );
    final lookup = ref.watch(barcodeLookupProvider(key));
    return switch (lookup) {
      AsyncData(:final value) => _StoredFood(
        foodId: value.id,
        day: day,
        mealId: mealId,
      ),
      // While "Nochmal versuchen" runs, show the spinner, not the old error.
      AsyncError(:final error) when !lookup.isLoading => _FailureView(
        error: error,
        barcode: barcode,
        day: day,
        mealId: mealId,
        onRetry: () => ref.invalidate(barcodeLookupProvider(key)),
      ),
      _ => const _LoadingView(),
    };
  }
}

/// Shows a food stored on the device and follows its changes (favourite).
class _StoredFood extends ConsumerWidget {
  const _StoredFood({required this.foodId, this.day, this.mealId});

  final int foodId;
  final String? day;
  final int? mealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final food = ref.watch(foodProvider(foodId));
    return switch (food) {
      // Without calories the food cannot be logged: ask to complete it.
      AsyncData(value: final food?) when food.kcal == null => _MessageScaffold(
        icon: Icons.edit_note_rounded,
        title: l10n.failureIncomplete,
        actionLabel: l10n.productCompleteValues,
        onAction: () => context.pushReplacement(
          food.source == FoodSource.user
              ? Routes.editFood(food.id)
              : Routes.newFood(barcode: food.barcode, day: day, mealId: mealId),
        ),
      ),
      AsyncData(value: final food?) => _FoodDetails(
        food: food,
        day: day,
        mealId: mealId,
      ),
      AsyncData() => _MessageScaffold(
        icon: Icons.no_food_rounded,
        title: l10n.productGone,
      ),
      AsyncError() when !food.isLoading => _MessageScaffold(
        icon: Icons.error_outline_rounded,
        title: l10n.errorGeneric,
        actionLabel: l10n.actionRetry,
        onAction: () => ref.invalidate(foodProvider(foodId)),
      ),
      _ => const _LoadingView(),
    };
  }
}

/// What to show when the lookup failed.
class _FailureView extends StatelessWidget {
  const _FailureView({
    required this.error,
    required this.barcode,
    required this.onRetry,
    this.day,
    this.mealId,
  });

  final Object error;
  final String barcode;
  final VoidCallback onRetry;
  final String? day;
  final int? mealId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = this.error;
    // The own-food form, prefilled with the barcode. It replaces this page,
    // so "back" from the form does not return to the error.
    void openForm() => context.pushReplacement(
      Routes.newFood(barcode: barcode, day: day, mealId: mealId),
    );

    if (error is! AppFailure) {
      return _MessageScaffold(
        icon: Icons.error_outline_rounded,
        title: l10n.errorGeneric,
        actionLabel: l10n.actionRetry,
        onAction: onRetry,
      );
    }
    final message = failureMessage(error, l10n);
    return switch (error) {
      ProductNotFound() => _MessageScaffold(
        icon: Icons.search_off_rounded,
        title: message,
        actionLabel: l10n.productCreateOwn,
        onAction: openForm,
      ),
      IncompleteProduct() => _MessageScaffold(
        icon: Icons.edit_note_rounded,
        title: message,
        actionLabel: l10n.productCompleteValues,
        onAction: openForm,
      ),
      // Retrying cannot help with these two.
      NotFood() || InvalidBarcode() => _MessageScaffold(
        icon: Icons.info_outline_rounded,
        title: message,
      ),
      Offline() => _MessageScaffold(
        icon: Icons.cloud_off_rounded,
        title: message,
        actionLabel: l10n.actionRetry,
        onAction: onRetry,
      ),
      RequestTimeout() ||
      RateLimited() ||
      ServerUnavailable() => _MessageScaffold(
        icon: Icons.hourglass_empty_rounded,
        title: message,
        actionLabel: l10n.actionRetry,
        onAction: onRetry,
      ),
    };
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const PageHeader(),
    body: const Center(child: CircularProgressIndicator()),
  );
}

/// A page with only a back button and a [StatusView].
class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const PageHeader(),
    body: StatusView(
      icon: icon,
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
    ),
  );
}

// -----------------------------------------------------------------------------
// The product itself

class _FoodDetails extends ConsumerStatefulWidget {
  const _FoodDetails({required this.food, this.day, this.mealId});

  final Food food;
  final String? day;
  final int? mealId;

  @override
  ConsumerState<_FoodDetails> createState() => _FoodDetailsState();
}

class _FoodDetailsState extends ConsumerState<_FoodDetails> {
  final _amount = TextEditingController();

  /// The meal the user picked in the pills (null = not changed yet).
  int? _pickedSlotId;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // "Zuletzt angesehen" on the Scan tab.
    unawaited(ref.read(productRepositoryProvider).markViewed(widget.food.id));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Start with one portion if known, otherwise 100 g. Set here (not in
    // initState) because the number format needs the language.
    if (_amount.text.isEmpty) {
      final serving = widget.food.servingSize;
      _amount.text = formatInputNumber(
        (serving != null && serving > 0) ? serving : 100,
        AppLocalizations.of(context).localeName,
      );
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// The meal "Hinzufügen" uses: the user's choice, else the meal from the
  /// route, else the one that fits the time of day.
  MealSlot? _slotFor(List<MealSlot> slots, Clock clock) {
    final wanted = _pickedSlotId ?? widget.mealId;
    return slots.where((slot) => slot.id == wanted).firstOrNull ??
        preselectMealSlot(slots, minuteOfDay(clock.now()));
  }

  Future<void> _add({
    required MealSlot slot,
    required double amount,
    required String day,
  }) async {
    final l10n = AppLocalizations.of(context);
    // Taken before the await: the page may be gone afterwards. The root
    // ScaffoldMessenger outlives this page, so the SnackBar stays visible on
    // the page we return to.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _adding = true);
    try {
      await ref
          .read(diaryRepositoryProvider)
          .addEntry(
            food: widget.food,
            amount: amount,
            day: day,
            mealSlotId: slot.id,
          );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
    // "Heute" shows the day the entry is on (see showDayOnToday).
    if (mounted) showDayOnToday(ref, day);
    Haptics.medium();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          l10n.productAdded(mealSlotTextKey(slot), mealSlotName(slot, l10n)),
        ),
      ),
    );
    await navigator.maybePop(true);
  }

  Future<void> _openOnOff(String barcode) => openLink(
    context,
    Uri.https('world.openfoodfacts.org', '/product/$barcode'),
  );

  /// "30 g zum Mittagessen · 161 kcal" – what the sticky button will do.
  String _ctaLabel(AppLocalizations l10n, MealSlot slot, double amount) {
    final food = widget.food;
    final kcal = food.nutrients.scaled(amount).kcal;
    return l10n.productAddToMeal(
      formatAmount(amount, isLiquid: food.isLiquid, locale: l10n.localeName),
      // Built-in meals get their German article ("zum", "zu den").
      mealSlotTextKey(slot),
      mealSlotName(slot, l10n),
      kcal == null ? '–' : formatNutrientValue(Nutrient.kcal, kcal, l10n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final food = widget.food;
    final clock = ref.watch(clockProvider);
    final day = widget.day ?? todayKey(clock);
    final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
    final slot = _slotFor(slots, clock);
    final lastAmount = ref.watch(lastAmountProvider(food.id)).value;
    final amount = parseEntryAmount(_amount.text, l10n.localeName);
    final barcode = food.barcode;
    final fromOff = food.source == FoodSource.openFoodFacts && barcode != null;
    final fromBls = food.source.isFromBls;
    final fromOffAverage = food.source == FoodSource.offAverage;
    final isEstimate = food.source == FoodSource.aiEstimate;
    final canAdd = amount != null && slot != null && !_adding;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.xl),
        children: [
          _ProductHeader(food: food),
          RatingSection(food: food),
          SectionHeader(l10n.productAmountTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountField(
                    controller: _amount,
                    isLiquid: food.isLiquid,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: Spacing.s),
                  _AmountChoices(
                    food: food,
                    lastAmount: lastAmount,
                    selected: amount,
                    onSelected: (value) => setState(
                      () => _amount.text = formatInputNumber(
                        value,
                        l10n.localeName,
                      ),
                    ),
                  ),
                  if (amount != null) ...[
                    const SizedBox(height: Spacing.m),
                    _PortionSummary(nutrients: food.nutrients.scaled(amount)),
                  ],
                ],
              ),
            ),
          ),
          SectionHeader(l10n.entryMealLabel),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (slots.isNotEmpty)
                    PillChoices<int>(
                      // Visible meals, plus the chosen one if it is hidden.
                      choices: [
                        for (final s in slots)
                          if (!s.isHidden || s.id == slot?.id)
                            PillChoice(mealSlotName(s, l10n), s.id),
                      ],
                      selected: slot?.id,
                      onSelected: (id) => setState(() => _pickedSlotId = id),
                    ),
                  const SizedBox(height: Spacing.s),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: colors.inkMuted,
                      ),
                      const SizedBox(width: Spacing.s),
                      Expanded(
                        child: Text(
                          l10n.productDay(
                            dayLabel(day, today: todayKey(clock), l10n: l10n),
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          NutritionTable(food: food),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.page,
              Spacing.xl,
              Spacing.page,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fromOff) ...[
                  Text(
                    l10n.productAttribution,
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    l10n.productCorrectHint,
                    style: theme.textTheme.bodySmall,
                  ),
                  TextButton.icon(
                    onPressed: () => _openOnOff(barcode),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(l10n.productOpenOff),
                  ),
                  const SizedBox(height: Spacing.s),
                ],
                // Required by the BLS licence (CC BY 4.0): name the source.
                if (fromBls) ...[
                  Text(l10n.blsAttribution, style: theme.textTheme.bodySmall),
                  _BlsNote(food: food),
                  TextButton.icon(
                    onPressed: () => openLink(context, blsWebsite),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(l10n.blsOpenWebsite),
                  ),
                  const SizedBox(height: Spacing.s),
                ],
                // Public domain, but say where the values come from.
                if (food.source == FoodSource.simpleUsda) ...[
                  Text(l10n.usdaAttribution, style: theme.textTheme.bodySmall),
                  Text(
                    l10n.productUsdaAverages,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: Spacing.m),
                ],
                // Estimated by the AI (KI-Foto or "Mit KI schätzen"): say so.
                if (isEstimate) ...[
                  Text(
                    l10n.productAiEstimateNote,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: Spacing.m),
                ],
                // Typical values from Open Food Facts products (ODbL): name
                // the source and how many products they come from.
                if (fromOffAverage) ...[
                  Text(
                    l10n.productAttribution,
                    style: theme.textTheme.bodySmall,
                  ),
                  _OffAverageNote(food: food),
                  const SizedBox(height: Spacing.m),
                ],
                Text(
                  (fromOff || fromOffAverage)
                      ? l10n.disclaimerShort
                      : l10n.disclaimerRating,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
      // Always reachable, however far the page is scrolled.
      bottomNavigationBar: BottomCtaBar(
        child: CtaButton(
          label: (amount != null && slot != null)
              ? _ctaLabel(l10n, slot, amount)
              : l10n.actionAdd,
          icon: Icons.add_rounded,
          onPressed: canAdd
              ? () => _add(slot: slot, amount: amount, day: day)
              : null,
        ),
      ),
    );
  }
}

/// The top of the product page on the cream background: round back,
/// favourite (and edit for own foods) buttons, name, brand · package size,
/// the photo and white info chips ("pro 100 g", Nutri-Score as plain text).
class _ProductHeader extends ConsumerWidget {
  const _ProductHeader({required this.food});

  final Food food;

  /// Opens the form of an own food. Deleted there: this page closes too,
  /// instead of showing "Dieses Lebensmittel gibt es nicht mehr".
  static Future<void> _edit(BuildContext context, int id) async {
    // Taken first: this header is gone once the food is deleted.
    final router = GoRouter.of(context);
    final result = await router.push<FoodFormResult>(Routes.editFood(id));
    if (result == FoodFormResult.deleted) router.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final picture = FoodPicture.ofFood(food);
    final brand = food.brand;
    final quantity = food.quantityLabel;
    final nutriScore = food.nutriScore;
    final subtitleStyle = theme.textTheme.bodySmall;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.s,
              Spacing.xs,
              Spacing.s,
              0,
            ),
            child: Row(
              children: [
                const AppBackButton(),
                const Spacer(),
                RoundIconButton(
                  icon: food.isFavourite
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  tooltip: food.isFavourite
                      ? l10n.productFavouriteRemove
                      : l10n.productFavouriteAdd,
                  foreground: food.isFavourite ? colors.star : null,
                  onPressed: () => ref
                      .read(productRepositoryProvider)
                      .toggleFavourite(food.id),
                ),
                if (food.source == FoodSource.user)
                  RoundIconButton(
                    icon: Icons.edit_rounded,
                    tooltip: l10n.actionEdit,
                    onPressed: () => _edit(context, food.id),
                  ),
              ],
            ),
          ),
          // The big picture (pack or dish); a tap opens it full screen. A
          // brand product without photo offers "Foto hinzufügen" instead.
          if (picture != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.page,
                Spacing.s,
                Spacing.page,
                0,
              ),
              child: FoodPictureHeader(picture: picture),
            )
          else if (food.source == FoodSource.openFoodFacts &&
              food.barcode != null &&
              ref.watch(productPhotoUploaderProvider).isAvailable)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.page,
                Spacing.s,
                Spacing.page,
                0,
              ),
              child: _AddPhotoCard(foodId: food.id),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.page,
              Spacing.m,
              Spacing.page,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          food.name.isEmpty
                              ? l10n.productUnknownName
                              : food.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      if (brand != null || quantity != null) ...[
                        const SizedBox(height: Spacing.xs),
                        // Separate texts (not one string), so brand and
                        // size can wrap on their own.
                        Wrap(
                          spacing: 6,
                          children: [
                            if (brand != null)
                              Text(brand, style: subtitleStyle),
                            if (brand != null && quantity != null)
                              ExcludeSemantics(
                                child: Text('·', style: subtitleStyle),
                              ),
                            if (quantity != null)
                              Text(quantity, style: subtitleStyle),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.page,
              Spacing.m,
              Spacing.page,
              0,
            ),
            child: Wrap(
              spacing: Spacing.s,
              runSpacing: Spacing.s,
              children: [
                _InfoChip(
                  food.isLiquid ? l10n.productPer100ml : l10n.productPer100g,
                ),
                // Plain text only: no logo, no colour strip (owner
                // decision, Nutri-Score trademark rules).
                if (nutriScore != null && 'ABCDE'.contains(nutriScore))
                  _InfoChip(l10n.productNutriScore(nutriScore)),
                // Basic and simple foods have no brand: say what the values
                // are.
                if (food.source.isBundled) _InfoChip(l10n.productAverageChip),
                // Values the AI estimated, not checked data.
                if (food.source == FoodSource.aiEstimate)
                  _InfoChip(l10n.aiEstimateLabel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A brand product without photo: "Noch kein Foto" and "Foto hinzufügen"
/// (the AI checks the photo, then it goes to Open Food Facts).
class _AddPhotoCard extends StatelessWidget {
  const _AddPhotoCard({required this.foodId});

  final int foodId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconSquare(
                icon: Icons.add_a_photo_rounded,
                background: colors.tonal,
                foreground: colors.onTonal,
                size: 44,
                iconSize: 24,
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.productPhotoMissing,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      l10n.productPhotoMissingText,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.m),
          TonalButton(
            label: l10n.productPhotoAdd,
            icon: Icons.photo_camera_rounded,
            onPressed: () =>
                unawaited(GoRouter.of(context).push(Routes.foodPhoto(foodId))),
          ),
        ],
      ),
    );
  }
}

/// "Durchschnitt aus 23 Produkten von Open Food Facts." for a simple food
/// with typical values; the number comes from the bundled list.
class _OffAverageNote extends ConsumerWidget {
  const _OffAverageNote({required this.food});

  final Food food;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = food.externalId;
    final count = key == null
        ? null
        : ref
              .watch(simpleFoodsProvider)
              .value
              ?.find(FoodSource.offAverage, key)
              ?.offProductCount;
    return Text(
      // Until the list is loaded (a moment): the general sentence.
      count == null ? l10n.productBlsAverages : l10n.productOffAverages(count),
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

/// What BLS values mean: averages for a kind of food – or, for a dish
/// calculated from a typical recipe ("Menemen"), that it was calculated.
class _BlsNote extends ConsumerWidget {
  const _BlsNote({required this.food});

  final Food food;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = food.externalId;
    final isRecipe =
        food.source == FoodSource.simpleBls &&
        key != null &&
        (ref
                .watch(simpleFoodsProvider)
                .value
                ?.find(FoodSource.simpleBls, key)
                ?.isRecipe ??
            false);
    return Text(
      isRecipe ? l10n.productRecipeValues : l10n.productBlsAverages,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}

/// A small white pill with a soft shadow ("pro 100 g").
class _InfoChip extends StatelessWidget {
  const _InfoChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.m, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(Radii.pill),
        boxShadow: colors.buttonShadow,
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

/// Quick choices: 100 g, one portion (if known), the amount used last time.
class _AmountChoices extends StatelessWidget {
  const _AmountChoices({
    required this.food,
    required this.lastAmount,
    required this.selected,
    required this.onSelected,
  });

  final Food food;
  final double? lastAmount;
  final double? selected;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A non-breaking space keeps number and unit together, so a narrow pill
    // never shows "44" on one line and "g" on the next.
    String amountText(double value) => formatAmount(
      value,
      isLiquid: food.isLiquid,
      locale: l10n.localeName,
    ).replaceAll(' ', ' ');
    final serving = food.servingSize;
    final last = lastAmount;
    // Simple foods and AI estimates know what their portion is ("1 Banane
    // (120 g)", "1 Stück (90 g)"); other labels (from Open Food Facts, often
    // just "30 g") are not shown.
    final servingName =
        (food.source.isBundled || food.source == FoodSource.aiEstimate)
        ? food.servingLabel
        : null;
    return PillChoices<double>(
      segmented: true,
      choices: [
        PillChoice(amountText(100), 100),
        if (serving != null && serving > 0)
          PillChoice(
            servingName == null
                ? l10n.productServingChip(amountText(serving))
                : l10n.foodPortionLabel(servingName, amountText(serving)),
            serving,
          ),
        if (last != null && last != 100 && last != serving)
          PillChoice(l10n.productLastAmountChip(amountText(last)), last),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}

/// kcal and macros for the chosen amount, updated while typing. Each macro
/// has its colour dot (same colours as in the statistics).
class _PortionSummary extends StatelessWidget {
  const _PortionSummary({required this.nutrients});

  final Nutrients nutrients;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    String value(Nutrient nutrient) {
      final v = nutrients[nutrient];
      return v == null ? '–' : formatNutrientValue(nutrient, v, l10n);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value(Nutrient.kcal),
          style: theme.textTheme.titleLarge!.copyWith(
            fontFeatures: tabularFigures,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Wrap(
          spacing: Spacing.l,
          runSpacing: Spacing.xs,
          children: [
            for (final (nutrient, color) in [
              (Nutrient.protein, colors.protein),
              (Nutrient.carbs, colors.carbs),
              (Nutrient.fat, colors.fat),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.nutrientWithValue(
                        nutrientName(nutrient, l10n),
                        value(nutrient),
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
