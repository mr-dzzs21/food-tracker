import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import 'weight_repository.dart';

/// "Gewicht eintragen": today's weight (a value already entered today is
/// shown and replaced), below it the latest weights, each can be deleted.
Future<void> showWeightSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  // Above the navigation bar.
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => const _WeightSheet(),
);

/// "Zielgewicht": sets or removes the weight the user wants to reach.
Future<void> showTargetWeightSheet(BuildContext context) =>
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _TargetWeightSheet(),
    );

/// The weight typed into [text], or `null` when it is no weight
/// ([minWeightKg]–[maxWeightKg]).
double? parseWeight(String text, String locale) {
  final kg = parseUserNumber(text, locale);
  if (kg == null || kg < minWeightKg || kg > maxWeightKg) return null;
  return kg;
}

/// The frame of both sheets: title, content, keyboard space.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.l,
            0,
            Spacing.l,
            Spacing.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: Spacing.m),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// The kg field of both sheets.
class _KgField extends StatelessWidget {
  const _KgField({
    required this.controller,
    required this.label,
    required this.error,
    required this.onSubmitted,
    this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? error;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => onSubmitted(),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: l10n.weightUnit,
        errorText: error,
      ),
    );
  }
}

class _WeightSheet extends ConsumerStatefulWidget {
  const _WeightSheet();

  @override
  ConsumerState<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends ConsumerState<_WeightSheet> {
  final _kg = TextEditingController();
  var _prefilled = false;
  String? _error;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final kg = parseWeight(_kg.text, l10n.localeName);
    if (kg == null) {
      setState(() => _error = l10n.weightInvalid);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await ref.read(weightRepositoryProvider).save(ref.read(todayProvider), kg);
    Haptics.medium();
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.weightSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = context.appColors;
    final locale = l10n.localeName;
    final today = ref.watch(todayProvider);
    final latest = ref.watch(latestWeightsProvider).value ?? const [];
    // Today's weight, once: it can be corrected.
    if (!_prefilled && ref.watch(latestWeightsProvider).hasValue) {
      _prefilled = true;
      final todays = latest.where((w) => w.day == today).firstOrNull;
      if (todays != null) _kg.text = formatKg(todays.kg, locale);
    }
    final last = latest.firstOrNull;

    return _SheetFrame(
      title: l10n.weightAddTitle,
      children: [
        _KgField(
          controller: _kg,
          label: l10n.weightToday,
          hint: last == null ? null : formatKg(last.kg, locale),
          error: _error,
          onSubmitted: _save,
        ),
        const SizedBox(height: Spacing.m),
        CtaButton(label: l10n.actionSave, onPressed: _save),
        if (latest.isNotEmpty) ...[
          const SizedBox(height: Spacing.l),
          Text(l10n.weightLatest, style: theme.textTheme.titleSmall),
          const SizedBox(height: Spacing.xs),
          for (final entry in latest)
            _WeightRow(
              entry: entry,
              day: DateFormat.MMMEd(locale).format(parseDayKey(entry.day)),
              color: colors.inkMuted,
            ),
        ],
      ],
    );
  }
}

class _WeightRow extends ConsumerWidget {
  const _WeightRow({
    required this.entry,
    required this.day,
    required this.color,
  });

  final WeightEntry entry;
  final String day;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(day, style: theme.textTheme.bodyLarge)),
        Text(
          l10n.weightKg(formatKg(entry.kg, l10n.localeName)),
          style: theme.textTheme.bodyLarge!.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: tabularFigures,
          ),
        ),
        IconButton(
          tooltip: l10n.weightDelete(day),
          icon: Icon(Icons.delete_outline_rounded, color: color),
          onPressed: () => ref.read(weightRepositoryProvider).delete(entry.day),
        ),
      ],
    );
  }
}

class _TargetWeightSheet extends ConsumerStatefulWidget {
  const _TargetWeightSheet();

  @override
  ConsumerState<_TargetWeightSheet> createState() => _TargetWeightSheetState();
}

class _TargetWeightSheetState extends ConsumerState<_TargetWeightSheet> {
  final _kg = TextEditingController();
  var _prefilled = false;
  String? _error;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final kg = parseWeight(_kg.text, l10n.localeName);
    if (kg == null) {
      setState(() => _error = l10n.weightInvalid);
      return;
    }
    final navigator = Navigator.of(context);
    await ref.read(targetWeightProvider.notifier).set(kg);
    navigator.pop();
  }

  Future<void> _remove() async {
    final navigator = Navigator.of(context);
    await ref.read(targetWeightProvider.notifier).set(null);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final target = ref.watch(targetWeightProvider);
    if (!_prefilled && target.hasValue) {
      _prefilled = true;
      if (target.value case final kg?) {
        _kg.text = formatKg(kg, l10n.localeName);
      }
    }
    return _SheetFrame(
      title: l10n.weightTargetTitle,
      children: [
        Text(
          l10n.weightTargetText,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Spacing.m),
        _KgField(
          controller: _kg,
          label: l10n.weightTargetTitle,
          error: _error,
          onSubmitted: _save,
        ),
        const SizedBox(height: Spacing.m),
        CtaButton(label: l10n.actionSave, onPressed: _save),
        if (target.value != null) ...[
          const SizedBox(height: Spacing.s),
          TonalButton(label: l10n.weightTargetRemove, onPressed: _remove),
        ],
      ],
    );
  }
}
