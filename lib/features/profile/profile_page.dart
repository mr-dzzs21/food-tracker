import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/dark_style.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/card_list.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/eating_disorder_help.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/icon_square.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/section_header.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../diary/diary_repository.dart';
import '../fasting/fasting_repository.dart';
import '../goals/goals_repository.dart';
import '../live_activity/live_activities.dart';
import '../live_activity/live_activity_service.dart';
import '../onboarding/onboarding_controller.dart';
import '../photo/meal_recognizer.dart';
import '../pro/paywall_page.dart';
import '../pro/pro_status.dart';
import '../pro/pro_store.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';
import '../recipes/recipe_repository.dart';
import '../reminders/reminder_settings.dart';
import '../reminders/reminders.dart';
import '../stats/stats_providers.dart';
import '../water/water_repository.dart';
import '../weight/weight_sheet.dart';
import 'appearance_sheet.dart';
import 'backup_page.dart';
import 'health_page.dart';

/// Tab "Profil": daily goal and all settings.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final themeMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final darkStyle = ref.watch(darkStyleProvider).value ?? defaultDarkStyle;
    final language = _LanguageChoice.of(ref.watch(localeProvider).value);
    final photoAllowed = ref.watch(mealAiConsentProvider).value ?? false;
    final showPhotoConsent =
        ref.watch(mealRecognizerProvider).isAvailable || photoAllowed;
    // Only builds with the AI server sell Pro (it unlocks the server's AI).
    final showPro = ref.watch(mealAiServerProvider) != null;
    final remindersOn = ref.watch(reminderSettingsProvider).value?.enabled;
    // Only on iPhones with iOS 16.2 or newer.
    final liveActivity = ref.watch(liveActivityAvailabilityProvider).value;
    final showLiveActivity =
        liveActivity != null &&
        liveActivity != LiveActivityAvailability.unsupported;

    final colors = context.appColors;
    final palettes = colors.mealPalettes;
    // A tinted icon square per row, in the colours of the meal cards.
    Widget icon(IconData icon, MealPalette palette) => IconSquare(
      icon: icon,
      background: palette.background,
      foreground: palette.icon,
    );

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.xl),
        children: [
          // The cards glide in one after the other the first time.
          for (final (index, child) in <Widget>[
            PageHeader(title: l10n.tabProfile, large: true),
            const _GoalCard(),
            if (showPro)
              // Its own card, with air to the goal card above.
              Padding(
                padding: const EdgeInsets.only(top: Spacing.l),
                child: _Group(
                  children: [
                    _ProRow(
                      leading: icon(
                        Icons.workspace_premium_rounded,
                        palettes[1],
                      ),
                    ),
                  ],
                ),
              ),
            SectionHeader(l10n.profileSettingsTitle),
            _Group(
              children: [
                // The questions of the onboarding again (also for those who
                // skipped it).
                CardRow(
                  leading: icon(Icons.auto_awesome_rounded, palettes[1]),
                  title: l10n.onboardingRedo,
                  subtitle: l10n.onboardingRedoText,
                  onTap: () => context.push(Routes.onboarding),
                ),
                CardRow(
                  leading: icon(Icons.restaurant_rounded, palettes[0]),
                  title: l10n.mealsTitle,
                  subtitle: l10n.mealsSubtitle,
                  onTap: () => context.push(Routes.meals),
                ),
                CardRow(
                  leading: icon(Icons.kitchen_rounded, palettes[1]),
                  title: l10n.myFoodsTitle,
                  onTap: () => context.push(Routes.myFoods),
                ),
                CardRow(
                  leading: icon(Icons.monitor_weight_outlined, palettes[2]),
                  title: l10n.weightTargetTitle,
                  subtitle: switch (ref.watch(targetWeightProvider).value) {
                    final kg? => l10n.weightKg(formatKg(kg, l10n.localeName)),
                    null => l10n.profileTargetWeightNone,
                  },
                  onTap: () => showTargetWeightSheet(context),
                ),
                CardRow(
                  leading: icon(Icons.notifications_rounded, palettes[3]),
                  title: l10n.profileReminders,
                  subtitle: switch (remindersOn) {
                    true => l10n.profileRemindersOn,
                    false => l10n.profileRemindersOff,
                    null => null,
                  },
                  onTap: () => context.push(Routes.reminders),
                ),
                if (showLiveActivity)
                  _LiveActivityRow(
                    allowedBySystem:
                        liveActivity == LiveActivityAvailability.enabled,
                    leading: icon(Icons.donut_large_rounded, palettes[1]),
                  ),
                CardRow(
                  leading: icon(Icons.dark_mode_rounded, palettes[2]),
                  title: l10n.profileTheme,
                  // "Dunkel · Abendhimmel"; light alone needs no dark design.
                  subtitle: themeMode == ThemeMode.light
                      ? _themeLabel(themeMode, l10n)
                      : '${_themeLabel(themeMode, l10n)} · '
                            '${darkStyleName(darkStyle, l10n)}',
                  onTap: () => showAppearanceSheet(context),
                ),
                CardRow(
                  leading: icon(Icons.language_rounded, palettes[4]),
                  title: l10n.profileLanguage,
                  subtitle: language.label(l10n),
                  onTap: () => _chooseLanguage(context, ref, language),
                ),
                // Only in builds with an AI – and always while the permission
                // is given, so it can be taken back at any time.
                if (showPhotoConsent)
                  _PhotoConsentRow(
                    allowed: photoAllowed,
                    leading: icon(Icons.photo_camera_rounded, palettes[0]),
                  ),
              ],
            ),
            SectionHeader(l10n.profileDataTitle),
            _Group(
              children: [
                CardRow(
                  leading: icon(Icons.favorite_border_rounded, palettes[3]),
                  title: healthName(),
                  subtitle: l10n.healthRead,
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(builder: (_) => const HealthPage()),
                  ),
                ),
                CardRow(
                  leading: icon(Icons.folder_rounded, palettes[1]),
                  title: l10n.backupTitle,
                  subtitle: l10n.backupSubtitle,
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(builder: (_) => const BackupPage()),
                  ),
                ),
              ],
            ),
            SectionHeader(l10n.profileInfoTitle),
            _Group(
              children: [
                CardRow(
                  leading: icon(Icons.support_rounded, palettes[5]),
                  title: l10n.helpEdTitle,
                  onTap: () => showEatingDisorderHelp(context),
                ),
                CardRow(
                  leading: icon(Icons.info_rounded, palettes[3]),
                  title: l10n.profileAbout,
                  onTap: () => context.push(Routes.about),
                ),
                // In the "hoch" rating colours: it cannot be undone.
                CardRow(
                  leading: IconSquare(
                    icon: Icons.delete_forever_rounded,
                    background: colors.ratingHighBg,
                    foreground: colors.ratingHigh,
                  ),
                  title: l10n.profileDeleteAll,
                  titleColor: colors.ratingHigh,
                  showChevron: false,
                  onTap: () => _deleteAllData(context, ref),
                ),
              ],
            ),
          ].indexed)
            Entrance(page: 'profile', index: index, child: child),
        ],
      ),
    );
  }

  Future<void> _chooseLanguage(
    BuildContext context,
    WidgetRef ref,
    _LanguageChoice current,
  ) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showChoiceSheet(
      context,
      title: l10n.profileLanguage,
      current: current,
      options: {
        for (final choice in _LanguageChoice.values) choice: choice.label(l10n),
      },
    );
    // The app watches the setting, so all texts switch at once.
    if (chosen != null) {
      await ref.read(localeProvider.notifier).set(chosen.locale);
    }
  }

  Future<void> _deleteAllData(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.profileDeleteAllTitle,
      message: l10n.profileDeleteAllText,
      confirmLabel: l10n.profileDeleteAllConfirm,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    // Read before the settings are cleared (the language may change).
    final done = l10n.profileDeleteAllDone;
    // No reminder and no Live Activity may stay for a diary that no longer
    // exists.
    await ref.read(remindersProvider).clearAll();
    await ref.read(liveActivitiesProvider).endAll();
    if (!context.mounted) return;
    // Diary, foods and goal go; the four default meals come back.
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    await ref.read(databaseProvider).deleteAllData();
    if (!context.mounted) return;
    // Theme, language, reminders and the hidden cards are reset too.
    await clearAllSettings(ref);
    if (!context.mounted) return;
    ref
      ..invalidate(recipeSuggestionsProvider)
      ..invalidate(fastingHintSeenProvider)
      ..invalidate(fastingPlanProvider)
      ..invalidate(onboardingStatusProvider)
      ..invalidate(lookPreviewProvider)
      ..invalidate(lastAmountProvider)
      ..invalidate(reminderSettingsProvider)
      ..invalidate(reminderCardDismissedProvider)
      ..invalidate(liveActivitySettingProvider)
      ..invalidate(waterGoalProvider)
      ..invalidate(waterGlassProvider)
      ..invalidate(selectedDayProvider)
      ..invalidate(selectedPeriodProvider);
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }
}

String _themeLabel(ThemeMode mode, AppLocalizations l10n) => switch (mode) {
  ThemeMode.system => l10n.settingSystem,
  ThemeMode.light => l10n.themeLight,
  ThemeMode.dark => l10n.themeDark,
};

/// The three choices on "Sprache". An enum instead of `Locale?`, because
/// `null` ("follow the system") cannot be a value of a radio button.
enum _LanguageChoice {
  system(null),
  german(Locale('de')),
  english(Locale('en'));

  const _LanguageChoice(this.locale);
  final Locale? locale;

  static _LanguageChoice of(Locale? locale) => switch (locale?.languageCode) {
    'de' => german,
    'en' => english,
    _ => system,
  };

  String label(AppLocalizations l10n) => switch (this) {
    system => l10n.settingSystem,
    german => l10n.languageGerman,
    english => l10n.languageEnglish,
  };
}

/// "KI-Foto erlaubt" with a switch. Switching on opens the consent page
/// (the user should read what is sent first); switching off takes the
/// permission back at once – as easy as giving it.
class _PhotoConsentRow extends ConsumerWidget {
  const _PhotoConsentRow({required this.allowed, required this.leading});

  final bool allowed;
  final Widget leading;

  Future<void> _set(BuildContext context, WidgetRef ref, bool allow) async {
    if (allow) {
      await context.push<bool>(Routes.photoConsent);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final withdrawn = AppLocalizations.of(context).profilePhotoConsentWithdrawn;
    await ref.read(mealAiConsentProvider.notifier).withdraw();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(withdrawn)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Row and switch are one control for screen readers.
    return MergeSemantics(
      child: CardRow(
        leading: leading,
        title: l10n.profilePhotoConsent,
        subtitle: allowed
            ? l10n.profilePhotoConsentOn
            : l10n.profilePhotoConsentOff,
        trailing: Switch.adaptive(
          value: allowed,
          onChanged: (value) => _set(context, ref, value),
        ),
        onTap: () => _set(context, ref, !allowed),
      ),
    );
  }
}

/// "Live-Aktivität" with a switch (on by default): kcal left and the macros
/// on the Lock Screen and in the Dynamic Island. When Live Activities are off
/// in the iOS settings, the subtitle says where to turn them on.
class _LiveActivityRow extends ConsumerWidget {
  const _LiveActivityRow({
    required this.allowedBySystem,
    required this.leading,
  });

  final bool allowedBySystem;
  final Widget leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final enabled = ref.watch(liveActivitySettingProvider).value ?? false;
    void set(bool value) => ref.read(liveActivitiesProvider).setEnabled(value);
    // Row and switch are one control for screen readers.
    return MergeSemantics(
      child: CardRow(
        leading: leading,
        title: l10n.profileLiveActivity,
        subtitle: allowedBySystem
            ? l10n.profileLiveActivityText
            : l10n.profileLiveActivityDisabled,
        trailing: Switch.adaptive(value: enabled, onChanged: set),
        onTap: () => set(!enabled),
      ),
    );
  }
}

/// A [CardGroup] with the page's side padding.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
    child: CardGroup(children: children),
  );
}

/// The summary card: "Dein Tagesziel" with the big kcal number and the
/// macros, or "Noch kein Ziel"; a tonal button opens the goal page.
class _GoalCard extends ConsumerWidget {
  const _GoalCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    final goal = ref.watch(goalProvider).value;
    final macros = goal == null ? '' : _macroText(goal, l10n);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.s, Spacing.l, 0),
      child: SummaryCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.profileGoalTitle,
                style: PageHeader.overlineStyle(context),
              ),
            ),
            const SizedBox(height: Spacing.xs),
            if (goal == null) ...[
              Text(l10n.profileGoalNone, style: theme.textTheme.headlineSmall),
              const SizedBox(height: Spacing.xs),
              Text(l10n.profileGoalNoneText, style: theme.textTheme.bodySmall),
            ] else ...[
              Text(
                l10n.profileGoalKcal(formatKcal(goal.kcal.toDouble(), locale)),
                style: theme.textTheme.headlineMedium,
              ),
              if (macros.isNotEmpty) ...[
                const SizedBox(height: Spacing.xs),
                Text(macros, style: theme.textTheme.bodySmall),
              ],
            ],
            const SizedBox(height: Spacing.m),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                icon: goal == null ? Icons.flag_rounded : Icons.tune_rounded,
                onPressed: () => context.push(Routes.goal),
                label: goal == null
                    ? l10n.profileGoalSet
                    : l10n.profileGoalChange,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Eiweiß: 64 g · Kohlenhydrate: 338 g · Fett: 77 g" (only the set ones).
String _macroText(UserGoalRow goal, AppLocalizations l10n) => [
  for (final (nutrient, grams) in [
    (Nutrient.protein, goal.protein),
    (Nutrient.carbs, goal.carbs),
    (Nutrient.fat, goal.fat),
  ])
    if (grams != null)
      l10n.nutrientWithValue(
        nutrientName(nutrient, l10n),
        l10n.unitGrams(formatGrams(grams, l10n.localeName)),
      ),
].join(' · ');

/// „Mealtrack AI Pro“: the free AI actions left, or until when Pro runs.
class _ProRow extends ConsumerWidget {
  const _ProRow({required this.leading});

  final Widget leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(proStatusProvider).value;
    return CardRow(
      leading: leading,
      title: l10n.proTitle,
      subtitle: switch (status) {
        ProStatus(pro: true, :final expiresAt?) => l10n.profileProUntil(
          formatProDate(expiresAt, l10n.localeName),
        ),
        ProStatus(pro: true) => l10n.proActiveTitle,
        ProStatus(:final freeLeft?) => l10n.profileProFree(
          freeLeft,
          proFreeActions,
        ),
        _ => l10n.profileProUnknown,
      },
      onTap: () => openPaywall(context),
    );
  }
}
