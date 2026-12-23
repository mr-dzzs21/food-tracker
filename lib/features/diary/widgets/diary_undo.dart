import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/database.dart';
import '../../../l10n/app_localizations.dart';
import '../diary_repository.dart';

/// Undo targets this batch only, and is invalid after deletion or restore.
void showDiaryUndo(
  BuildContext context,
  WidgetRef ref,
  List<int> ids,
  MealSlot slot, {
  String? message,
}) {
  final l10n = AppLocalizations.of(context);
  final repo = ref.read(diaryRepositoryProvider);
  final db = ref.read(databaseProvider);
  final session = db.session;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message ??
              l10n.photoEntriesAdded(
                ids.length,
                mealSlotTextKey(slot),
                mealSlotName(slot, l10n),
              ),
        ),
        persist: false,
        action: SnackBarAction(
          label: l10n.actionUndo,
          onPressed: () {
            if (db.session != session) return;
            unawaited(
              repo.undoEntries(ids).catchError((Object error) {
                if (messenger.mounted && db.session == session) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.undoFailed)),
                  );
                }
              }),
            );
          },
        ),
      ),
    );
}
