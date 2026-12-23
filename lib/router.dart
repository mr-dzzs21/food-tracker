import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/clock.dart';
import 'core/keyboard.dart';
import 'core/widgets/app_nav_bar.dart';
import 'data/settings_repository.dart';
import 'features/diary/add_food_page.dart';
import 'features/diary/day_nutrients_page.dart';
import 'features/diary/diary_repository.dart';
import 'features/diary/today_page.dart';
import 'features/goals/goal_page.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/photo/label_photo_page.dart';
import 'features/photo/label_reader.dart';
import 'features/photo/meal_photo_page.dart';
import 'features/photo/photo_consent_page.dart';
import 'features/products/food_form_page.dart';
import 'features/products/product_page.dart';
import 'features/products/product_photo_page.dart';
import 'features/profile/about_page.dart';
import 'features/profile/meals_settings_page.dart';
import 'features/profile/my_foods_page.dart';
import 'features/profile/profile_page.dart';
import 'features/recipes/recipe_generator.dart';
import 'features/recipes/recipe_page.dart';
import 'features/recipes/recipe_repository.dart';
import 'features/recipes/recipes_page.dart';
import 'features/reminders/reminders_page.dart';
import 'features/scan/scanner_page.dart';
import 'features/stats/stats_page.dart';
import 'l10n/app_localizations.dart';

/// All screen addresses of the app in one place.
///
/// Always build locations with these helpers instead of typing paths, so a
/// typo cannot send the user to a missing page. Example:
/// `context.push(Routes.product('4001686301265'))`.
abstract final class Routes {
  static const today = '/today';
  static const recipes = '/recipes';
  static const stats = '/stats';
  static const statsGoal = '/stats/goal';

  /// Every nutrient of a [day], opened from a bar on "Statistik".
  static String statsDay(String day) => '/stats/day/$day';
  static const profile = '/profile';

  /// The questions for a new goal (new users, "Ziel neu berechnen").
  static const onboarding = '/onboarding';

  /// The onboarding as the first screen of a new user: there at once, no
  /// slide-in (see OnboardingGate).
  static const onboardingFirst = '/onboarding?first=1';
  static const goal = '/profile/goal';

  /// The goal page opened from "Heute" (same page, but on the Today tab, so
  /// "back" and saving return there).
  static const todayGoal = '/today/goal';

  /// "Heute" showing today, even if another day was picked: the link of
  /// the Live Activity (`foodtracker:///today/now`, see
  /// ios/FoodLiveActivity/FoodLiveActivityWidget.swift).
  static const todayNow = '/today/now';
  static const meals = '/profile/meals';
  static const myFoods = '/profile/my-foods';
  static const about = '/profile/about';

  /// Profile → "Erinnerungen" (notifications).
  static const reminders = '/profile/reminders';

  /// The KI-Foto consent page on its own (from the Profile switch).
  static const photoConsent = '/profile/photo-consent';

  static String addFood(String day, int mealId) => '/today/add/$day/$mealId';

  /// Every nutrient of a [day] (`yyyy-MM-dd`).
  static String dayNutrients(String day) => '/today/nutrients/$day';

  static String addFoodScan(String day, int mealId) =>
      '${addFood(day, mealId)}/scan';

  /// KI-Foto for this meal and day.
  static String addFoodPhoto(String day, int mealId) =>
      '${addFood(day, mealId)}/photo';

  /// "Foto vom Etikett" for this meal.
  static String addFoodLabel(String day, int mealId) =>
      '${addFood(day, mealId)}/label';

  /// The product page of a barcode. [fromSearch]: the code is from an Open
  /// Food Facts search hit, so it is not checked like a scanned code
  /// (`?from=search`, see ProductRepository.lookupBarcode).
  /// One of the AI's latest recipe suggestions (by its place in the list);
  /// [mealId] is the meal "Gekocht – eintragen" adds to.
  static String recipeIdea(int index, {int? mealId}) => _withQuery(
    '/recipes/idea/$index',
    {if (mealId != null) 'meal': '$mealId'},
  );

  /// A saved recipe (by its row id).
  static String savedRecipe(int id, {int? mealId}) =>
      _withQuery('/recipes/saved/$id', {if (mealId != null) 'meal': '$mealId'});

  static String product(
    String barcode, {
    String? day,
    int? mealId,
    bool fromSearch = false,
  }) => _withTarget('/product/$barcode', day, mealId, {
    if (fromSearch) 'from': 'search',
  });

  static String food(int id, {String? day, int? mealId}) =>
      _withTarget('/food/$id', day, mealId);

  /// "Foto hinzufügen" for a stored product without photo. Its own page
  /// (not below '/food/:id'), so pushing it does not stack a second
  /// product page.
  static String foodPhoto(int id) => '/food-photo/$id';

  static String newFood({String? barcode, String? day, int? mealId}) =>
      _withQuery('/food/new', {
        'barcode': ?barcode,
        'day': ?day,
        if (mealId != null) 'meal': '$mealId',
      });

  static String editFood(int id) => '/food/$id/edit';

  /// Adds `?day=…&meal=…` when the food should go to a specific meal, and
  /// [more] parameters.
  static String _withTarget(
    String path,
    String? day,
    int? mealId, [
    Map<String, String> more = const {},
  ]) => _withQuery(path, {
    'day': ?day,
    if (mealId != null) 'meal': '$mealId',
    ...more,
  });

  /// [path] plus the encoded [query]; no lonely `?` when [query] is empty.
  static String _withQuery(String path, Map<String, String> query) =>
      Uri(path: path, queryParameters: query.isEmpty ? null : query).toString();
}

/// Reads `?day=` (only if it is a real yyyy-MM-dd date).
String? _dayParam(GoRouterState state) {
  final day = state.uri.queryParameters['day'];
  return day != null && isDayKey(day) ? day : null;
}

/// Reads `?meal=` as a number.
int? _mealParam(GoRouterState state) =>
    int.tryParse(state.uri.queryParameters['meal'] ?? '');

/// The navigator above the tabs: pages pushed on it cover the bottom bar.
final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// The router of the app. Created in a provider so every test gets a fresh
/// one.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: Routes.today,
    // Every navigator (this one and one per tab) closes the keyboard when a
    // page opens, so it does not come back when that page closes.
    observers: [CloseKeyboardOnPush()],
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            observers: [CloseKeyboardOnPush()],
            routes: [
              GoRoute(
                path: Routes.today,
                builder: (_, _) => const TodayPage(),
                routes: [
                  GoRoute(path: 'goal', builder: (_, _) => const GoalPage()),
                  GoRoute(
                    path: 'nutrients/:day',
                    builder: (_, state) =>
                        DayNutrientsPage(day: state.pathParameters['day']!),
                  ),
                  GoRoute(
                    path: 'now',
                    redirect: (_, _) {
                      // Only a change is written: on a cold start this runs
                      // while the app is built, and the day is today anyway.
                      final today = todayKey(ref.read(clockProvider));
                      if (ref.read(selectedDayProvider) != today) {
                        ref.read(selectedDayProvider.notifier).today();
                      }
                      return Routes.today;
                    },
                  ),
                  // Over the tabs and the bar: the "+" of the bar opens it
                  // from every tab, and "back" returns to that tab. On a tab's
                  // own navigator it would stay in the tab the "+" was
                  // tapped on (go_router pushes there), even on Statistik.
                  // Below /today, so a link to it (reminder) has Heute
                  // underneath.
                  GoRoute(
                    path: 'add/:day/:mealId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => AddFoodPage(
                      day: state.pathParameters['day']!,
                      mealId: int.parse(state.pathParameters['mealId']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'scan',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => ScannerPage(
                          day: state.pathParameters['day']!,
                          mealId: int.parse(state.pathParameters['mealId']!),
                        ),
                      ),
                      GoRoute(
                        path: 'photo',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => MealPhotoPage(
                          day: state.pathParameters['day']!,
                          mealId: int.parse(state.pathParameters['mealId']!),
                        ),
                      ),
                      GoRoute(
                        path: 'label',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => LabelPhotoPage(
                          day: state.pathParameters['day']!,
                          mealId: int.parse(state.pathParameters['mealId']!),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [CloseKeyboardOnPush()],
            routes: [
              GoRoute(
                path: Routes.recipes,
                builder: (_, _) => Consumer(
                  builder: (_, ref, _) {
                    return RecipesPage(
                      key: ObjectKey(ref.watch(sessionKeyProvider)),
                    );
                  },
                ),
                routes: [
                  // Over the tabs, like a product page: the buttons at the
                  // bottom need the room of the bar.
                  GoRoute(
                    path: 'idea/:index',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => RecipePage.idea(
                      index: int.parse(state.pathParameters['index']!),
                      mealId: _mealParam(state),
                    ),
                  ),
                  GoRoute(
                    path: 'saved/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => RecipePage.saved(
                      id: int.parse(state.pathParameters['id']!),
                      mealId: _mealParam(state),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [CloseKeyboardOnPush()],
            routes: [
              GoRoute(
                path: Routes.stats,
                builder: (_, _) => const StatsPage(),
                routes: [
                  GoRoute(path: 'goal', builder: (_, _) => const GoalPage()),
                  GoRoute(
                    path: 'day/:day',
                    builder: (_, state) =>
                        DayNutrientsPage(day: state.pathParameters['day']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [CloseKeyboardOnPush()],
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (_, _) => const ProfilePage(),
                routes: [
                  GoRoute(path: 'goal', builder: (_, _) => const GoalPage()),
                  GoRoute(
                    path: 'meals',
                    builder: (_, _) => const MealsSettingsPage(),
                  ),
                  GoRoute(
                    path: 'my-foods',
                    builder: (_, _) => const MyFoodsPage(),
                  ),
                  GoRoute(path: 'about', builder: (_, _) => const AboutPage()),
                  GoRoute(
                    path: 'reminders',
                    builder: (_, _) => const RemindersPage(),
                  ),
                  GoRoute(
                    path: 'photo-consent',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const PhotoConsentPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Full-screen pages outside the tabs.
      GoRoute(
        path: Routes.onboarding,
        parentNavigatorKey: _rootNavigatorKey,
        // Slides up from the bottom like a sheet; as the first screen of a
        // new user it is simply there and fades out when closed.
        pageBuilder: (_, state) => state.uri.queryParameters['first'] == '1'
            ? CustomTransitionPage<void>(
                fullscreenDialog: true,
                transitionDuration: Duration.zero,
                reverseTransitionDuration: const Duration(milliseconds: 300),
                transitionsBuilder: (_, animation, _, child) =>
                    FadeTransition(opacity: animation, child: child),
                child: const OnboardingPage(),
              )
            : const MaterialPage(
                fullscreenDialog: true,
                child: OnboardingPage(),
              ),
      ),
      GoRoute(
        path: '/product/:barcode',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ProductPage.barcode(
          barcode: state.pathParameters['barcode']!,
          day: _dayParam(state),
          mealId: _mealParam(state),
          fromSearch: state.uri.queryParameters['from'] == 'search',
        ),
      ),
      GoRoute(
        path: '/food-photo/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            ProductPhotoPage(foodId: int.parse(state.pathParameters['id']!)),
      ),
      // '/food/new' must come before '/food/:id', otherwise "new" would be
      // read as an id.
      GoRoute(
        path: '/food/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => FoodFormPage(
          barcode: state.uri.queryParameters['barcode'],
          day: _dayParam(state),
          mealId: _mealParam(state),
          // From "Foto vom Etikett": the values the AI read. Not in the
          // link, so a restored page simply starts empty.
          fromLabel: switch (state.extra) {
            final LabelReading reading => reading,
            _ => null,
          },
        ),
      ),
      GoRoute(
        path: '/food/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ProductPage.food(
          foodId: int.parse(state.pathParameters['id']!),
          day: _dayParam(state),
          mealId: _mealParam(state),
        ),
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (_, state) =>
                FoodFormPage(foodId: int.parse(state.pathParameters['id']!)),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// The frame around the four tabs: the page of the current tab plus the
/// app's own floating navigation bar at the bottom. The page ends above the
/// bar, so the bar never covers text or buttons.
///
/// The bar shows Heute, Rezepte, Statistik and Profil, and the green "+"
/// next to them. The "+" adds food to the day shown on "Heute", in the meal that
/// fits the time of day (Profil → Mahlzeiten). Scanning a barcode is part
/// of adding food ("+" → "Barcode scannen"), so it has no tab of its own.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Kept loaded, so the "+" knows the meals at once.
    final slots = ref.watch(mealSlotsProvider).value;
    final showRecipes =
        ref.watch(recipeGeneratorProvider).isAvailable ||
        shell.currentIndex == 1 ||
        (ref.watch(savedRecipesProvider).value?.isNotEmpty ?? false);
    final tabs = [0, if (showRecipes) 1, 2, 3];
    return Scaffold(
      body: shell,
      bottomNavigationBar: AppNavBar(
        // The tabs are in the order of the branches (see the router).
        selectedIndex: tabs.indexOf(shell.currentIndex),
        // Tapping the open tab again goes back to its first page. A
        // keyboard left open on the old tab closes.
        onSelected: (index) {
          closeKeyboard();
          shell.goBranch(
            tabs[index],
            initialLocation: tabs[index] == shell.currentIndex,
          );
        },
        destinations: [
          AppNavDestination(icon: Icons.home_rounded, label: l10n.tabToday),
          if (showRecipes)
            AppNavDestination(
              icon: Icons.restaurant_menu_rounded,
              label: l10n.tabRecipes,
            ),
          AppNavDestination(
            icon: Icons.bar_chart_rounded,
            label: l10n.tabStats,
          ),
          AppNavDestination(icon: Icons.person_rounded, label: l10n.tabProfile),
        ],
        addLabel: l10n.navAddFood,
        onAdd: () {
          final now = ref.read(clockProvider).now();
          final slot = preselectMealSlot(slots ?? const [], minuteOfDay(now));
          if (slot == null) return;
          closeKeyboard();
          final day = ref.read(selectedDayProvider);
          unawaited(context.push(Routes.addFood(day, slot.id)));
        },
      ),
    );
  }
}
