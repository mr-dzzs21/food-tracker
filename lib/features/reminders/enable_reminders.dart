import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'notification_service.dart';
import 'reminder_settings.dart';

/// Turns reminders on – asked in context (the Profile switch or the card on
/// "Heute"), never at app start: first the system question, then all four
/// kinds are switched on. If the system says no, a dialog explains where
/// to allow notifications. Returns whether reminders are on now.
///
/// [confirm]: show "Erinnerungen sind an …" as a SnackBar (from "Heute",
/// where the user does not see the settings).
Future<bool> turnOnReminders(
  BuildContext context,
  WidgetRef ref, {
  bool confirm = false,
}) async {
  final service = ref.read(notificationServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  final done = AppLocalizations.of(context).remindersEnabledSnack;
  bool allowed;
  try {
    allowed = await service.requestPermission();
  } on Object catch (error) {
    if (!isPlatformError(error)) rethrow;
    allowed = false;
  }
  if (!context.mounted) return false;
  if (!allowed) {
    await showNotificationsDeniedDialog(context, service);
    return false;
  }
  await ref.read(reminderSettingsProvider.notifier).enable();
  if (confirm) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(done)));
  }
  return true;
}

/// "Mitteilungen sind aus" with the way to allow them in the system
/// settings (iPhone or Android wording) and a button that opens them.
Future<void> showNotificationsDeniedDialog(
  BuildContext context,
  NotificationService service,
) async {
  final openSettings = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(l10n.remindersDeniedTitle),
        content: Text(notificationsDeniedText(l10n)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionClose),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.remindersOpenSettings),
          ),
        ],
      );
    },
  );
  if (openSettings ?? false) {
    try {
      await service.openSettings();
    } on Object catch (error) {
      if (!isPlatformError(error)) rethrow;
    }
  }
}

/// How to allow notifications on this phone.
String notificationsDeniedText(AppLocalizations l10n) =>
    defaultTargetPlatform == TargetPlatform.iOS
    ? l10n.remindersDeniedIos
    : l10n.remindersDeniedAndroid;
