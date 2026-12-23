import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/keyboard.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/pill_choices.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/diary_repository.dart';
import '../goals/goals_repository.dart';
import '../photo/ai_consent.dart';
import '../photo/widgets/photo_widgets.dart';
import '../pro/paywall_page.dart';
import '../pro/pro_status.dart';
import 'recipe.dart';
import 'recipe_generator.dart';
import 'recipe_repository.dart';
import 'recipe_targets.dart';

/// Tab "Rezepte": the AI thinks up three recipes that fit the rest of the
/// day – what is still open of the goal (or the reference intakes), the
/// chosen meal and the user's wishes. Below: the saved recipes.
///
/// Nothing is sent before the button is tapped; the page says what is sent.
class RecipesPage extends ConsumerStatefulWidget {
  const RecipesPage({super.key});

  @override
  ConsumerState<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends ConsumerState<RecipesPage> {
  final _note = TextEditingController();
  Timer? _resetTimer;
  DateTime? _deadline;

  /// The meal the user picked; `null` = the meal of the time of day.
  int? _mealId;
  final _wishes = <RecipeWish>{};

  @override
  void dispose() {
    _resetTimer?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _suggest({
    required MealSlot meal,
    required RecipeTargets targets,
    required UserGoalRow? goal,
    required String languageCode,
  }) async {
    closeKeyboard();
    // Nothing goes to the AI without the user's permission.
    if (!await ensureAiConsent(context, ref) || !mounted) return;
    final note = _note.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    unawaited(
      ref
          .read(recipeSuggestionsProvider.notifier)
          .request(
            RecipeRequest(
              meal: recipeMealOf(meal),
              kcal: targets.kcal,
              protein: targets.protein,
              goal: recipeGoalOf(goal),
              wishes: {..._wishes},
              note: note.characters.take(maxRecipeNoteLength).toString(),
            ),
            languageCode: languageCode,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final generator = ref.watch(recipeGeneratorProvider);
    final header = PageHeader(title: l10n.tabRecipes, large: true);
    if (!generator.isAvailable) {
      final saved = ref.watch(savedRecipesProvider).value;
      if (saved != null && saved.isNotEmpty) {
        return Scaffold(
          appBar: header,
          body: ListView(
            padding: const EdgeInsets.all(Spacing.l),
            children: [
              SectionHeader(l10n.recipesSavedTitle),
              CardGroup(
                children: [
                  for (final item in saved)
                    RecipeRow(
                      recipe: item.recipe,
                      onTap: () => context.push(Routes.savedRecipe(item.id)),
                    ),
                ],
              ),
            ],
          ),
        );
      }
      return Scaffold(
        appBar: header,
        body: StatusView(
          icon: Icons.restaurant_menu_rounded,
          title: l10n.recipesUnavailableTitle,
        ),
      );
    }

    final today = ref.watch(todayProvider);
    final entries = ref.watch(dayEntriesProvider(today));
    final slots = ref.watch(mealSlotsProvider);
    final goal = ref.watch(goalProvider);
    if (!entries.hasValue || !slots.hasValue || !goal.hasValue) {
      return Scaffold(
        appBar: header,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final visible = [
      for (final slot in slots.requireValue)
        if (!slot.isHidden) slot,
    ];
    final meal =
        visible.where((slot) => slot.id == _mealId).firstOrNull ??
        defaultRecipeMeal(
          slots.requireValue,
          entries.requireValue,
          minuteOfDay(ref.watch(clockProvider).now()),
        );
    if (meal == null) {
      return Scaffold(
        appBar: header,
        body: StatusView(
          icon: Icons.restaurant_menu_rounded,
          title: l10n.recipesNoMeal,
        ),
      );
    }
    final targets = recipeTargetsFor(
      goal: goal.value,
      entries: entries.requireValue,
      slots: slots.requireValue,
      meal: meal,
    );
    final suggestions = ref.watch(recipeSuggestionsProvider);
    final quota = ref.read(recipeSuggestionsProvider.notifier);
    final pro = ref.watch(proStatusProvider).value?.pro;
    final reset = quota.resetAt;
    final now = ref.watch(clockProvider).now();
    if (_deadline != reset) {
      _resetTimer?.cancel();
      _deadline = reset;
      if (reset != null && reset.isAfter(now)) {
        _resetTimer = Timer(reset.difference(now), () {
          if (mounted) setState(() {});
        });
      }
    }
    final remaining =
        reset != null && now.isBefore(reset) && pro == quota.wasPro
        ? quota.remainingToday
        : null;
    final limit = suggestions?.value?.limitToday;
    void suggest() => unawaited(
      _suggest(
        meal: meal,
        targets: targets,
        goal: goal.value,
        languageCode: l10n.localeName,
      ),
    );

    final theme = Theme.of(context);
    final colors = context.appColors;
    final muted = theme.textTheme.bodySmall!.copyWith(color: colors.inkMuted);
    const sidePadding = EdgeInsets.symmetric(horizontal: Spacing.l);

    return Scaffold(
      appBar: header,
      bottomNavigationBar:
          suggestions is AsyncData || suggestions is AsyncLoading
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.l,
                  Spacing.s,
                ),
                child: CtaButton(
                  label: l10n.recipesSuggest,
                  icon: Icons.auto_awesome_rounded,
                  onPressed: suggest,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.xl),
        children: [
          // The cards glide in one after the other the first time.
          for (final (index, child) in <Widget>[
            if (generator.isDemo)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  0,
                  Spacing.l,
                  Spacing.m,
                ),
                child: PhotoNote(
                  icon: Icons.science_rounded,
                  text: l10n.recipesDemoNote,
                ),
              ),
            Padding(
              padding: sidePadding,
              child: _LeftCard(targets: targets),
            ),
            SectionHeader(l10n.recipesMealLabel),
            Padding(
              padding: sidePadding,
              child: PillChoices<int>(
                choices: [
                  for (final slot in visible)
                    PillChoice(mealSlotName(slot, l10n), slot.id),
                ],
                selected: meal.id,
                onSelected: (id) => setState(() => _mealId = id),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.m,
                Spacing.l,
                0,
              ),
              child: Text(
                targets.protein > 0
                    ? l10n.recipesTarget(
                        formatKcal(targets.kcal.toDouble(), l10n.localeName),
                        '${targets.protein}',
                      )
                    : l10n.recipesTargetKcalOnly(
                        formatKcal(targets.kcal.toDouble(), l10n.localeName),
                      ),
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ),
            SectionHeader(l10n.recipesWishesLabel),
            Padding(
              padding: sidePadding,
              child: Wrap(
                spacing: Spacing.s,
                runSpacing: Spacing.s,
                children: [
                  for (final wish in RecipeWish.values)
                    Pill(
                      label: switch (wish) {
                        RecipeWish.vegetarian => l10n.recipesWishVegetarian,
                        RecipeWish.quick => l10n.recipesWishQuick,
                        RecipeWish.highProtein => l10n.recipesWishHighProtein,
                      },
                      selected: _wishes.contains(wish),
                      onTap: () => setState(() {
                        if (!_wishes.remove(wish)) _wishes.add(wish);
                      }),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.l,
                Spacing.l,
                0,
              ),
              child: TextField(
                controller: _note,
                maxLength: maxRecipeNoteLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.recipesNoteLabel,
                  hintText: l10n.recipesNoteHint,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.s,
                Spacing.l,
                0,
              ),
              child: Text(
                '${remaining == null
                    ? l10n.recipeBatch
                    : limit == null
                    ? l10n.recipeRequestsLeft(remaining)
                    : l10n.recipesRemaining('$remaining', '$limit')}. '
                '${l10n.recipesPrivacy}',
                style: muted,
              ),
            ),
            if (suggestions is AsyncData)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.l,
                  0,
                ),
                child: CtaButton(
                  label: suggestions is AsyncData
                      ? l10n.recipesSuggestAgain
                      : l10n.recipesSuggest,
                  icon: Icons.auto_awesome_rounded,
                  onPressed: suggestions is AsyncLoading ? null : suggest,
                ),
              ),
            ...switch (suggestions) {
              null => const <Widget>[],
              AsyncLoading() => [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.l,
                    Spacing.l,
                    Spacing.l,
                    0,
                  ),
                  child: const _LoadingCard(),
                ),
              ],
              AsyncError(:final error) => [
                if ((error is RecipeDailyLimit && remaining == null) ||
                    (error is RecipeProRequired && pro == true))
                  const SizedBox.shrink()
                else if (error is RecipeProRequired)
                  StatusView(
                    icon: Icons.workspace_premium_rounded,
                    title: recipeFailureText(error, l10n),
                    actionLabel: l10n.proGetPro,
                    onAction: () => openPaywall(context),
                    compact: true,
                  )
                else
                  StatusView(
                    icon: Icons.error_outline_rounded,
                    title: recipeFailureText(error, l10n),
                    actionLabel: _canRetry(error) ? l10n.actionRetry : null,
                    onAction: _canRetry(error) ? suggest : null,
                    compact: true,
                  ),
              ],
              AsyncData(:final value) => [
                SectionHeader(l10n.recipesIdeasTitle),
                Padding(
                  padding: sidePadding,
                  child: CardGroup(
                    children: [
                      for (final (index, recipe) in value.recipes.indexed)
                        RecipeRow(
                          recipe: recipe,
                          onTap: () => unawaited(
                            context.push(
                              Routes.recipeIdea(index, mealId: meal.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            },
            SectionHeader(l10n.recipesSavedTitle),
            switch (ref.watch(savedRecipesProvider)) {
              AsyncData(:final value) when value.isEmpty => StatusView(
                icon: Icons.bookmark_border_rounded,
                title: l10n.recipesSavedEmpty,
                compact: true,
              ),
              AsyncData(:final value) => Padding(
                padding: sidePadding,
                child: CardGroup(
                  children: [
                    for (final saved in value)
                      RecipeRow(
                        recipe: saved.recipe,
                        onTap: () => unawaited(
                          context.push(
                            Routes.savedRecipe(saved.id, mealId: meal.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              AsyncError() => StatusView(
                icon: Icons.error_outline_rounded,
                title: l10n.errorGeneric,
                compact: true,
              ),
              _ => const SizedBox.shrink(),
            },
          ].indexed)
            Entrance(page: 'recipes', index: index, child: child),
        ],
      ),
    );
  }

  /// Limits and the budget do not end with another try right away.
  static bool _canRetry(Object error) => switch (error) {
    RecipeDailyLimit() ||
    RecipeNetworkLimit() ||
    RecipeBudgetExhausted() ||
    RecipeProRequired() ||
    RecipeNotConfigured() => false,
    _ => true,
  };
}

/// The text for a [RecipeFailure] (anything else: "try again").
String recipeFailureText(Object error, AppLocalizations l10n) =>
    switch (error) {
      RecipeOffline() => l10n.recipesErrorOffline,
      RecipeDailyLimit(:final limit) => l10n.recipesErrorDailyLimit('$limit'),
      RecipeNetworkLimit() => l10n.recipesErrorNetworkLimit,
      RecipeBudgetExhausted() => l10n.recipesErrorBudget,
      RecipeProRequired() => l10n.aiProRequired,
      RecipeNotPossible() => l10n.recipesErrorNotPossible,
      RecipeNotConfigured() => l10n.recipesUnavailableTitle,
      _ => l10n.recipesErrorServer,
    };

/// What is still open today.
class _LeftCard extends StatelessWidget {
  const _LeftCard({required this.targets});

  final RecipeTargets targets;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final kcal = formatKcal(targets.kcalLeft.toDouble(), locale);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.recipesLeftTitle,
            style: theme.textTheme.labelMedium!.copyWith(
              color: colors.inkMuted,
            ),
          ),
          const SizedBox(height: Spacing.xs),
          if (targets.kcalLeft > 0)
            Text(
              targets.proteinLeft > 0
                  ? l10n.recipesLeftValues(kcal, '${targets.proteinLeft}')
                  : l10n.recipesLeftKcalOnly(kcal),
              style: theme.textTheme.headlineSmall,
            )
          else
            Text(l10n.recipesGoalReached, style: theme.textTheme.bodyMedium),
          if (targets.usesReference) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              l10n.recipesReferenceNote,
              style: theme.textTheme.bodySmall!.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AppCard(
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: Spacing.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.recipesLoading, style: theme.textTheme.titleSmall),
                  Text(
                    l10n.recipesLoadingHint,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: context.appColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One recipe in a list: name, time, kcal and protein.
class RecipeRow extends StatelessWidget {
  const RecipeRow({super.key, required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return CardRow(
      leading: IconSquare(
        icon: Icons.restaurant_menu_rounded,
        background: colors.tonal,
        foreground: colors.onTonal,
      ),
      title: recipe.name,
      subtitle: recipeSummary(recipe, AppLocalizations.of(context)),
      onTap: onTap,
    );
  }
}

/// "20 Min. · 566 kcal · 22 g Eiweiß" (parts that are unknown are left out).
String recipeSummary(Recipe recipe, AppLocalizations l10n) {
  final locale = l10n.localeName;
  final protein = recipe.nutrients.protein;
  return [
    if (recipe.minutes > 0) l10n.recipeMinutes('${recipe.minutes}'),
    l10n.unitKcal(formatKcal(recipe.nutrients.kcal ?? 0, locale)),
    if (protein != null) l10n.recipeProtein(formatGrams(protein, locale)),
  ].join(' · ');
}
