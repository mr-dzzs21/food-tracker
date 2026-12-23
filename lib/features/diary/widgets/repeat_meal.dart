import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../core/format.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../day_label.dart';
import '../diary_repository.dart';
import 'amount_field.dart';
import 'diary_undo.dart';

// One shared indexed date range per displayed day, even with custom slots.
final _historyProvider = StreamProvider.autoDispose
    .family<Map<int, Map<String, List<DiaryEntry>>>, String>((ref, day) {
      return ref
          .watch(diaryRepositoryProvider)
          .watchEntriesBetween(
            addDays(day, -DiaryRepository.historyDays),
            addDays(day, -1),
          )
          .map((entries) {
            final result = <int, Map<String, List<DiaryEntry>>>{};
            entries.sort((a, b) {
              final d = b.day.compareTo(a.day);
              if (d != 0) return d;
              final t = a.createdAt.compareTo(b.createdAt);
              return t != 0 ? t : a.id.compareTo(b.id);
            });
            for (final entry in entries) {
              ((result[entry.mealSlotId] ??= {})[entry.day] ??= []).add(entry);
            }
            return result;
          });
    });

/// Only offered on an empty meal to prevent accidental double logging.
class RepeatMeal extends ConsumerWidget {
  const RepeatMeal({super.key, required this.slot, required this.day});
  final MealSlot slot;
  final String day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(_historyProvider(day)).value?[slot.id];
    if (history == null || history.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final name = mealSlotName(slot, l10n);
    final previous = history.keys.first == addDays(day, -1);
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        icon: const Icon(Icons.history_rounded),
        label: Text(previous ? l10n.repeatMeal(name) : l10n.mealHistory(name)),
        onPressed: () async {
          final today = ref.read(todayProvider);
          final db = ref.read(databaseProvider);
          final session = db.session;
          final edited = await showDialog<List<DiaryEntry>>(
            context: context,
            builder: (_) =>
                _Portions(history: history, meal: name, day: day, today: today),
          );
          if (edited == null || !context.mounted || db.session != session) {
            return;
          }
          try {
            final ids = await ref
                .read(diaryRepositoryProvider)
                .repeatMeal(edited, day, slot.id);
            if (context.mounted && db.session == session) {
              showDayOnToday(ref, day);
              showDiaryUndo(context, ref, ids, slot);
            }
          } on Object catch (error) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    error is StateError ? l10n.copyConflict : l10n.errorGeneric,
                  ),
                ),
              );
            }
          }
        },
      ),
    );
  }
}

class _Portions extends StatefulWidget {
  const _Portions({
    required this.history,
    required this.meal,
    required this.day,
    required this.today,
  });
  final Map<String, List<DiaryEntry>> history;
  final String meal;
  final String day;
  final String today;
  @override
  State<_Portions> createState() => _PortionsState();
}

class _PortionsState extends State<_Portions> {
  late String source = widget.history.keys.first;
  final fields = <int, TextEditingController>{};
  final excluded = <int>{};

  TextEditingController field(DiaryEntry e, String locale) =>
      fields.putIfAbsent(
        e.id,
        () => TextEditingController(
          text: formatInputNumber(e.amount, locale, maxDecimals: 4),
        ),
      );

  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = l10n.localeName;
    final entries = widget.history[source]!;
    final selected = entries.where((e) => !excluded.contains(e.id)).toList();
    final edited = <DiaryEntry>[];
    for (final e in selected) {
      final controller = field(e, locale);
      final amount =
          controller.text == formatInputNumber(e.amount, locale, maxDecimals: 4)
          ? e.amount
          : parseEntryAmount(controller.text, locale);
      if (amount != null) edited.add(e.copyWith(amount: amount));
    }
    final valid = edited.isNotEmpty && edited.length == selected.length;
    final kcal = edited.fold<double>(
      0,
      (sum, e) => sum + (e.kcal ?? 0) * e.amount / 100,
    );
    String date(String day) => dayLabel(day, today: widget.today, l10n: l10n);
    final sourceDate = DateFormat.MMMd(locale).format(parseDayKey(source));
    return AlertDialog(
      scrollable: true,
      title: Text(widget.meal),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.copyDay(date(widget.day))),
          if (valid)
            Semantics(
              liveRegion: true,
              child: Text(
                edited.any((e) => e.kcal == null)
                    ? l10n.copyIncomplete
                    : l10n.photoTotal(l10n.unitKcal(formatKcal(kcal, locale))),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),

          if (widget.history.length > 1)
            TextButton.icon(
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(l10n.copySource(sourceDate)),
              onPressed: () async {
                final picked = await showChoiceSheet(
                  context,
                  title: l10n.copySourceTitle,
                  current: source,
                  options: {
                    for (final day in widget.history.keys) day: date(day),
                  },
                );
                if (mounted && picked != null) setState(() => source = picked);
              },
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(l10n.copySource(sourceDate)),
            ),
          for (final e in entries) ...[
            if (entries.length > 1)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: !excluded.contains(e.id),
                title: Text(e.name.isEmpty ? l10n.productUnknownName : e.name),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    excluded.remove(e.id);
                  } else {
                    excluded.add(e.id);
                  }
                }),
              )
            else
              Text(e.name.isEmpty ? l10n.productUnknownName : e.name),
            if (!excluded.contains(e.id)) ...[
              const SizedBox(height: 8),
              AmountField(
                key: ValueKey(e.id),
                controller: field(e, locale),
                isLiquid: e.isLiquid,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, edited) : null,
          child: Text(l10n.photoAddEntries(selected.length)),
        ),
      ],
    );
  }
}
