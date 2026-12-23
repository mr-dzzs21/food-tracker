import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../data/database.dart';
import '../../data/diary_backup.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../diary/diary_repository.dart';
import '../fasting/fasting_repository.dart';
import '../onboarding/onboarding_controller.dart';
import '../recipes/recipe_repository.dart';
import '../reminders/reminders.dart';
import 'restore_preview.dart';

class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});
  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  final pass = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false;
  bool restore = false;
  bool reveal = false;
  void clearFields() {
    pass.clear();
    confirmation.clear();
    reveal = false;
  }

  String? note;
  @override
  void dispose() {
    pass.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> run() async {
    if (busy) return;
    final db = ref.read(databaseProvider);
    final l10n = AppLocalizations.of(context);
    setState(() {
      busy = true;
      reveal = false;
      note = null;
    });
    var failure = restore ? l10n.backupReadFailed : l10n.backupWriteFailed;
    try {
      FocusScope.of(context).unfocus();
      if (!restore) {
        final flags = await (
          ref.read(minorSettingProvider.future),
          ref.read(aiAgeBlockedProvider.future),
        ).wait;
        if (!mounted) return;
        final bytes = await DiaryBackup.export(
          db,
          pass.text,
          under18: flags.$1,
          under16: flags.$2,
        );
        if (!mounted) return;
        final now = ref.read(clockProvider).now();
        final time = [
          now.hour,
          now.minute,
          now.second,
        ].map((n) => n.toString().padLeft(2, '0')).join();
        final path = await FilePicker.saveFile(
          fileName: 'Mealtrack-${dayKeyOf(now)}-$time.mealtrack',
          bytes: bytes,
        );
        if (!mounted || path == null) return;
        note = l10n.backupSaved;
      } else {
        final file = (await FilePicker.pickFiles()).firstOrNull;
        if (!mounted || file == null) return;
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in file.readAsByteStream()) {
          if (bytes.length + chunk.length > maxBackupBytes) {
            throw const BackupTooLarge();
          }
          bytes.add(chunk);
        }
        if (!mounted) return;
        final backup = await DiaryBackup.decode(bytes.takeBytes(), pass.text);
        if (!mounted) return;
        final current = await inspectRestoreTarget(db);
        if (!mounted) return;
        final action = await Navigator.of(context).push<RestoreAction>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => RestorePreview(
              current: current.summary,
              incoming: backup.summary,
            ),
          ),
        );
        if (!mounted || action == null) return;
        if (action == RestoreAction.saveFirst) {
          restore = false;
          clearFields();
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        failure = l10n.backupRollback;
        final reminders = ref.read(remindersProvider);
        await backup.restore(db, expected: current);
        failure = l10n.backupSyncFailed;
        if (!mounted) return;
        messenger.clearSnackBars();
        messenger.removeCurrentSnackBar();
        ref
          ..invalidate(sessionKeyProvider)
          ..invalidate(lastAmountProvider)
          ..invalidate(recipeSuggestionsProvider)
          ..invalidate(selectedDayProvider);
        if (backup.under18) {
          final restricted = await ref.read(aiAgeBlockedProvider.future);
          if (!mounted) return;
          await ref
              .read(minorSettingProvider.notifier)
              .set(true, blockAi: backup.under16 || restricted);
        }
        if (!mounted) return;
        await ref.read(targetWeightProvider.notifier).set(null);
        if (!mounted) return;
        await ref
            .read(sharedPreferencesProvider)
            .remove(FastingHintSetting.key);
        if (!mounted) return;
        ref.invalidate(fastingHintSeenProvider);
        await ref
            .read(onboardingStatusProvider.notifier)
            .set(OnboardingStatus.done);
        if (!mounted) return;
        await reminders.clearAll();
        reminders.requestSync();
        if (!mounted) return;
        note = l10n.backupRestored;
      }
      clearFields();
    } on BackupTooLarge {
      note = l10n.backupTooLarge;
    } on Object {
      note = failure;
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          reveal = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final valid =
        pass.text.trim().length >= 12 &&
        (restore || pass.text == confirmation.text);
    Widget field(String label, TextEditingController controller) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextField(
        controller: controller,
        obscureText: !reveal || busy,
        enableSuggestions: false,
        autocorrect: false,
        enabled: !busy,
        decoration: InputDecoration(
          labelText: label,
          errorMaxLines: 3,
          errorText: controller.text.isEmpty
              ? null
              : controller == pass && pass.text.trim().length < 12
              ? l10n.backupTooShort
              : controller == confirmation && pass.text != confirmation.text
              ? l10n.backupMismatch
              : null,
          suffixIcon: controller == pass
              ? IconButton(
                  tooltip: reveal ? l10n.backupHide : l10n.backupShow,
                  onPressed: busy
                      ? null
                      : () => setState(() => reveal = !reveal),
                  icon: Icon(
                    reveal
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                )
              : null,
        ),
        onChanged: (_) => setState(() => note = null),
      ),
    );
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.backupTitle)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.backupInfo),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final r in [false, true])
                  ChoiceChip(
                    label: Text(r ? l10n.restoreDiary : l10n.exportDiary),
                    selected: restore == r,
                    onSelected: busy
                        ? null
                        : (_) => setState(() {
                            if (r == restore) return;
                            restore = r;
                            clearFields();
                            note = null;
                          }),
                  ),
              ],
            ),
            field(l10n.backupPassword, pass),
            if (!restore) field(l10n.repeatPassword, confirmation),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: valid && !busy ? run : null,
              child: Text(restore ? l10n.openBackup : l10n.exportDiary),
            ),
            if (busy) const LinearProgressIndicator(),
            if (note != null) Semantics(liveRegion: true, child: Text(note!)),
          ],
        ),
      ),
    );
  }
}
