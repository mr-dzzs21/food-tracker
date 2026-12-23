import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/dark_style.dart';

// Small user settings (theme, language, a dismissed hint) are stored as
// key/value pairs on the device with shared_preferences. Everything bigger
// lives in the drift database.

/// Gives access to the key/value store. Tests can override it.
final sharedPreferencesProvider = Provider<SharedPreferencesAsync>(
  (ref) => SharedPreferencesAsync(),
);

/// Light, dark or follow the system. Default: follow the system.
class ThemeModeSetting extends AsyncNotifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  Future<ThemeMode> build() async {
    final name = await ref.read(sharedPreferencesProvider).getString(_key);
    return ThemeMode.values.asNameMap()[name] ?? ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    state = AsyncData(mode);
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = AsyncNotifierProvider<ThemeModeSetting, ThemeMode>(
  ThemeModeSetting.new,
);

/// The dark design ([DarkStyle]); [defaultDarkStyle] until chosen.
class DarkStyleSetting extends AsyncNotifier<DarkStyle> {
  static const key = 'dark_style';

  @override
  Future<DarkStyle> build() async => DarkStyle.fromName(
    await ref.read(sharedPreferencesProvider).getString(key),
  );

  Future<void> set(DarkStyle style) async {
    state = AsyncData(style);
    await ref.read(sharedPreferencesProvider).setString(key, style.name);
  }
}

final darkStyleProvider = AsyncNotifierProvider<DarkStyleSetting, DarkStyle>(
  DarkStyleSetting.new,
);

/// The app language: `null` = follow the device, otherwise `de` or `en`.
class LocaleSetting extends AsyncNotifier<Locale?> {
  static const _key = 'locale';

  /// Languages the app is translated into.
  static const supported = ['de', 'en'];

  @override
  Future<Locale?> build() async {
    final code = await ref.read(sharedPreferencesProvider).getString(_key);
    return supported.contains(code) ? Locale(code!) : null;
  }

  Future<void> set(Locale? locale) async {
    state = AsyncData(locale);
    final prefs = ref.read(sharedPreferencesProvider);
    if (locale == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, locale.languageCode);
    }
  }
}

final localeProvider = AsyncNotifierProvider<LocaleSetting, Locale?>(
  LocaleSetting.new,
);

/// Whether the user closed the "Ziel festlegen" card on the Today screen.
class GoalCardDismissed extends AsyncNotifier<bool> {
  static const _key = 'goal_card_dismissed';

  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> dismiss() async {
    state = const AsyncData(true);
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
  }

  /// Shows the card again (used by "Alle Daten löschen").
  Future<void> reset() async {
    state = const AsyncData(false);
    await ref.read(sharedPreferencesProvider).remove(_key);
  }
}

final goalCardDismissedProvider =
    AsyncNotifierProvider<GoalCardDismissed, bool>(GoalCardDismissed.new);

/// The weight the user wants to reach, in kg; `null` when none is set.
/// Optional: shown as a line in the weight chart on "Statistik".
class TargetWeightSetting extends AsyncNotifier<double?> {
  static const _key = 'target_weight_kg';

  @override
  Future<double?> build() =>
      ref.read(sharedPreferencesProvider).getDouble(_key);

  /// Sets the target, or removes it with `null`.
  Future<void> set(double? kg) async {
    state = AsyncData(kg);
    final prefs = ref.read(sharedPreferencesProvider);
    if (kg == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setDouble(_key, kg);
    }
  }
}

final targetWeightProvider =
    AsyncNotifierProvider<TargetWeightSetting, double?>(
      TargetWeightSetting.new,
    );

/// The streak milestone the user was last congratulated on, as
/// `<first day of the streak>:<days>` – so a new streak congratulates
/// again at 3 days without any reset.
class StreakCelebrated extends AsyncNotifier<String?> {
  static const _key = 'streak_celebrated';

  @override
  Future<String?> build() =>
      ref.read(sharedPreferencesProvider).getString(_key);

  Future<void> set(String milestone) async {
    state = AsyncData(milestone);
    await ref.read(sharedPreferencesProvider).setString(_key, milestone);
  }
}

final streakCelebratedProvider =
    AsyncNotifierProvider<StreakCelebrated, String?>(StreakCelebrated.new);

/// Version of the AI consent text. Raise it when the text changes in a
/// way people must agree to again (for example another AI company): then
/// everyone sees the consent page once more before the next AI request.
/// 2: covers all AI features (photo, label, "Mit KI schätzen", recipes),
/// not only KI-Foto.
/// 3: names Cloudflare and Anthropic and links the privacy notice.
/// 4: asks for confirmation of the minimum age in the app's privacy notice.
const mealAiConsentVersion = 4;
const aiMinimumAge = 16;
const aiAgeBlockedKey = 'under16';

final aiAgeBlockedProvider = FutureProvider<bool>((ref) async {
  return await ref.watch(sharedPreferencesProvider).getBool(aiAgeBlockedKey) ??
      false;
});

/// Whether the user allowed the AI features: photos, search terms and
/// recipe requests may go to the app's server and to Anthropic's AI (Apple
/// App Review 5.1.2(i) asks for this before any personal data goes to a
/// third-party AI). Default: not allowed. Asked by `ensureAiConsent`
/// (lib/features/photo/ai_consent.dart).
///
/// Stored as the version of the text the user agreed to, see
/// [mealAiConsentVersion].
class MealAiConsent extends AsyncNotifier<bool> {
  static const _key = 'meal_ai_consent_version';

  @override
  Future<bool> build() async {
    final prefs = ref.watch(sharedPreferencesProvider);
    final version = await prefs.getInt(_key);
    return (version ?? 0) >= mealAiConsentVersion &&
        await prefs.getBool(aiAgeBlockedKey) != true;
  }

  Future<void> allow() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (await prefs.getBool(aiAgeBlockedKey) == true || !ref.mounted) return;
    await prefs.setInt(_key, mealAiConsentVersion);
    if (ref.mounted) state = const AsyncData(true);
  }

  /// Takes the permission back: no photo is sent any more.
  Future<void> withdraw() async {
    state = const AsyncData(false);
    await ref.read(sharedPreferencesProvider).remove(_key);
  }
}

final mealAiConsentProvider = AsyncNotifierProvider<MealAiConsent, bool>(
  MealAiConsent.new,
);

/// The random id KI-Foto sends to the app's server, so the server can count
/// usage against the current allowance. Made on the first request and
/// kept only on this device; linked to nothing (the app has no account).
/// "Alle Daten löschen" removes it – the next photo gets a new one.
class MealAiInstallId {
  MealAiInstallId(this._preferences, {Random? random})
    : _random = random ?? Random.secure();

  static const key = 'meal_ai_install_id';

  final SharedPreferencesAsync _preferences;
  final Random _random;

  /// The stored id, or a new one (stored before it is returned).
  Future<String> get() async {
    final stored = await _preferences.getString(key);
    if (stored != null && isUuid(stored)) return stored;
    final id = randomUuidV4(_random);
    await _preferences.setString(key, id);
    return id;
  }
}

final mealAiInstallIdProvider = Provider<MealAiInstallId>(
  (ref) => MealAiInstallId(ref.watch(sharedPreferencesProvider)),
);

/// A random UUID (version 4), for example
/// `3f2c8a9e-1b7d-4c2a-9e5f-0a1b2c3d4e5f`.
String randomUuidV4(Random random) {
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10xx
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Whether [text] is a UUID in lower case.
bool isUuid(String text) => _uuid.hasMatch(text);

/// Removes every stored setting (used by "Alle Daten löschen"), also the
/// KI-Foto permission and the KI-Foto install id.
Future<void> clearAllSettings(WidgetRef ref) async {
  await ref.read(sharedPreferencesProvider).clear();
  ref
    ..invalidate(sessionKeyProvider)
    ..invalidate(minorSettingProvider)
    ..invalidate(aiAgeBlockedProvider)
    ..invalidate(darkStyleProvider)
    ..invalidate(themeModeProvider)
    ..invalidate(localeProvider)
    ..invalidate(goalCardDismissedProvider)
    ..invalidate(mealAiConsentProvider)
    ..invalidate(targetWeightProvider)
    ..invalidate(streakCelebratedProvider);
}

/// A confirmed under-18 answer also applies without a calculated goal.
/// No date of birth or unconfirmed age is persisted.
class MinorSetting extends AsyncNotifier<bool> {
  static const key = 'under18';
  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(key) ?? false;
  Future<void> recordAge(int age) => set(age < 18, blockAi: age < aiMinimumAge);

  Future<void> set(bool minor, {required bool blockAi}) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (blockAi) {
      await ref.read(mealAiConsentProvider.notifier).withdraw();
    }
    await prefs.setBool(aiAgeBlockedKey, blockAi);
    await prefs.setBool(key, minor || blockAi);
    if (ref.mounted) ref.invalidate(aiAgeBlockedProvider);
    if (ref.mounted) state = AsyncData(minor);
  }
}

final minorSettingProvider = AsyncNotifierProvider<MinorSetting, bool>(
  MinorSetting.new,
);

/// Recreate forms with private local input after reset or import.
final sessionKeyProvider = Provider<Object>((ref) => Object());
