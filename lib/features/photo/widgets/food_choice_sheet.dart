import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/search_field.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../../products/product_repository.dart';
import '../../products/widgets/food_search_results.dart';

/// Lets the user pick a food for one row of the photo review: a search
/// field and the same results as the add-food search (simple foods, BLS,
/// foods on the device) – without the online search, so nothing leaves the
/// phone. Returns the chosen food (stored on the device), or `null`.
Future<Food?> showFoodChoiceSheet(
  BuildContext context, {
  String initialQuery = '',
}) {
  return showModalBottomSheet<Food>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FoodChoiceSheet(initialQuery: initialQuery),
  );
}

class FoodChoiceSheet extends ConsumerStatefulWidget {
  const FoodChoiceSheet({super.key, this.initialQuery = ''});

  /// Search text to start with (the name the AI used).
  final String initialQuery;

  @override
  ConsumerState<FoodChoiceSheet> createState() => _FoodChoiceSheetState();
}

class _FoodChoiceSheetState extends ConsumerState<FoodChoiceSheet> {
  late final _search = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery.trim();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(int id) async {
    final navigator = Navigator.of(context);
    final food = await ref.read(productRepositoryProvider).getFood(id);
    if (mounted) navigator.pop(food);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.only(bottom: Spacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              0,
              Spacing.l,
              Spacing.m,
            ),
            child: Semantics(
              header: true,
              child: Text(
                l10n.photoChooseFood,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: SearchField(
              controller: _search,
              hintText: l10n.addFoodSearchHint,
              // The results come from the phone, so they can follow every
              // key press.
              onChanged: (text) => setState(() => _query = text.trim()),
              onSubmitted: (text) => setState(() => _query = text.trim()),
            ),
          ),
          if (_query.isNotEmpty)
            FoodSearchResults(
              query: _query,
              onlineQuery: null,
              onOpenFood: (id) => unawaited(_choose(id)),
              // Never called: there is no online search here.
              onOpenProduct: (_) {},
            ),
        ],
      ),
    );
  }
}
