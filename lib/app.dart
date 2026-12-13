import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/clock.dart';
import 'core/keyboard.dart';
import 'core/messenger.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/dark_style.dart';
import 'data/settings_repository.dart';
import 'features/fasting/fasting_alerts.dart';
import 'features/live_activity/live_activities.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/pro/pro_status.dart';
import 'features/reminders/reminders.dart';
import 'l10n/app_localizations.dart';
import 'router.dart';

/// The root widget: theme, language and navigation.
class FoodTrackerApp extends ConsumerStatefulWidget {
  const FoodTrackerApp({super.key});

  @override
  ConsumerState<FoodTrackerApp> createState() => _FoodTrackerAppState();
}

class _FoodTrackerAppState extends ConsumerState<FoodTrackerApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back in the foreground – maybe on a new day: "Heute" moves on, the
    // reminders of the next days are planned again and the Live Activity
    // comes back (Apple ends it after 8 hours; after midnight it shows today).
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(todayProvider.notifier).refresh();
        ref.read(remindersProvider).requestSync();
        ref.invalidate(liveActivityAvailabilityProvider);
        ref.read(liveActivitiesProvider).appOpened();
        // A renewal, a refund or a purchase that reached Apple while our
        // server was not reachable: ask the server again.
        unawaited(ref.read(proStatusProvider.notifier).sync());
      },
    );
    // After the first frame (the router exists then): a tapped notification
    // that started the app opens its page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(remindersProvider).start());
      ref.read(liveActivitiesProvider).start();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the reminders, the Live Activity and the fasting alerts
    // listening to the diary (Riverpod pauses providers nobody listens to; a
    // `read` alone would not be enough).
    ref
      ..watch(remindersProvider)
      ..watch(liveActivitiesProvider)
      ..watch(fastingAlertsProvider);
    // Keeps the Pro status alive from the start: it listens to Apple's
    // purchases (also those that finish while the app starts) and syncs.
    ref.listen(proStatusProvider, (_, _) {});
    // While the settings are still loading, follow the system. A look picked
    // in the onboarding shows at once, before it is saved.
    final preview = ref.watch(lookPreviewProvider);
    final themeMode = preview == null
        ? ref.watch(themeModeProvider).value ?? ThemeMode.system
        : themeModeOf(preview);
    final darkStyle =
        (preview == null ? null : darkStyleOf(preview)) ??
        ref.watch(darkStyleProvider).value ??
        defaultDarkStyle;
    final locale = ref.watch(localeProvider).value;

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      scaffoldMessengerKey: ref.watch(appMessengerKeyProvider),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark, darkStyle: darkStyle),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // Use the delegates from material_ui, not the generated
      // `AppLocalizations.localizationsDelegates` (those point to the old
      // built-in Material library and break German texts in dialogs).
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // A tap outside a text field closes the keyboard (see keyboard.dart).
      builder: (context, child) =>
          CloseKeyboardOnTapOutside(child: child ?? const SizedBox.shrink()),
    );
  }
}
