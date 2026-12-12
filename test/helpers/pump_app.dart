import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/app_info.dart';
import 'package:food_tracker/core/clock.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/live_activity/live_activity_service.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/basic_foods_repository.dart';
import 'package:food_tracker/features/products/simple_foods.dart';
import 'package:food_tracker/features/products/simple_foods_repository.dart';
import 'package:food_tracker/features/reminders/notification_service.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fake_live_activity.dart';
import 'fake_notifications.dart';

/// "Now" in every test: Saturday, 14 November 2026, 12:00 local time.
final testNow = DateTime(2026, 11, 14, 12);

/// A fresh in-memory database (with the four default meals).
///
/// `closeStreamsSynchronously` stops drift's watch queries at once when the
/// last listener leaves. By default drift waits one event-loop turn with a
/// timer, and widget tests fail on timers that are still pending at the end.
AppDatabase newTestDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// An HTTP client that fails every request, so no test talks to the internet
/// by accident. Pass your own `MockClient` to simulate Open Food Facts.
http.Client offlineClient() =>
    MockClient((_) async => throw http.ClientException('no network in tests'));

/// Uses an empty in-memory store for shared_preferences.
void useInMemoryPreferences() {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
}

/// The standard overrides for widget and provider tests.
///
/// [basicFoods] are the BLS foods the search finds (none by default): the
/// real file is not loaded in tests, because that runs in a background
/// isolate that widget tests do not wait for. [simpleFoods] likewise (the
/// real asset loading also decodes larger files in an isolate).
/// [realFoodLists] keeps the real bundled lists instead (only for the
/// integration test on a simulator or device, where the isolate runs).
/// [clock] replaces the fixed clock at [now] (e.g. a clock a test moves on).
/// [notifications] records what the app plans (a fresh fake by default, so no
/// test talks to the phone's notification system). [liveActivities] likewise
/// for the Live Activity; by default the "phone" has none (like Android).
List<Override> testOverrides({
  required AppDatabase db,
  http.Client? client,
  DateTime? now,
  Clock? clock,
  List<BasicFood> basicFoods = const [],
  List<SimpleFood> simpleFoods = const [],
  bool realFoodLists = false,
  FakeNotificationService? notifications,
  FakeLiveActivityService? liveActivities,
}) {
  useInMemoryPreferences();
  return [
    databaseProvider.overrideWithValue(db),
    if (!realFoodLists) ...[
      basicFoodsLoaderProvider.overrideWithValue(
        () async => BasicFoodIndex(basicFoods),
      ),
      simpleFoodsLoaderProvider.overrideWithValue(
        () async => SimpleFoodIndex(simpleFoods),
      ),
    ],
    httpClientProvider.overrideWithValue(client ?? offlineClient()),
    clockProvider.overrideWithValue(clock ?? Clock.fixed(now ?? testNow)),
    sharedPreferencesProvider.overrideWithValue(SharedPreferencesAsync()),
    appVersionProvider.overrideWithValue('0.1.0-test'),
    notificationServiceProvider.overrideWithValue(
      notifications ?? FakeNotificationService(),
    ),
    liveActivityServiceProvider.overrideWithValue(
      liveActivities ??
          FakeLiveActivityService(
            availabilityValue: LiveActivityAvailability.unsupported,
          ),
    ),
  ];
}

/// Starts the whole app (router, tabs, theme) with test dependencies.
Future<void> pumpFoodTrackerApp(
  WidgetTester tester, {
  required AppDatabase db,
  http.Client? client,
  DateTime? now,
  Clock? clock,
  Locale locale = const Locale('de'),
  ThemeMode? themeMode,
  List<BasicFood> basicFoods = const [],
  List<SimpleFood> simpleFoods = const [],
  List<Override> extraOverrides = const [],
  Map<String, int> intPreferences = const {},
  Map<String, bool> boolPreferences = const {},
  Map<String, String> stringPreferences = const {},
  FakeNotificationService? notifications,
  FakeLiveActivityService? liveActivities,
  bool onboarding = false,
}) async {
  final overrides = testOverrides(
    db: db,
    client: client,
    now: now,
    clock: clock,
    basicFoods: basicFoods,
    simpleFoods: simpleFoods,
    notifications: notifications,
    liveActivities: liveActivities,
  );
  // The app reads its language (and theme) from the settings, so store them
  // there.
  final preferences = SharedPreferencesAsync();
  await preferences.setString('locale', locale.languageCode);
  if (themeMode != null) {
    await preferences.setString('theme_mode', themeMode.name);
  }
  // Other stored settings, e.g. the KI-Foto permission.
  for (final MapEntry(:key, :value) in intPreferences.entries) {
    await preferences.setInt(key, value);
  }
  for (final MapEntry(:key, :value) in boolPreferences.entries) {
    await preferences.setBool(key, value);
  }
  // Without [onboarding] the app starts as if it was done (it would open
  // itself after 5 s in every test with an empty diary).
  if (!onboarding) await preferences.setString('onboarding', 'done');
  for (final MapEntry(:key, :value) in stringPreferences.entries) {
    await preferences.setString(key, value);
  }
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [...overrides, ...extraOverrides],
      // Twinkling stars and the pulsing "+" never end: pumpAndSettle would
      // wait forever.
      child: const AmbientMotion(enabled: false, child: FoodTrackerApp()),
    ),
  );
  await tester.pumpAndSettle();
}

/// Shows a single [child] widget inside a themed, localised app, with the
/// standard test overrides. Use it for testing one screen or widget.
Future<void> pumpWidgetInApp(
  WidgetTester tester,
  Widget child, {
  required AppDatabase db,
  http.Client? client,
  DateTime? now,
  Locale locale = const Locale('de'),
  Brightness brightness = Brightness.light,
  List<BasicFood> basicFoods = const [],
  List<SimpleFood> simpleFoods = const [],
  List<Override> extraOverrides = const [],
  FakeNotificationService? notifications,
  FakeLiveActivityService? liveActivities,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...testOverrides(
          db: db,
          client: client,
          now: now,
          basicFoods: basicFoods,
          simpleFoods: simpleFoods,
          notifications: notifications,
          liveActivities: liveActivities,
        ),
        ...extraOverrides,
      ],
      child: AmbientMotion(
        enabled: false,
        child: MaterialApp(
          theme: buildTheme(brightness),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Records the vibrations the app asks for ("HapticFeedbackType.…"), until
/// the test ends.
List<String> recordHaptics(WidgetTester tester) {
  final haptics = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return haptics;
}
