import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/format.dart';
import '../../../core/haptics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/bottom_cta_bar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/page_header.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../diary/day_label.dart';
import '../../diary/diary_repository.dart';
import '../../diary/widgets/amount_field.dart';
import '../../diary/widgets/diary_undo.dart';
import '../../products/nutrient_format.dart';
import '../../products/nutrients.dart';
import '../../products/product_repository.dart';
import '../../products/widgets/ai_estimate_pill.dart';
import '../food_choice.dart';
import '../meal_recognition.dart';
import 'food_choice_sheet.dart';
import 'photo_scan.dart';
import 'photo_widgets.dart';

/// One suggestion of the AI and what it is logged as: a food of the app's
/// lists, the AI's own estimate ([AiEstimateChoice]), or `null` (nothing
/// fits, the user chooses).
typedef PhotoSuggestion = ({RecognizedFood food, FoodChoice? match});

/// The review screen of KI-Foto: every suggestion as an editable row
/// (food, amount), remove rows, add missing ones – and only then "X Einträge
/// hinzufügen". Nothing is logged without this button.
///
/// Closes its page with `true` after adding (the add-food page below closes
/// itself then, so the user is back on "Heute").
class PhotoReview extends ConsumerStatefulWidget {
  const PhotoReview({
    super.key,
    required this.photo,
    required this.suggestions,
    required this.day,
    required this.mealId,
    this.remainingToday,
    this.isDemo = false,
  });

  final Uint8List photo;
  final List<PhotoSuggestion> suggestions;

  /// Day key yyyy-MM-dd and meal the entries go to.
  final String day;
  final int mealId;

  /// Photos left today (from the server), if known.
  final int? remainingToday;

  /// The suggestions come from the test AI.
  final bool isDemo;

  @override
  ConsumerState<PhotoReview> createState() => _PhotoReviewState();
}

/// One editable row.
class _Row {
  _Row({required this.suggestion, required this.choice, required this.amount});

  /// What the AI saw; `null` for rows the user added.
  final RecognizedFood? suggestion;
  FoodChoice? choice;
  final TextEditingController amount;

  /// Keeps each card's text field with its row when a row above is removed.
  final key = GlobalKey();
  bool get isLiquid => choice?.isLiquid ?? suggestion?.isLiquid ?? false;

  /// A typed volume is not a weight, even when returning to the AI result.
  void select(FoodChoice next) {
    if (isLiquid != next.isLiquid) amount.clear();
    choice = next;
    confirmed = next is StoredFoodChoice;
  }

  bool confirmed = false;
  bool get needsReview =>
      !confirmed && suggestion?.confidence == RecognitionConfidence.low;
}

class _PhotoReviewState extends ConsumerState<PhotoReview> {
  final _rows = <_Row>[];
  bool _started = false;
  bool _adding = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Here, not in initState: the number format needs the language.
    if (_started) return;
    _started = true;
    final locale = AppLocalizations.of(context).localeName;
    for (final suggestion in widget.suggestions) {
      _rows.add(
        _Row(
          suggestion: suggestion.food,
          choice: suggestion.match,
          amount: TextEditingController(
            text: formatInputNumber(suggestion.food.grams, locale),
          ),
        ),
      );
    }
    // Without labels on the photo the success comes at once (else after
    // the last label, see [ScanPhoto.onLabelsShown]).
    if (!_rows.any((row) => row.suggestion?.position != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Haptics.success();
      });
    }
  }

  /// A label on the photo for each food the AI placed: its name and kcal
  /// (or the amount while the kcal are unknown) – live while editing.
  List<PhotoLabel> _labels(AppLocalizations l10n) => [
    for (final row in _rows)
      if (row.suggestion case RecognizedFood(:final name, :final position?))
        PhotoLabel(
          name: row.choice?.nameFor(l10n.localeName) ?? name,
          position: position,
          detail: switch ((
            row.choice?.kcal,
            parseEntryAmount(row.amount.text, l10n.localeName),
          )) {
            (final kcal?, final amount?) => l10n.unitKcal(
              formatKcal(kcal * amount / 100, l10n.localeName),
            ),
            (_, final amount?) =>
              '${formatInputNumber(amount, l10n.localeName)} ${row.isLiquid ? 'ml' : 'g'}',
            _ => '',
          },
        ),
  ];

  @override
  void dispose() {
    for (final row in _rows) {
      row.amount.dispose();
    }
    super.dispose();
  }

  String get _language => AppLocalizations.of(context).localeName;

  Future<void> _choose(_Row row) async {
    final food = await showFoodChoiceSheet(
      context,
      initialQuery:
          row.suggestion?.name ?? row.choice?.nameFor(_language) ?? '',
    );
    if (food == null || !mounted) return;
    setState(() => row.select(StoredFoodChoice(food)));
  }

  Future<void> _addRow() async {
    final food = await showFoodChoiceSheet(context);
    if (food == null || !mounted) return;
    final portion = food.servingSize;
    setState(
      () => _rows.add(
        _Row(
          suggestion: null,
          choice: StoredFoodChoice(food),
          amount: TextEditingController(
            text: formatInputNumber(
              portion != null && portion > 0 ? portion : 100,
              _language,
            ),
          ),
        ),
      ),
    );
  }

  /// Logs the AI's own estimate instead of the matched food (for example
  /// when "Burger" found a veggie patty).
  void _useEstimate(_Row row, AiEstimateChoice estimate) =>
      setState(() => row.select(estimate));

  void _remove(_Row row) {
    setState(() => _rows.remove(row));
    // The text field still uses the controller in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.amount.dispose());
  }

  Future<void> _add(
    List<({FoodChoice choice, double amount})> ready,
    MealSlot slot,
  ) async {
    if (_adding) return;
    final l10n = AppLocalizations.of(context);
    final db = ref.read(databaseProvider);
    final session = db.session;
    late final List<int> ids;
    final navigator = Navigator.of(context);
    final products = ref.read(productRepositoryProvider);
    final diary = ref.read(diaryRepositoryProvider);
    final language = l10n.localeName;
    setState(() => _adding = true);
    try {
      // Simple and BLS foods are stored like when opened from the search,
      // so favourites and "Zuletzt" work for them, too.
      final items = [
        for (final item in ready)
          (
            food: await item.choice.store(products, language),
            amount: item.amount,
          ),
      ];
      if (!mounted || db.session != session) return;
      ids = await diary.addEntries(
        items: items,
        day: widget.day,
        mealSlotId: slot.id,
      );
    } on Object {
      if (mounted && db.session == session) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      }
      return;
    } finally {
      if (mounted) setState(() => _adding = false);
    }
    // "Heute" shows the day the entries are on – it may have moved on to
    // a new day meanwhile (midnight while the camera was open).
    if (!mounted || db.session != session) return;
    showDayOnToday(ref, widget.day);
    Haptics.medium();
    showDiaryUndo(context, ref, ids, slot);
    await navigator.maybePop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = l10n.localeName;
    final slots = ref.watch(mealSlotsProvider).value ?? const <MealSlot>[];
    final slot = slots.where((s) => s.id == widget.mealId).firstOrNull;
    final today = todayKey(ref.watch(clockProvider));

    // Rows with a food and a valid amount; all rows must be ready.
    final ready = [
      for (final row in _rows)
        if (row.choice case final choice?)
          if (parseEntryAmount(row.amount.text, language) case final amount?)
            (choice: choice, amount: amount),
    ];
    final allReady = _rows.isNotEmpty && ready.length == _rows.length;
    final total = allReady ? _totalKcal(ready) : null;
    final labels = _labels(l10n);
    final open = _rows
        .where((row) => row.choice == null || row.needsReview)
        .firstOrNull;
    final validAmounts = _rows.every(
      (row) => parseEntryAmount(row.amount.text, language) != null,
    );

    return Scaffold(
      appBar: PageHeader(title: l10n.photoReviewTitle),
      // The short list must be laid out so the review button can jump to
      // any uncertain item, even several screens below the photo.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.l,
          Spacing.s,
          Spacing.l,
          Spacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The photo with a label on each food the AI found; the labels
            // pop up one after the other, then a success vibration.
            ScanPhoto(
              photo: widget.photo,
              maxHeight: scanPhotoMaxHeight,
              labels: labels,
              onLabelsShown: Haptics.success,
            ),
            const SizedBox(height: Spacing.m),
            if (slot != null)
              Text(
                l10n.photoTarget(
                  mealSlotName(slot, l10n),
                  dayLabel(widget.day, today: today, l10n: l10n),
                ),
                style: theme.textTheme.titleSmall,
              ),
            if (widget.remainingToday case final remaining?)
              Text(
                l10n.photoRemainingToday(remaining),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: Spacing.l),
            // The test AI says plainly that it does not look at the photo.
            if (widget.isDemo) ...[
              const TestAiNote(),
              const SizedBox(height: Spacing.m),
            ],
            PhotoNote(icon: Icons.info_rounded, text: l10n.photoReviewHint),
            for (final (index, row) in _rows.indexed) ...[
              const SizedBox(height: Spacing.m),
              // The foods come one after the other, while the labels pop up.
              Appear(
                key: ValueKey(row.key),
                index: index,
                delay: const Duration(milliseconds: 200),
                child: _RowCard(
                  key: row.key,
                  row: row,
                  onChoose: () => unawaited(_choose(row)),
                  onConfirm: () => setState(() => row.confirmed = true),
                  onUseEstimate: switch (row.suggestion) {
                    final suggestion?
                        when (suggestion.kind == RecognizedKind.dish ||
                                row.choice == null) &&
                            !(row.choice?.isEstimate ?? false) =>
                      switch (AiEstimateChoice.of(suggestion)) {
                        final estimate? => () => _useEstimate(row, estimate),
                        null => null,
                      },
                    _ => null,
                  },
                  onRemove: () => _remove(row),
                  onAmountChanged: () => setState(() {}),
                ),
              ),
            ],
            const SizedBox(height: Spacing.m),
            TonalButton(
              large: true,
              icon: Icons.add_rounded,
              label: l10n.photoAddRow,
              onPressed: () => unawaited(_addRow()),
            ),
            if (_rows.isNotEmpty && !allReady) ...[
              const SizedBox(height: Spacing.m),
              Text(l10n.photoFixRowsHint, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomCtaBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (total != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.xs),
                child: Text(
                  l10n.photoTotal(
                    formatNutrientValue(Nutrient.kcal, total, l10n),
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            if (open != null && validAmounts)
              CtaButton(
                label: l10n.photoCheckItem,
                icon: Icons.search_rounded,
                onPressed: () async {
                  FocusScope.of(context).unfocus();
                  final target = open.key.currentContext;
                  if (target == null) return;
                  await Scrollable.ensureVisible(
                    target,
                    alignment: .35,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                  );
                  if (mounted && _rows.contains(open) && open.choice == null) {
                    await _choose(open);
                  }
                },
              )
            else
              CtaButton(
                label: l10n.photoAddEntries(_rows.length),
                icon: Icons.add_rounded,
                onPressed: (allReady && slot != null && !_adding)
                    ? () => unawaited(_add(ready, slot))
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// The kcal of all [items] together, `null` when one food's kcal is
/// unknown (a sum without it would look complete).
double? _totalKcal(List<({FoodChoice choice, double amount})> items) {
  var total = 0.0;
  for (final item in items) {
    final kcal = item.choice.kcal;
    if (kcal == null) return null;
    total += kcal * item.amount / 100;
  }
  return total;
}

/// One row: what the AI saw, the food it is logged as (change it, use the
/// AI's estimate, remove the row) and the amount with the AI's range below.
/// A food with estimated values carries the "KI-Schätzung" pill.
class _RowCard extends StatelessWidget {
  const _RowCard({
    super.key,
    required this.row,
    required this.onChoose,
    required this.onConfirm,
    required this.onUseEstimate,
    required this.onRemove,
    required this.onAmountChanged,
  });

  final _Row row;
  final VoidCallback onChoose;
  final VoidCallback onConfirm;

  /// `null` when the row already uses the estimate, or there is none.
  final VoidCallback? onUseEstimate;
  final VoidCallback onRemove;
  final VoidCallback onAmountChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final language = l10n.localeName;
    final suggestion = row.suggestion;
    final choice = row.choice;
    final isLiquid = row.isLiquid;
    final kcalPer100 = choice?.kcal;
    final amount = parseEntryAmount(row.amount.text, language);
    final name = choice?.nameFor(language) ?? suggestion?.name ?? '';
    final buttonStyle = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (suggestion != null)
                      Text(
                        '${l10n.photoRecognizedAs(suggestion.name)} · '
                        '${l10n.photoConfidence(suggestion.confidence.name)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    Text(
                      choice?.nameFor(language) ?? l10n.photoNoMatch,
                      style: theme.textTheme.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                        color: choice == null ? colors.inkMuted : null,
                      ),
                    ),
                    if (choice?.isEstimate ?? false) ...[
                      const SizedBox(height: Spacing.xs),
                      const AiEstimatePill(),
                      const SizedBox(height: Spacing.xs),
                    ],
                    if (kcalPer100 != null)
                      Text(
                        '${formatNutrientValue(Nutrient.kcal, kcalPer100, l10n)}'
                        ' · '
                        '${isLiquid ? l10n.productPer100ml : l10n.productPer100g}',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.s),
              RoundIconButton(
                icon: Icons.close_rounded,
                tooltip: l10n.photoRemoveRow(
                  name.isEmpty ? l10n.photoNoMatch : name,
                ),
                size: 36,
                iconSize: 20,
                background: colors.surfaceAlt,
                onPressed: onRemove,
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: Spacing.s,
              children: [
                TextButton.icon(
                  style: buttonStyle,
                  onPressed: onChoose,
                  icon: Icon(
                    choice == null
                        ? Icons.search_rounded
                        : Icons.swap_horiz_rounded,
                  ),
                  label: Text(
                    choice == null
                        ? l10n.photoChooseFood
                        : l10n.photoChangeFood,
                  ),
                ),
                if (row.needsReview && choice != null)
                  TextButton.icon(
                    style: buttonStyle,
                    onPressed: onConfirm,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.photoConfirmItem),
                  ),
                if (onUseEstimate case final onUseEstimate?)
                  TextButton.icon(
                    style: buttonStyle,
                    onPressed: onUseEstimate,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(l10n.photoUseAiEstimate),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xs),
          AmountField(
            controller: row.amount,
            isLiquid: isLiquid,
            helperText: suggestion == null || suggestion.isLiquid != isLiquid
                ? null
                : l10n.photoEstimateRange(
                    formatAmountRange(
                      suggestion.minGrams,
                      suggestion.maxGrams,
                      isLiquid: isLiquid,
                      locale: language,
                    ),
                  ),
            onChanged: (_) => onAmountChanged(),
          ),
          if (kcalPer100 != null && amount != null) ...[
            const SizedBox(height: Spacing.s),
            Text(
              formatNutrientValue(
                Nutrient.kcal,
                kcalPer100 * amount / 100,
                l10n,
              ),
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall!.copyWith(
                fontFeatures: tabularFigures,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
