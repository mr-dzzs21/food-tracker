import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/pill_choices.dart';
import '../../core/widgets/search_field.dart';
import '../../core/widgets/status_view.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../photo/label_reader.dart';
import '../photo/meal_recognizer.dart';
import '../products/product_repository.dart';
import '../products/widgets/food_search_results.dart';
import '../products/widgets/food_tile.dart';
import 'day_label.dart';
import 'diary_repository.dart';
import 'meal_style.dart';
import 'widgets/add_actions.dart';
import 'widgets/diary_undo.dart';

/// Adds food to one meal of one day. At the top the ways to add: the big
/// green "Foto machen" tile (KI-Foto, only when this build has an AI),
/// "Barcode scannen" and "Manuell eingeben"; below them recents, favourites
/// and own foods. The meal name at the top switches the meal.
///
/// Typing searches local data. Only submit or the explicit online action
/// sends the query to Open Food Facts.
///
/// Every way ends on the product page with [day] and [mealId]. After
/// "Hinzufügen" there, this page closes too, so the user is back on "Heute".
class AddFoodPage extends ConsumerStatefulWidget {
  const AddFoodPage({super.key, required this.day, required this.mealId});

  /// Day key yyyy-MM-dd.
  final String day;

  /// Id of the MealSlot.
  final int mealId;

  @override
  ConsumerState<AddFoodPage> createState() => _AddFoodPageState();
}

/// The lists below the search field.
enum _Segment { recent, favourites, own }

class _AddFoodPageState extends ConsumerState<AddFoodPage> {
  /// Waiting time after the last key press before the lists on the device
  /// are filtered, so they do not flicker while typing.
  static const filterDelay = Duration(milliseconds: 250);

  final _search = TextEditingController();
  Timer? _filterTimer;

  /// The text the local lists are filtered by ('' = show the segments).
  String _filter = '';

  /// The text of the current online search, or null.
  String? _onlineQuery;

  _Segment _segment = _Segment.recent;
  bool _saving = false;

  Future<void> _quickAdd(Food food, double amount) async {
    if (_saving) return;
    final slot = ref
        .read(mealSlotsProvider)
        .value
        ?.where((s) => s.id == widget.mealId)
        .firstOrNull;
    if (slot == null) return;
    final db = ref.read(databaseProvider);
    final session = db.session;
    setState(() => _saving = true);
    try {
      final id = await ref
          .read(diaryRepositoryProvider)
          .addEntry(
            food: food,
            amount: amount,
            day: widget.day,
            mealSlotId: slot.id,
          );
      if (!mounted || db.session != session) return;
      showDayOnToday(ref, widget.day);
      showDiaryUndo(context, ref, [id], slot);
      context.pop();
    } on Object {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).errorGeneric)),
        );
      }
    }
  }

  @override
  void dispose() {
    // Timers must not fire after the page is gone (and tests check that no
    // timer is left).
    _filterTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _filterTimer?.cancel();
    _filterTimer = Timer(filterDelay, () {
      if (mounted) setState(() => _filter = text.trim());
    });

    if (_onlineQuery != null && _onlineQuery != _onlineText(text)) {
      setState(() => _onlineQuery = null);
    }
  }

  void _onSubmitted(String text) {
    _filterTimer?.cancel();
    setState(() {
      _filter = text.trim();
      _onlineQuery = text.trim().isEmpty ? null : _onlineText(text);
    });
  }

  /// The text for Open Food Facts: without extra spaces, so "skyr " and
  /// "skyr" are one search, not two.
  static String _onlineText(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Opens a product page for this meal; closes this page when the food was
  /// added there.
  Future<void> _open(String location) async {
    if (!mounted) return;
    final added = await context.push<bool>(location);
    if (added == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final day = widget.day;
    final mealId = widget.mealId;
    final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
    final slot = slots.where((s) => s.id == mealId).firstOrNull;
    final today = todayKey(ref.watch(clockProvider));
    final dayText = dayLabel(day, today: today, l10n: l10n);

    void openFood(Food food) =>
        unawaited(_open(Routes.food(food.id, day: day, mealId: mealId)));

    // Without an AI in this build the "Foto" button is left out instead of
    // leading to a "coming soon" page (a button that cannot work looks
    // broken, and App Review rejects placeholder features).
    final photoAvailable = ref.watch(mealRecognizerProvider).isAvailable;
    final labelAvailable = ref.watch(labelReaderProvider).isAvailable;

    final searching = _filter.isNotEmpty;
    final scanTile = AddActionTile(
      icon: Icons.qr_code_scanner_rounded,
      title: l10n.addFoodScanTitle,
      hint: l10n.addFoodScanHint,
      onTap: () => unawaited(context.push(Routes.addFoodScan(day, mealId))),
    );
    final labelTile = AddActionTile(
      icon: Icons.document_scanner_rounded,
      title: l10n.addFoodLabelTitle,
      hint: l10n.addFoodLabelHint,
      onTap: () => unawaited(context.push(Routes.addFoodLabel(day, mealId))),
    );
    final manualTile = AddActionTile(
      icon: Icons.edit_rounded,
      title: l10n.addFoodManualTitle,
      hint: l10n.addFoodManualHint,
      onTap: () =>
          unawaited(context.push(Routes.newFood(day: day, mealId: mealId))),
    );
    final visibleSlots = [
      for (final s in slots)
        if (!s.isHidden || s.id == mealId) s,
    ];

    return Scaffold(
      appBar: PageHeader(
        titleWidget: slot == null
            ? Text(dayText, style: PageHeader.titleStyle(context, large: false))
            : _MealTitle(
                meal: mealSlotName(slot, l10n),
                day: dayText,
                onTap: visibleSlots.length < 2
                    ? null
                    : () => unawaited(_chooseMeal(visibleSlots, mealId)),
              ),
      ),
      body: ListView(
        // The page covers the tab bar, so the list ends above the home
        // indicator itself.
        padding: EdgeInsets.only(
          bottom: Spacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.s,
              Spacing.l,
              0,
            ),
            child: SearchField(
              controller: _search,
              hintText: l10n.addFoodSearchHint,
              onChanged: _onChanged,
              onSubmitted: _onSubmitted,
            ),
          ),
          if (searching && _onlineQuery == null)
            TextButton.icon(
              icon: const Icon(Icons.public_rounded),
              onPressed: () => _onSubmitted(_search.text),
              label: Text(l10n.searchBrandsOnline),
            ),
          // While searching the results get the room.
          if (!searching) ...[
            // KI-Foto closes with `true` after adding, like a product page.
            if (photoAvailable)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.m,
                  Spacing.l,
                  0,
                ),
                child: PhotoActionTile(
                  title: l10n.addFoodPhotoTitle,
                  hint: l10n.addFoodPhotoHint,
                  onTap: () =>
                      unawaited(_open(Routes.addFoodPhoto(day, mealId))),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.s,
                Spacing.l,
                0,
              ),
              // The scanner, the label page and the form replace
              // themselves with the product page and close this page after
              // "Hinzufügen" (replaceInAddFlow), so nothing to wait for here.
              child: AddActionRow(
                children: [
                  scanTile,
                  if (labelAvailable) labelTile else manualTile,
                ],
              ),
            ),
            // With the label tile, "Manuell eingeben" gets its own row.
            if (labelAvailable)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.l,
                  0,
                ),
                child: AddActionTile(
                  icon: manualTile.icon,
                  title: manualTile.title,
                  hint: manualTile.hint,
                  onTap: manualTile.onTap,
                  wide: true,
                ),
              ),
            ..._segmentList(l10n, openFood),
          ] else
            _searchResults(),
        ],
      ),
    );
  }

  /// Lets the user pick another meal; the page then adds to that one (the
  /// search text stays).
  Future<void> _chooseMeal(List<MealSlot> slots, int current) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.page,
                0,
                Spacing.page,
                Spacing.s,
              ),
              child: Text(
                l10n.addFoodChooseMeal,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final slot in slots)
              ListTile(
                leading: Icon(mealIconOf(slot)),
                title: Text(mealSlotName(slot, l10n)),
                trailing: slot.id == current
                    ? Icon(Icons.check_rounded, color: context.appColors.brand)
                    : null,
                selected: slot.id == current,
                onTap: () => Navigator.pop(context, slot.id),
              ),
            const SizedBox(height: Spacing.s),
          ],
        ),
      ),
    );
    if (picked == null || picked == current || !mounted) return;
    context.replace(Routes.addFood(widget.day, picked));
  }

  /// Segments "Zuletzt · Favoriten · Eigene" and the chosen list.
  List<Widget> _segmentList(
    AppLocalizations l10n,
    ValueChanged<Food> openFood,
  ) {
    final (foods, emptyIcon, emptyText) = switch (_segment) {
      _Segment.recent => (
        ref.watch(recentlyUsedFoodsProvider),
        Icons.history_rounded,
        l10n.addFoodRecentEmpty,
      ),
      _Segment.favourites => (
        ref.watch(favouriteFoodsProvider),
        Icons.star_outline_rounded,
        l10n.addFoodFavouritesEmpty,
      ),
      _Segment.own => (
        ref.watch(ownFoodsProvider),
        Icons.edit_note_rounded,
        l10n.addFoodOwnEmpty,
      ),
    };
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.l,
          Spacing.l,
          Spacing.s,
        ),
        child: PillChoices<_Segment>(
          segmented: true,
          choices: [
            PillChoice(l10n.addFoodSegmentRecent, _Segment.recent),
            PillChoice(l10n.addFoodSegmentFavourites, _Segment.favourites),
            PillChoice(l10n.addFoodSegmentOwn, _Segment.own),
          ],
          selected: _segment,
          onSelected: (segment) => setState(() => _segment = segment),
        ),
      ),
      _FoodList(
        foods: foods,
        emptyIcon: emptyIcon,
        emptyText: emptyText,
        onTap: openFood,
        quick: _segment == _Segment.own || _saving ? null : _quickAdd,
      ),
    ];
  }

  /// Local matches first. Brands appear only after explicit submission.
  Widget _searchResults() {
    return FoodSearchResults(
      query: _filter,
      onlineQuery: _onlineQuery,
      onlinePending: false,
      onOpenFood: (id) => unawaited(
        _open(Routes.food(id, day: widget.day, mealId: widget.mealId)),
      ),
      onOpenProduct: (product) => unawaited(
        _open(
          Routes.product(
            product.barcode,
            day: widget.day,
            mealId: widget.mealId,
            fromSearch: true,
          ),
        ),
      ),
    );
  }
}

/// A list of stored foods with loading, error and empty states.
class _FoodList extends StatelessWidget {
  const _FoodList({
    required this.foods,
    required this.emptyIcon,
    required this.emptyText,
    required this.onTap,
    this.quick,
  });
  final void Function(Food, double)? quick;

  final AsyncValue<List<Food>> foods;
  final IconData emptyIcon;
  final String emptyText;
  final ValueChanged<Food> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (foods) {
      AsyncData(value: final list) when list.isEmpty => StatusView(
        icon: emptyIcon,
        title: emptyText,
        compact: true,
      ),
      AsyncData(value: final list) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
        child: CardGroup(
          children: [
            for (final food in list)
              FoodTile.food(
                food,
                onTap: () => onTap(food),
                trailing: quick == null || food.kcal == null
                    ? null
                    : Consumer(
                        builder: (context, ref, _) {
                          final last = ref.watch(lastAmountProvider(food.id));
                          final amount = last.hasValue
                              ? last.value ?? food.servingSize
                              : null;
                          if (amount == null ||
                              amount <= 0 ||
                              amount > DiaryRepository.maxAmount) {
                            return const Icon(Icons.chevron_right_rounded);
                          }
                          final portion =
                              '${formatInputNumber(amount, l10n.localeName)} ${food.isLiquid ? 'ml' : 'g'}';
                          return TextButton(
                            onPressed: () => quick!(food, amount),
                            child: Text(
                              '+ $portion',
                              semanticsLabel:
                                  '${l10n.actionAdd} · ${food.name} · $portion',
                            ),
                          );
                        },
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
      _ => const Padding(
        padding: EdgeInsets.all(Spacing.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

/// The meal name (with a ▾ when it can be switched) and the day below it.
class _MealTitle extends StatelessWidget {
  const _MealTitle({required this.meal, required this.day, this.onTap});

  final String meal;
  final String day;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final onTap = this.onTap;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                meal,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PageHeader.titleStyle(context, large: false),
              ),
            ),
            if (onTap != null)
              Icon(Icons.expand_more_rounded, color: colors.inkMuted),
          ],
        ),
        Text(
          day,
          style: Theme.of(context).textTheme.labelMedium!
              .copyWith(color: colors.inkMuted, fontWeight: FontWeight.w600),
        ),
      ],
    );
    // Two lines must fit into the header's height: they grow with the text
    // size only up to 1.3× (iOS does not scale navigation titles at all).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: onTap == null
          ? content
          : Tooltip(
              message: l10n.addFoodChooseMeal,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(Radii.s),
                child: content,
              ),
            ),
    );
  }
}

/// Replaces the current page of the add-food flow (the scanner or the
/// own-food form) with [location], a product page for the chosen meal.
///
/// When the food gets added there, the add-food page below is closed too,
/// so the user ends on "Heute" – the same as when picking a food from the
/// lists. The router is taken first because the current page is gone by the
/// time the product page closes.
Future<void> replaceInAddFlow(BuildContext context, String location) async {
  final router = GoRouter.of(context);
  final added = await router.pushReplacement<bool>(location);
  if (added == true) router.pop();
}
