import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../data/diary_backup.dart';
import '../../l10n/app_localizations.dart';

enum RestoreAction { saveFirst, replace }

/// A separate, scrollable confirmation. A tap outside or system Back cancels.
class RestorePreview extends StatefulWidget {
  const RestorePreview({
    super.key,
    required this.current,
    required this.incoming,
  });
  final DiarySummary current;
  final DiarySummary incoming;

  @override
  State<RestorePreview> createState() => _RestorePreviewState();
}

class _RestorePreviewState extends State<RestorePreview> {
  bool confirmed = false;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final date = DateFormat.yMMMd(l10n.localeName);
    Widget summary(String title, DiarySummary data) {
      final rows = [
        (l10n.backupEntries, data.entries),
        (l10n.backupFoods, data.foods),
        (l10n.backupWeight, data.weights),
        (l10n.backupWater, data.waterDays),
        (l10n.backupRecipes, data.recipes),
        (l10n.backupFasts, data.fasts),
      ];
      return Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
              const SizedBox(height: 8),
              if (data.first != null && data.last != null)
                Text(
                  l10n.backupPeriod(
                    date.format(parseDayKey(data.first!)),
                    date.format(parseDayKey(data.last!)),
                  ),
                ),
              const SizedBox(height: 6),
              for (final (label, count) in rows)
                if (count > 0 || label == l10n.backupEntries)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(child: Text(label)),
                          const SizedBox(width: 8),
                          Text(
                            count.toString(),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              const Divider(height: 22),
              Text(
                data.goal == null
                    ? l10n.profileGoalNone
                    : l10n.profileGoalKcal(
                        formatKcal(data.goal!.toDouble(), l10n.localeName),
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.restoreDiary)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary(l10n.backupNow, widget.current),
              summary(l10n.backupFromFile, widget.incoming),
              if (widget.incoming.entries == 0)
                Text(l10n.backupEmpty, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              Text(l10n.backupWarning),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.save_outlined),
                label: Text(l10n.backupBefore),
                onPressed: () =>
                    Navigator.pop(context, RestoreAction.saveFirst),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.backupSafety),
                value: confirmed,
                onChanged: (v) => setState(() => confirmed = v ?? false),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                ),
                onPressed: confirmed
                    ? () => Navigator.pop(context, RestoreAction.replace)
                    : null,
                child: Text(l10n.replaceDiary),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.actionCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
