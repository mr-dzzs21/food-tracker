import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/card_list.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../estimate/food_estimate.dart';
import '../basic_foods.dart';
import '../food_picture.dart';
import '../food_source.dart';
import '../nutrient_format.dart';
import '../nutrients.dart';
import '../off_product_mapper.dart';
import '../simple_foods.dart';
import 'ai_estimate_pill.dart';
import 'food_picture_view.dart';

/// One hit of the food search, kept short so many fit on a screen: the
/// name, one small line below (a typical portion or the brand) and the kcal
/// per 100 g/ml on the right – "Skyr natur · 1 Portion (150 g) · 64 kcal".
///
/// A [CardRow], so put several of them into a `CardGroup`. A small picture
/// at the start ([picture]; a calm placeholder without one – owner wish
/// 2026-12-12: pictures for all products). Two small marks, like Yazio: a check
/// after the name for checked values from the lists bundled with the app
/// ([isChecked]) and the "KI-Schätzung" pill for the AI's estimates
/// ([isEstimate]).
class FoodResultRow extends StatelessWidget {
  const FoodResultRow({
    super.key,
    required this.name,
    required this.kcal,
    required this.isLiquid,
    required this.onTap,
    this.subtitle,
    this.picture,
    this.isChecked = false,
    this.isEstimate = false,
  });

  /// A simple food ("Skyr natur") with its typical portion, in the UI
  /// language.
  factory FoodResultRow.simpleFood(
    SimpleFood food, {
    Key? key,
    required AppLocalizations l10n,
    required VoidCallback onTap,
  }) {
    final language = l10n.localeName;
    final portion = food.portionFor(language);
    final grams = food.portionGrams;
    return FoodResultRow(
      key: key,
      name: food.nameFor(language),
      subtitle: (portion == null || grams == null)
          ? null
          : l10n.foodPortionLabel(
              portion,
              formatAmount(grams, isLiquid: food.isLiquid, locale: language),
            ),
      kcal: food.nutrients.kcal,
      isLiquid: food.isLiquid,
      picture: SimplePicture(food.key),
      isChecked: food.source.isBundled,
      onTap: onTap,
    );
  }

  /// A basic food from the BLS, named in the UI language.
  FoodResultRow.basicFood(
    BasicFood food, {
    Key? key,
    required String languageCode,
    required VoidCallback onTap,
  }) : this(
         key: key,
         name: food.nameFor(languageCode),
         kcal: food.nutrients.kcal,
         isLiquid: food.isLiquid,
         isChecked: true,
         onTap: onTap,
       );

  /// A food stored on the device (own foods, products seen before).
  FoodResultRow.food(Food food, {Key? key, required VoidCallback onTap})
    : this(
        key: key,
        name: food.name,
        subtitle: food.brand,
        kcal: food.kcal,
        isLiquid: food.isLiquid,
        picture: FoodPicture.ofFood(food),
        isChecked: food.source.isBundled,
        isEstimate: food.source == FoodSource.aiEstimate,
        onTap: onTap,
      );

  /// A brand product found at Open Food Facts.
  FoodResultRow.offProduct(
    OffProduct product, {
    Key? key,
    required VoidCallback onTap,
  }) : this(
         key: key,
         name: product.name ?? '',
         subtitle: product.brand,
         kcal: product.nutrients.kcal,
         isLiquid: product.isLiquid,
         picture: product.imageUrl == null
             ? null
             : OffPicture(product.imageUrl!),
         onTap: onTap,
       );

  /// A food the AI estimated for the search term ("Mit KI schätzen"), with
  /// its typical portion ("1 Stück (90 g)").
  factory FoodResultRow.estimate(
    EstimatedFood food, {
    Key? key,
    required AppLocalizations l10n,
    required VoidCallback onTap,
  }) {
    final language = l10n.localeName;
    final portion = food.portionName;
    final grams = food.portionGrams;
    final amount = grams == null
        ? null
        : formatAmount(grams, isLiquid: food.isLiquid, locale: language);
    return FoodResultRow(
      key: key,
      name: food.name,
      subtitle: amount == null
          ? portion
          : portion == null
          ? amount
          : l10n.foodPortionLabel(portion, amount),
      kcal: food.per100.kcal,
      isLiquid: food.isLiquid,
      isEstimate: true,
      onTap: onTap,
    );
  }

  /// Empty for products without a name ("Unbekanntes Produkt" is shown).
  final String name;

  /// The typical portion or the brand, if any.
  final String? subtitle;

  /// The product photo or the picture of the simple food, if any.
  final FoodPicture? picture;

  /// kcal per 100 g (or 100 ml), `null` when unknown.
  final double? kcal;
  final bool isLiquid;
  final VoidCallback onTap;

  /// The values come from a list bundled with the app (BLS, Open Food Facts
  /// averages): a small check after the name ("geprüfte Werte").
  final bool isChecked;

  /// The values are the AI's estimate (KI-Foto or "Mit KI schätzen"): the
  /// "KI-Schätzung" pill.
  final bool isEstimate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kcal = this.kcal;
    final details = [
      ?subtitle,
      // Without kcal the product cannot be logged before it is completed –
      // say so instead of showing a number.
      if (kcal == null) l10n.foodKcalUnknown,
    ].join(' · ');
    return CardRow(
      leading: showFoodThumbs(context)
          ? FoodThumb(picture: picture, isLiquid: isLiquid)
          : null,
      title: name.isEmpty ? l10n.productUnknownName : name,
      subtitle: details.isEmpty ? null : details,
      titleBadge: isChecked ? const _CheckedMark() : null,
      subtitleBadge: isEstimate ? const AiEstimatePill() : null,
      trailing: kcal == null
          ? null
          : _KcalPer100(kcal: kcal, isLiquid: isLiquid),
      onTap: onTap,
    );
  }
}

/// The small check after the name of a food with checked values (BLS, Open
/// Food Facts averages), in the brand green; screen readers say "geprüfte
/// Werte".
class _CheckedMark extends StatelessWidget {
  const _CheckedMark();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.verified_rounded,
    size: 16,
    color: context.appColors.brand,
    semanticLabel: AppLocalizations.of(context).searchCheckedValues,
  );
}

/// "64 kcal" with "pro 100 g" below, right-aligned.
class _KcalPer100 extends StatelessWidget {
  const _KcalPer100({required this.kcal, required this.isLiquid});

  final double kcal;
  final bool isLiquid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formatNutrientValue(Nutrient.kcal, kcal, l10n),
          style: theme.textTheme.titleSmall?.copyWith(
            fontFeatures: tabularFigures,
          ),
        ),
        Text(
          isLiquid ? l10n.productPer100ml : l10n.productPer100g,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
