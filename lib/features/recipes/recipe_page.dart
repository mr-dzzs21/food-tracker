import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bottom_cta_bar.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_view.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../photo/widgets/photo_widgets.dart';
import '../products/product_repository.dart';
import 'recipe.dart';
import 'recipe_repository.dart';

/// One recipe: ingredients, steps and the estimated nutrients of the
/// portion. "Gekocht – eintragen" stores it as a food (an AI estimate, one
/// portion = the whole recipe) and opens that food for [mealId] today, where
/// the user checks the amount and adds it. "Speichern" keeps the recipe on
/// the tab.
///
/// [RecipePage.idea] shows one of the AI's latest suggestions (they live in
/// [recipeSuggestionsProvider] for the session); [RecipePage.saved] a saved
/// recipe.
class RecipePage extends ConsumerWidget {
  const RecipePage.idea({super.key, required int index, this.mealId})
    : ideaIndex = index,
      savedId = null;

  const RecipePage.saved({super.key, required int id, this.mealId})
    : savedId = id,
      ideaIndex = null;

  final int? ideaIndex;
  final int? savedId;

  /// The meal chosen on the tab: "Gekocht – eintragen" adds to it.
  final int? mealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final savedId = this.savedId;
    final AsyncValue<Recipe?> recipe;
    if (savedId != null) {
      recipe = ref.watch(savedRecipeProvider(savedId));
    } else {
      final ideas = ref.watch(recipeSuggestionsProvider)?.value?.recipes;
      final index = ideaIndex!;
      recipe = AsyncData(
        ideas != null && index >= 0 && index < ideas.length
            ? ideas[index]
            : null,
      );
    }
    return switch (recipe) {
      AsyncData(:final value?) => _RecipeView(
        recipe: value,
        mealId: mealId,
        openedAsSaved: savedId != null,
      ),
      AsyncData() || AsyncError() => Scaffold(
        appBar: const PageHeader(),
        body: StatusView(
          icon: Icons.restaurant_menu_rounded,
          title: l10n.recipeGone,
        ),
      ),
      _ => const Scaffold(
        appBar: PageHeader(),
        body: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _RecipeView extends ConsumerWidget {
  const _RecipeView({
    required this.recipe,
    required this.mealId,
    required this.openedAsSaved,
  });

  final Recipe recipe;
  final int? mealId;
  final bool openedAsSaved;

  Future<void> _cooked(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final id = await ref
        .read(productRepositoryProvider)
        .saveAiEstimateFood(
          name: recipe.name,
          isLiquid: false,
          nutrients: recipe.per100,
          servingSize: recipe.grams,
          servingLabel: l10n.recipePortionLabel,
        );
    if (!context.mounted) return;
    final day = ref.read(todayProvider);
    unawaited(context.push(Routes.food(id, day: day, mealId: mealId)));
  }

  Future<void> _toggleSaved(
    BuildContext context,
    WidgetRef ref,
    int? savedId,
  ) async {
    final repository = ref.read(recipeRepositoryProvider);
    if (savedId == null) {
      await repository.save(recipe);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await repository.delete(savedId);
    messenger.showSnackBar(SnackBar(content: Text(l10n.recipeUnsaved)));
    // A saved recipe that is removed has nothing left to show.
    if (openedAsSaved && context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final savedId = ref.watch(savedRecipeIdProvider(recipe)).value;
    const sidePadding = EdgeInsets.symmetric(horizontal: Spacing.l);

    return Scaffold(
      appBar: const PageHeader(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.xl),
        children: [
          Padding(
            padding: sidePadding,
            child: Text(recipe.name, style: theme.textTheme.headlineMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.xs,
              Spacing.l,
              0,
            ),
            child: Text(
              [
                l10n.recipePortion(formatKcal(recipe.grams, locale)),
                if (recipe.minutes > 0) l10n.recipeMinutes('${recipe.minutes}'),
              ].join(' · '),
              style: theme.textTheme.bodyMedium!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.l,
              Spacing.l,
              0,
            ),
            child: PhotoNote(
              icon: Icons.auto_awesome_rounded,
              text: l10n.recipeEstimateNote,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.m,
              Spacing.l,
              0,
            ),
            child: _NutrientCard(recipe: recipe),
          ),
          SectionHeader(l10n.recipeIngredientsTitle),
          Padding(
            padding: sidePadding,
            child: CardGroup(
              children: [
                for (final item in recipe.ingredients)
                  CardRow(
                    title: item.name,
                    trailing: Text(
                      [
                        if (item.measure.isNotEmpty) item.measure,
                        formatAmount(
                          item.grams,
                          isLiquid: false,
                          locale: locale,
                        ),
                      ].join(' · '),
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    showChevron: false,
                  ),
              ],
            ),
          ),
          SectionHeader(l10n.recipeStepsTitle),
          Padding(
            padding: sidePadding,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, step) in recipe.steps.indexed) ...[
                    if (index > 0) const SizedBox(height: Spacing.m),
                    _Step(number: index + 1, text: step),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomCtaBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CtaButton(
              label: l10n.recipeCooked,
              icon: Icons.add_rounded,
              onPressed: () => unawaited(_cooked(context, ref)),
            ),
            const SizedBox(height: Spacing.s),
            TonalButton(
              label: savedId == null ? l10n.recipeSave : l10n.recipeSaved,
              icon: savedId == null
                  ? Icons.bookmark_add_outlined
                  : Icons.bookmark_rounded,
              onPressed: () => unawaited(_toggleSaved(context, ref, savedId)),
            ),
          ],
        ),
      ),
    );
  }
}

/// kcal, protein, carbs and fat of the portion side by side.
class _NutrientCard extends StatelessWidget {
  const _NutrientCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final nutrients = recipe.nutrients;
    String grams(double? value) =>
        value == null ? '–' : '${formatGrams(value, locale)} g';
    final cells = [
      (formatKcal(nutrients.kcal ?? 0, locale), 'kcal', colors.ink),
      (grams(nutrients.protein), l10n.nutrientProtein, colors.protein),
      (grams(nutrients.carbs), l10n.nutrientCarbs, colors.carbs),
      (grams(nutrients.fat), l10n.nutrientFat, colors.fat),
    ];
    return AppCard(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: Spacing.m,
        spacing: Spacing.m,
        children: [
          for (final (value, label, color) in cells)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
                    Text(
                      label,
                      style: theme.textTheme.labelMedium!.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// One numbered step of the method.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.tonal,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: theme.textTheme.labelLarge!.copyWith(
              color: colors.onTonal,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: Spacing.m),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(text, style: theme.textTheme.bodyLarge),
          ),
        ),
      ],
    );
  }
}
