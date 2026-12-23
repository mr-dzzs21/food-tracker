import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// App name shown in the task switcher
  ///
  /// In en, this message translates to:
  /// **'Mealtrack AI'**
  String get appTitle;

  /// No description provided for @tabToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get tabToday;

  /// Bottom bar tab with recipe ideas from the AI.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get tabRecipes;

  /// No description provided for @tabStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get tabStats;

  /// No description provided for @tabProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get tabProfile;

  /// The round green "+" in the middle of the navigation bar (screen reader label and tooltip)
  ///
  /// In en, this message translates to:
  /// **'Add food'**
  String get navAddFood;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @actionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get actionAdd;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @mealBreakfast.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get mealBreakfast;

  /// No description provided for @mealLunch.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get mealLunch;

  /// No description provided for @mealDinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get mealDinner;

  /// No description provided for @mealSnacks.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get mealSnacks;

  /// No description provided for @failureInvalidBarcode.
  ///
  /// In en, this message translates to:
  /// **'This barcode looks invalid. Please scan it again.'**
  String get failureInvalidBarcode;

  /// No description provided for @failureNotFound.
  ///
  /// In en, this message translates to:
  /// **'We don\'t know this product yet. You can add it yourself.'**
  String get failureNotFound;

  /// No description provided for @failureNotFood.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t seem to be a food product.'**
  String get failureNotFood;

  /// No description provided for @failureIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Nutrition values are missing for this product. You can fill them in yourself.'**
  String get failureIncomplete;

  /// No description provided for @failureOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Your diary still works – product search needs internet.'**
  String get failureOffline;

  /// No description provided for @failureTimeout.
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts isn\'t responding right now. Try again in a moment.'**
  String get failureTimeout;

  /// No description provided for @failureRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests in a short time. Wait a minute, then try again.'**
  String get failureRateLimited;

  /// No description provided for @failureServer.
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts has a problem right now. Try again later.'**
  String get failureServer;

  /// No description provided for @failureMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts is unavailable right now (maintenance or high load). Try again later.'**
  String get failureMaintenance;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorGeneric;

  /// Shown instead of the name when Open Food Facts has no name for a product (the stored name is empty)
  ///
  /// In en, this message translates to:
  /// **'Unknown product'**
  String get productUnknownName;

  /// Fallback name of a user-added meal without a name
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get mealUnnamed;

  /// Tooltip of the + button of a meal section. slot = breakfast/lunch/dinner/snacks for the built-in meals (for German articles: 'Zum Frühstück hinzufügen'), otherwise 'other'.
  ///
  /// In en, this message translates to:
  /// **'Add to {meal}'**
  String mealAddTooltip(String slot, String meal);

  /// Title of the selected day when it is today; date like '14. Nov.'
  ///
  /// In en, this message translates to:
  /// **'Today, {date}'**
  String dayTitleToday(String date);

  /// No description provided for @dayTitleYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday, {date}'**
  String dayTitleYesterday(String date);

  /// No description provided for @dayTitleTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow, {date}'**
  String dayTitleTomorrow(String date);

  /// Tooltip of the left arrow in the date switcher
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get dayPrevious;

  /// Tooltip of the right arrow in the date switcher
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get dayNext;

  /// Tooltip/semantics of the date title (opens a date picker)
  ///
  /// In en, this message translates to:
  /// **'Choose a day'**
  String get dayPick;

  /// Button that jumps back to today in the date switcher
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dayJumpToday;

  /// Small pill next to the date on Today when today is shown
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dayTodayBadge;

  /// No description provided for @todayGoalCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your daily goal'**
  String get todayGoalCardTitle;

  /// No description provided for @todayGoalCardButton.
  ///
  /// In en, this message translates to:
  /// **'Set goal'**
  String get todayGoalCardButton;

  /// Tooltip of the close button on the goal card
  ///
  /// In en, this message translates to:
  /// **'Hide this hint'**
  String get todayGoalCardDismiss;

  /// Small label under the big number in the calorie ring
  ///
  /// In en, this message translates to:
  /// **'kcal left'**
  String get todayRingLeft;

  /// Small label under the big number in the calorie ring (no goal set)
  ///
  /// In en, this message translates to:
  /// **'kcal eaten'**
  String get todayRingEaten;

  /// Small label under the big number when more was eaten than the goal. Neutral wording, never 'failed'.
  ///
  /// In en, this message translates to:
  /// **'kcal above your goal'**
  String get todayRingOver;

  /// Screen reader sentence for the calorie ring
  ///
  /// In en, this message translates to:
  /// **'{left} kcal left of {goal} kcal. Eaten: {eaten} kcal.'**
  String todayRingSemanticsLeft(String left, String goal, String eaten);

  /// Screen reader sentence for the calorie ring
  ///
  /// In en, this message translates to:
  /// **'{over} kcal above your goal of {goal} kcal. Eaten: {eaten} kcal.'**
  String todayRingSemanticsOver(String over, String goal, String eaten);

  /// Screen reader sentence for the calorie ring without a goal; reference = EU reference intake 2,000 kcal
  ///
  /// In en, this message translates to:
  /// **'{eaten} kcal eaten of a reference intake of {reference} kcal. No daily goal set.'**
  String todayRingSemanticsEaten(String eaten, String reference);

  /// Under the kcal bar on Heute, after the eaten kcal in bold: "1.165 gegessen"
  ///
  /// In en, this message translates to:
  /// **'eaten'**
  String get todayBarEaten;

  /// Under the kcal bar on Heute, before the daily goal in bold: "Ziel 2.000"
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get todayBarGoal;

  /// Under the kcal bar on Heute without a goal, before the EU reference intake in bold: "Richtwert 2.000"
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get todayBarReference;

  /// Label next to the dot that marks the current time on the day ring
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get dayRingNow;

  /// Screen reader text for one meal on the day ring, e.g. "Frühstück um 08:10"
  ///
  /// In en, this message translates to:
  /// **'{meal} at {time}'**
  String dayRingMeal(String meal, String time);

  /// Screen reader label of the day ring; {meals} is a comma-separated list of dayRingMeal texts
  ///
  /// In en, this message translates to:
  /// **'Your day: {meals}'**
  String dayRingMeals(String meals);

  /// Screen reader label of the day ring when nothing is logged on that day
  ///
  /// In en, this message translates to:
  /// **'Your day: no meal yet'**
  String get dayRingEmpty;

  /// Small text in the calorie ring without a goal: the EU reference intake for adults
  ///
  /// In en, this message translates to:
  /// **'of {reference} kcal (reference)'**
  String todayRingOfReference(String reference);

  /// Line under the summary card on Today when no goal is set
  ///
  /// In en, this message translates to:
  /// **'Without a goal, the ring and bars show the EU reference intakes for adults.'**
  String get todayReferenceNote;

  /// Row on Today below the macro cards; opens the nutrients page.
  ///
  /// In en, this message translates to:
  /// **'All nutrients'**
  String get todayAllNutrients;

  /// Title of the page with all nutrients of a day.
  ///
  /// In en, this message translates to:
  /// **'Nutrients'**
  String get nutrientsTitle;

  /// Compared value: the user's own goal, e.g. "Ziel 120 g".
  ///
  /// In en, this message translates to:
  /// **'Goal {value}'**
  String nutrientsTargetGoal(String value);

  /// Compared value: an EU reference intake, e.g. "Richtwert 90 g".
  ///
  /// In en, this message translates to:
  /// **'Reference {value}'**
  String nutrientsTargetReference(String value);

  /// Compared value: a recommended minimum (fibre), e.g. "Empfehlung 30 g".
  ///
  /// In en, this message translates to:
  /// **'Recommended {value}'**
  String nutrientsTargetRecommendation(String value);

  /// The foods that gave the most of a nutrient, e.g. "Am meisten: Cola 35 g · Müsli 12 g".
  ///
  /// In en, this message translates to:
  /// **'Most from: {sources}'**
  String nutrientsTopSources(String sources);

  /// Sugars as part of the carbohydrates.
  ///
  /// In en, this message translates to:
  /// **'of which sugars'**
  String get nutrientsSugarsPart;

  /// Saturates as part of the fat.
  ///
  /// In en, this message translates to:
  /// **'of which saturates'**
  String get nutrientsSaturatedFatPart;

  /// Entries of the day without a value for this nutrient.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry without a value} other{{count} entries without a value}}'**
  String nutrientsMissing(int count);

  /// Nutrients page of a day without entries.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged for this day yet.'**
  String get nutrientsEmpty;

  /// Note at the end of the nutrients page.
  ///
  /// In en, this message translates to:
  /// **'Reference values: EU reference intakes for adults. Fibre: at least 30 g a day, as recommended by the German Nutrition Society. A general orientation, not a personal goal.'**
  String get nutrientsNote;

  /// Hint when some entries have no value for a nutrient, so totals are 'at least'
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Values are missing for 1 entry} other{Values are missing for {count} entries}}'**
  String todayMissingValues(int count);

  /// No description provided for @todayEmptyDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet. Tap + next to a meal to add food.'**
  String get todayEmptyDay;

  /// Macro bar value with a goal, e.g. '45 von 120 g'
  ///
  /// In en, this message translates to:
  /// **'{eaten} of {goal} g'**
  String todayMacroOfGoal(String eaten, String goal);

  /// Screen reader text of a macro bar without a goal (EU reference intake)
  ///
  /// In en, this message translates to:
  /// **'{eaten} of {reference} g (reference)'**
  String todayMacroOfReference(String eaten, String reference);

  /// Short macro value above the bars in the Today summary card, e.g. '37/75 g'
  ///
  /// In en, this message translates to:
  /// **'{eaten}/{goal} g'**
  String todayMacroCompact(String eaten, String goal);

  /// Number of entries of a meal (meal sheet header; meal card when empty)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing yet} =1{1 entry} other{{count} entries}}'**
  String todayMealEntries(int count);

  /// Screen-reader label of a meal card, e.g. 'Breakfast: 3 entries, 520 kcal'
  ///
  /// In en, this message translates to:
  /// **'{meal}: {entries}, {kcal} kcal'**
  String todayMealTileSemantics(String meal, String entries, String kcal);

  /// Screen-reader hint: tapping a meal card opens its entries
  ///
  /// In en, this message translates to:
  /// **'Show entries'**
  String get todayMealTileHint;

  /// Empty state in the meal sheet
  ///
  /// In en, this message translates to:
  /// **'Nothing logged here yet.'**
  String get mealSheetEmpty;

  /// A nutrient with its value, e.g. 'Eiweiß: 45 g'
  ///
  /// In en, this message translates to:
  /// **'{nutrient}: {value}'**
  String nutrientWithValue(String nutrient, String value);

  /// A sum where some entries have no value
  ///
  /// In en, this message translates to:
  /// **'at least {value}'**
  String totalAtLeast(String value);

  /// Remaining kcal when some entries have no value
  ///
  /// In en, this message translates to:
  /// **'at most {value}'**
  String totalAtMost(String value);

  /// No description provided for @unitGrams.
  ///
  /// In en, this message translates to:
  /// **'{value} g'**
  String unitGrams(String value);

  /// No description provided for @unitKcal.
  ///
  /// In en, this message translates to:
  /// **'{value} kcal'**
  String unitKcal(String value);

  /// No description provided for @diaryEntryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get diaryEntryDeleted;

  /// No description provided for @entryAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get entryAmountLabel;

  /// No description provided for @entryMealLabel.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get entryMealLabel;

  /// Error under the amount field
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount between 0 and 10,000.'**
  String get amountInvalid;

  /// No description provided for @nutrientKcal.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get nutrientKcal;

  /// No description provided for @nutrientFat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get nutrientFat;

  /// No description provided for @nutrientSaturatedFat.
  ///
  /// In en, this message translates to:
  /// **'Saturates'**
  String get nutrientSaturatedFat;

  /// No description provided for @nutrientCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrate'**
  String get nutrientCarbs;

  /// No description provided for @nutrientSugars.
  ///
  /// In en, this message translates to:
  /// **'Sugars'**
  String get nutrientSugars;

  /// No description provided for @nutrientFibre.
  ///
  /// In en, this message translates to:
  /// **'Fibre'**
  String get nutrientFibre;

  /// No description provided for @nutrientProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get nutrientProtein;

  /// No description provided for @nutrientSalt.
  ///
  /// In en, this message translates to:
  /// **'Salt'**
  String get nutrientSalt;

  /// No description provided for @ratingLevelLow.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get ratingLevelLow;

  /// No description provided for @ratingLevelMedium.
  ///
  /// In en, this message translates to:
  /// **'medium'**
  String get ratingLevelMedium;

  /// Neutral word: 'viel/hoch', never 'bad'
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get ratingLevelHigh;

  /// No description provided for @ratingNoData.
  ///
  /// In en, this message translates to:
  /// **'no data'**
  String get ratingNoData;

  /// No description provided for @ratingTitle.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get ratingTitle;

  /// Screen reader text of one rating row, e.g. 'Fett: hoch, 33 g'
  ///
  /// In en, this message translates to:
  /// **'{nutrient}: {level}, {value}'**
  String ratingRowSemantics(String nutrient, String level, String value);

  /// No description provided for @ratingNotRated.
  ///
  /// In en, this message translates to:
  /// **'This type of product gets no traffic-light rating (e.g. water, coffee, tea, spices, baby food, alcohol). You can see the nutrition values below.'**
  String get ratingNotRated;

  /// No description provided for @ratingNoCategory.
  ///
  /// In en, this message translates to:
  /// **'The product type is unknown, so there is no traffic-light rating.'**
  String get ratingNoCategory;

  /// No description provided for @ratingSuspicious.
  ///
  /// In en, this message translates to:
  /// **'These values look inconsistent and may be wrong.'**
  String get ratingSuspicious;

  /// No description provided for @plusFibreSource.
  ///
  /// In en, this message translates to:
  /// **'source of fibre'**
  String get plusFibreSource;

  /// No description provided for @plusFibreHigh.
  ///
  /// In en, this message translates to:
  /// **'high in fibre'**
  String get plusFibreHigh;

  /// No description provided for @plusProteinSource.
  ///
  /// In en, this message translates to:
  /// **'source of protein'**
  String get plusProteinSource;

  /// No description provided for @plusProteinHigh.
  ///
  /// In en, this message translates to:
  /// **'high in protein'**
  String get plusProteinHigh;

  /// A plus point, e.g. 'Ballaststoffquelle · 4,5 g'
  ///
  /// In en, this message translates to:
  /// **'{label} · {value}'**
  String plusPointRow(String label, String value);

  /// Licence caption of a product photo
  ///
  /// In en, this message translates to:
  /// **'Photo: Open Food Facts contributors, CC BY-SA'**
  String get productImageCaption;

  /// Screen reader label of the big food picture on the product page: a tap opens it full screen
  ///
  /// In en, this message translates to:
  /// **'Enlarge photo'**
  String get foodPictureOpen;

  /// No description provided for @productFavouriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to favourites'**
  String get productFavouriteAdd;

  /// No description provided for @productFavouriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favourites'**
  String get productFavouriteRemove;

  /// No description provided for @productAmountTitle.
  ///
  /// In en, this message translates to:
  /// **'How much?'**
  String get productAmountTitle;

  /// No description provided for @productServingChip.
  ///
  /// In en, this message translates to:
  /// **'1 serving ({amount})'**
  String productServingChip(String amount);

  /// A typical portion with its amount, e.g. "1 banana (120 g)"
  ///
  /// In en, this message translates to:
  /// **'{portion} ({amount})'**
  String foodPortionLabel(String portion, String amount);

  /// Chip with the amount used the last time this food was logged
  ///
  /// In en, this message translates to:
  /// **'Last time: {amount}'**
  String productLastAmountChip(String amount);

  /// No description provided for @productDay.
  ///
  /// In en, this message translates to:
  /// **'Day: {day}'**
  String productDay(String day);

  /// SnackBar after adding a food to the diary. slot = breakfast/lunch/dinner/snacks for the built-in meals (for German articles: 'Zum Frühstück hinzugefügt'), otherwise 'other'.
  ///
  /// In en, this message translates to:
  /// **'Added to {meal}'**
  String productAdded(String slot, String meal);

  /// Sticky button on the product page, e.g. 'Add 30 g to Lunch · 161 kcal'. slot = breakfast/lunch/dinner/snacks for the built-in meals (for German articles), otherwise 'other'.
  ///
  /// In en, this message translates to:
  /// **'Add {amount} to {meal} · {kcal}'**
  String productAddToMeal(String amount, String slot, String meal, String kcal);

  /// No description provided for @productNutritionTitle.
  ///
  /// In en, this message translates to:
  /// **'Nutrition facts'**
  String get productNutritionTitle;

  /// No description provided for @productPer100g.
  ///
  /// In en, this message translates to:
  /// **'per 100 g'**
  String get productPer100g;

  /// No description provided for @productPer100ml.
  ///
  /// In en, this message translates to:
  /// **'per 100 ml'**
  String get productPer100ml;

  /// No description provided for @productPerServing.
  ///
  /// In en, this message translates to:
  /// **'per serving ({amount})'**
  String productPerServing(String amount);

  /// No description provided for @productAttribution.
  ///
  /// In en, this message translates to:
  /// **'Data: Open Food Facts (ODbL)'**
  String get productAttribution;

  /// Attribution required by the BLS licence (CC BY 4.0); keep the German database name and the institute
  ///
  /// In en, this message translates to:
  /// **'Data: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0)'**
  String get blsAttribution;

  /// No description provided for @blsOpenWebsite.
  ///
  /// In en, this message translates to:
  /// **'Open blsdb.de'**
  String get blsOpenWebsite;

  /// Info chip on the product page of a basic food (BLS) or a simple food with typical values
  ///
  /// In en, this message translates to:
  /// **'Average values'**
  String get productAverageChip;

  /// Button when Open Food Facts does not know a barcode
  ///
  /// In en, this message translates to:
  /// **'Add it yourself'**
  String get productCreateOwn;

  /// Button when a product has no calories
  ///
  /// In en, this message translates to:
  /// **'Complete the values'**
  String get productCompleteValues;

  /// No description provided for @productGone.
  ///
  /// In en, this message translates to:
  /// **'This food no longer exists.'**
  String get productGone;

  /// No description provided for @disclaimerShort.
  ///
  /// In en, this message translates to:
  /// **'Data from Open Food Facts. Values can be wrong. The rating is for guidance only and is not medical advice.'**
  String get disclaimerShort;

  /// Tooltip of the search button next to a search field
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchSubmit;

  /// Title of the full-screen scanner
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scannerTitle;

  /// Hint over the camera preview
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a barcode.'**
  String get scannerHint;

  /// Screen reader label of the camera area
  ///
  /// In en, this message translates to:
  /// **'Camera for scanning barcodes'**
  String get scannerPreviewLabel;

  /// Tooltip of the torch button
  ///
  /// In en, this message translates to:
  /// **'Turn on the light'**
  String get scannerTorchOn;

  /// Tooltip of the torch button
  ///
  /// In en, this message translates to:
  /// **'Turn off the light'**
  String get scannerTorchOff;

  /// No description provided for @scannerPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'No access to the camera'**
  String get scannerPermissionTitle;

  /// Shown when the camera permission was denied
  ///
  /// In en, this message translates to:
  /// **'To scan, allow camera access in your device settings (Settings › Mealtrack AI › Camera). Until then you can use the search.'**
  String get scannerPermissionText;

  /// Shown on devices without a camera (e.g. the simulator)
  ///
  /// In en, this message translates to:
  /// **'There is no camera here. Use the search.'**
  String get scannerUnsupported;

  /// No description provided for @scannerError.
  ///
  /// In en, this message translates to:
  /// **'The camera could not start. Try again or use the search.'**
  String get scannerError;

  /// Section with matching foods already stored on the phone
  ///
  /// In en, this message translates to:
  /// **'On your device'**
  String get searchLocalTitle;

  /// First search section: simple everyday foods with average values (Skyr, rice, …)
  ///
  /// In en, this message translates to:
  /// **'Foods'**
  String get searchFoodsTitle;

  /// Source line under the simple foods (required by the licences); keep the German database name
  ///
  /// In en, this message translates to:
  /// **'Average values: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0), USDA FoodData Central (public domain) and Open Food Facts (ODbL)'**
  String get searchFoodsAttribution;

  /// Button that shows the long technical list of the German nutrient database BLS below the simple foods
  ///
  /// In en, this message translates to:
  /// **'More foods (BLS)'**
  String get searchMoreFoods;

  /// Button that hides the BLS list again
  ///
  /// In en, this message translates to:
  /// **'Hide more foods'**
  String get searchFewerFoods;

  /// Section with Open Food Facts search results (only products sold in Germany), loaded when the user stops typing
  ///
  /// In en, this message translates to:
  /// **'Brand products (Germany)'**
  String get searchOnlineTitle;

  /// No description provided for @searchNoOnlineResults.
  ///
  /// In en, this message translates to:
  /// **'No results at Open Food Facts.'**
  String get searchNoOnlineResults;

  /// No description provided for @searchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling or add the food yourself.'**
  String get searchNoResultsHint;

  /// No description provided for @searchLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get searchLoadMore;

  /// Button under the brand-product results: unfolds the hits whose calories Open Food Facts does not know.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 product without calories} other{Show {count} products without calories}}'**
  String searchShowWithoutKcal(int count);

  /// Button that folds the hits without calories away again.
  ///
  /// In en, this message translates to:
  /// **'Hide products without calories'**
  String get searchHideWithoutKcal;

  /// No description provided for @foodKcalPer100g.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal per 100 g'**
  String foodKcalPer100g(String kcal);

  /// No description provided for @foodKcalPer100ml.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal per 100 ml'**
  String foodKcalPer100ml(String kcal);

  /// No description provided for @foodKcalUnknown.
  ///
  /// In en, this message translates to:
  /// **'Calories unknown'**
  String get foodKcalUnknown;

  /// No description provided for @addFoodSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search foods'**
  String get addFoodSearchHint;

  /// Tooltip of the meal name at the top of "Essen hinzufügen" and title of the sheet that switches the meal
  ///
  /// In en, this message translates to:
  /// **'Choose meal'**
  String get addFoodChooseMeal;

  /// Title of the big green KI-Foto tile on "Essen hinzufügen"
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get addFoodPhotoTitle;

  /// Text under "Foto machen" on the big green tile
  ///
  /// In en, this message translates to:
  /// **'AI counts the calories on your plate'**
  String get addFoodPhotoHint;

  /// Tile on "Essen hinzufügen" that opens the barcode scanner
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode'**
  String get addFoodScanTitle;

  /// Text under "Barcode scannen"
  ///
  /// In en, this message translates to:
  /// **'Packaged food'**
  String get addFoodScanHint;

  /// Tile on "Essen hinzufügen" that opens the form for an own food
  ///
  /// In en, this message translates to:
  /// **'Enter manually'**
  String get addFoodManualTitle;

  /// Text under "Manuell eingeben"
  ///
  /// In en, this message translates to:
  /// **'Name and nutrition values'**
  String get addFoodManualHint;

  /// Add food: tile that reads the nutrition table of a package with the AI
  ///
  /// In en, this message translates to:
  /// **'Photo of the label'**
  String get addFoodLabelTitle;

  /// Add food: hint under "Foto vom Etikett"
  ///
  /// In en, this message translates to:
  /// **'Nutrition table on the pack'**
  String get addFoodLabelHint;

  /// No description provided for @addFoodSegmentRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get addFoodSegmentRecent;

  /// No description provided for @addFoodSegmentFavourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get addFoodSegmentFavourites;

  /// No description provided for @addFoodSegmentOwn.
  ///
  /// In en, this message translates to:
  /// **'My foods'**
  String get addFoodSegmentOwn;

  /// No description provided for @addFoodRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Foods you add to your diary appear here.'**
  String get addFoodRecentEmpty;

  /// No description provided for @addFoodFavouritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favourites yet. Tap the star on a product page.'**
  String get addFoodFavouritesEmpty;

  /// No description provided for @addFoodOwnEmpty.
  ///
  /// In en, this message translates to:
  /// **'No own foods yet. Create one with “Enter manually”.'**
  String get addFoodOwnEmpty;

  /// No description provided for @foodFormNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New food'**
  String get foodFormNewTitle;

  /// No description provided for @foodFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit food'**
  String get foodFormEditTitle;

  /// Label of a required field
  ///
  /// In en, this message translates to:
  /// **'{label} *'**
  String foodFormRequired(String label);

  /// No description provided for @foodFormRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'* required'**
  String get foodFormRequiredHint;

  /// Own-food form: note when the values come from "Foto vom Etikett"
  ///
  /// In en, this message translates to:
  /// **'Read from the label by the AI. Compare the values with the pack before you save.'**
  String get foodFormFromLabel;

  /// No description provided for @foodFormName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get foodFormName;

  /// No description provided for @foodFormBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand (optional)'**
  String get foodFormBrand;

  /// No description provided for @foodFormBarcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get foodFormBarcode;

  /// No description provided for @foodFormIsLiquid.
  ///
  /// In en, this message translates to:
  /// **'Drink (values per 100 ml)'**
  String get foodFormIsLiquid;

  /// No description provided for @foodFormNutrientsPer100g.
  ///
  /// In en, this message translates to:
  /// **'Nutrition per 100 g'**
  String get foodFormNutrientsPer100g;

  /// No description provided for @foodFormNutrientsPer100ml.
  ///
  /// In en, this message translates to:
  /// **'Nutrition per 100 ml'**
  String get foodFormNutrientsPer100ml;

  /// No description provided for @foodFormPortionTitle.
  ///
  /// In en, this message translates to:
  /// **'Portion (optional)'**
  String get foodFormPortionTitle;

  /// No description provided for @foodFormPortionSize.
  ///
  /// In en, this message translates to:
  /// **'Size of one portion'**
  String get foodFormPortionSize;

  /// No description provided for @foodFormPortionLabel.
  ///
  /// In en, this message translates to:
  /// **'Portion name'**
  String get foodFormPortionLabel;

  /// No description provided for @foodFormPortionLabelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 1 slice'**
  String get foodFormPortionLabelHint;

  /// No description provided for @foodFormNameMissing.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name.'**
  String get foodFormNameMissing;

  /// No description provided for @foodFormKcalMissing.
  ///
  /// In en, this message translates to:
  /// **'Please enter the calories.'**
  String get foodFormKcalMissing;

  /// No description provided for @foodFormNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter a number.'**
  String get foodFormNotANumber;

  /// Error under a nutrient field; max is 100 (grams) or 900 (kcal)
  ///
  /// In en, this message translates to:
  /// **'Allowed: 0 to {max}'**
  String foodFormOutOfRange(String max);

  /// No description provided for @foodFormSaturatesAboveFat.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be more than fat.'**
  String get foodFormSaturatesAboveFat;

  /// No description provided for @foodFormSugarsAboveCarbs.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be more than carbohydrate.'**
  String get foodFormSugarsAboveCarbs;

  /// No description provided for @foodFormPortionSizeMissing.
  ///
  /// In en, this message translates to:
  /// **'Please also enter the size of one portion.'**
  String get foodFormPortionSizeMissing;

  /// No description provided for @foodFormDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String foodFormDeleteTitle(String name);

  /// No description provided for @foodFormDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Entries in your diary are kept.'**
  String get foodFormDeleteText;

  /// SnackBar after deleting an own food
  ///
  /// In en, this message translates to:
  /// **'“{name}” deleted'**
  String foodFormDeleted(String name);

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'The link could not be opened.'**
  String get linkOpenFailed;

  /// Disclaimer on the goal page and the about page
  ///
  /// In en, this message translates to:
  /// **'These are estimates for healthy adults. If you are ill, pregnant, breastfeeding or unsure, talk to a doctor or a registered dietitian.'**
  String get disclaimerGoals;

  /// No description provided for @helpEdTitle.
  ///
  /// In en, this message translates to:
  /// **'Help with eating disorders'**
  String get helpEdTitle;

  /// English: generic sentence plus the German service (there is no English helpline in the app)
  ///
  /// In en, this message translates to:
  /// **'If food or weight is weighing heavily on you, talk to someone you trust or a doctor. In Germany, the eating disorder helpline of the BIÖG (Federal Institute for Public Health) gives anonymous advice in German:'**
  String get helpEdText;

  /// Button that calls the helpline
  ///
  /// In en, this message translates to:
  /// **'Call {number}'**
  String helpEdCall(String number);

  /// Opening hours of the BIÖG helpline
  ///
  /// In en, this message translates to:
  /// **'Mon–Thu 10 am–10 pm, Fri–Sun 10 am–6 pm (German time)'**
  String get helpEdHours;

  /// No description provided for @helpEdWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website: {address}'**
  String helpEdWebsite(String address);

  /// No description provided for @goalTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily goal'**
  String get goalTitle;

  /// No description provided for @goalModeCalculate.
  ///
  /// In en, this message translates to:
  /// **'Calculate'**
  String get goalModeCalculate;

  /// No description provided for @goalModeManual.
  ///
  /// In en, this message translates to:
  /// **'Enter myself'**
  String get goalModeManual;

  /// No description provided for @goalSexLabel.
  ///
  /// In en, this message translates to:
  /// **'Sex'**
  String get goalSexLabel;

  /// No description provided for @goalSexMale.
  ///
  /// In en, this message translates to:
  /// **'male'**
  String get goalSexMale;

  /// No description provided for @goalSexFemale.
  ///
  /// In en, this message translates to:
  /// **'female'**
  String get goalSexFemale;

  /// No description provided for @goalSexUnspecified.
  ///
  /// In en, this message translates to:
  /// **'not specified'**
  String get goalSexUnspecified;

  /// No description provided for @goalAgeLabel.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get goalAgeLabel;

  /// No description provided for @goalAgeSuffix.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get goalAgeSuffix;

  /// No description provided for @goalHeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get goalHeightLabel;

  /// No description provided for @goalWeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get goalWeightLabel;

  /// No description provided for @goalAgeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter an age from 1 to 120 years.'**
  String get goalAgeInvalid;

  /// No description provided for @goalHeightInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a height from 100 to 250 cm.'**
  String get goalHeightInvalid;

  /// No description provided for @goalWeightInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a weight from 30 to 300 kg.'**
  String get goalWeightInvalid;

  /// No description provided for @goalActivityLabel.
  ///
  /// In en, this message translates to:
  /// **'How active are you?'**
  String get goalActivityLabel;

  /// No description provided for @goalActivityLow.
  ///
  /// In en, this message translates to:
  /// **'Not very active'**
  String get goalActivityLow;

  /// No description provided for @goalActivityLowText.
  ///
  /// In en, this message translates to:
  /// **'Mostly sitting, little exercise in your free time'**
  String get goalActivityLowText;

  /// No description provided for @goalActivityLight.
  ///
  /// In en, this message translates to:
  /// **'Somewhat active'**
  String get goalActivityLight;

  /// No description provided for @goalActivityLightText.
  ///
  /// In en, this message translates to:
  /// **'Sitting, but regularly walking or cycling, or sport 1–2 times a week'**
  String get goalActivityLightText;

  /// No description provided for @goalActivityActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get goalActivityActive;

  /// No description provided for @goalActivityActiveText.
  ///
  /// In en, this message translates to:
  /// **'A lot of standing or walking at work, or sport 3–5 times a week'**
  String get goalActivityActiveText;

  /// No description provided for @goalActivityVeryActive.
  ///
  /// In en, this message translates to:
  /// **'Very active'**
  String get goalActivityVeryActive;

  /// No description provided for @goalActivityVeryActiveText.
  ///
  /// In en, this message translates to:
  /// **'Hard physical work or a lot of sport'**
  String get goalActivityVeryActiveText;

  /// No description provided for @goalTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Your goal'**
  String get goalTypeLabel;

  /// No description provided for @goalTypeMaintain.
  ///
  /// In en, this message translates to:
  /// **'Keep my weight'**
  String get goalTypeMaintain;

  /// No description provided for @goalTypeLoseSlow.
  ///
  /// In en, this message translates to:
  /// **'Lose slowly\n(0.25 kg/week)'**
  String get goalTypeLoseSlow;

  /// No description provided for @goalTypeLose.
  ///
  /// In en, this message translates to:
  /// **'Lose weight\n(0.5 kg/week)'**
  String get goalTypeLose;

  /// No description provided for @goalTypeGainSlow.
  ///
  /// In en, this message translates to:
  /// **'Gain slowly\n(0.25 kg/week)'**
  String get goalTypeGainSlow;

  /// Optional target weight field in the goal calculator
  ///
  /// In en, this message translates to:
  /// **'Target weight (optional)'**
  String get goalTargetWeightLabel;

  /// How long reaching the target weight takes
  ///
  /// In en, this message translates to:
  /// **'{kg} to go – at this pace about {weeks, plural, =1{1 week} other{{weeks} weeks}}, so until around {when}.'**
  String goalTargetEta(String kg, int weeks, String when);

  /// Early in a month
  ///
  /// In en, this message translates to:
  /// **'early {month}'**
  String goalEtaEarly(String month);

  /// Middle of a month
  ///
  /// In en, this message translates to:
  /// **'mid-{month}'**
  String goalEtaMid(String month);

  /// End of a month
  ///
  /// In en, this message translates to:
  /// **'late {month}'**
  String goalEtaLate(String month);

  /// Target is lower but goal does not lose weight
  ///
  /// In en, this message translates to:
  /// **'To reach {target}, pick a pace for losing weight above.'**
  String goalTargetNeedsLose(String target);

  /// Target is higher but goal does not gain weight
  ///
  /// In en, this message translates to:
  /// **'To reach {target}, pick “Gain slowly” above.'**
  String goalTargetNeedsGain(String target);

  /// Target weight below a healthy BMI
  ///
  /// In en, this message translates to:
  /// **'This target is very low'**
  String get goalTargetLowTitle;

  /// Explains the low target BMI
  ///
  /// In en, this message translates to:
  /// **'At {height}, {target} would be a BMI of {bmi}. A healthy BMI starts at 18.5 – at your height from about {min}.'**
  String goalTargetLowText(
    String height,
    String target,
    String bmi,
    String min,
  );

  /// Current weight already below a healthy BMI
  ///
  /// In en, this message translates to:
  /// **'Losing weight is not recommended for you'**
  String get goalUnderweightTitle;

  /// Explains the low current BMI
  ///
  /// In en, this message translates to:
  /// **'At {height} and {weight} your BMI is {bmi} – already below 18.5, the healthy range.'**
  String goalUnderweightText(String height, String weight, String bmi);

  /// Muscle question when losing weight
  ///
  /// In en, this message translates to:
  /// **'Keep your muscles while losing weight?'**
  String get goalMuscleLabelLose;

  /// Muscle question when keeping the weight
  ///
  /// In en, this message translates to:
  /// **'Keep your muscles?'**
  String get goalMuscleLabelMaintain;

  /// Muscle question when gaining weight
  ///
  /// In en, this message translates to:
  /// **'Build muscle?'**
  String get goalMuscleLabelGain;

  /// Muscle option
  ///
  /// In en, this message translates to:
  /// **'Yes, with strength training'**
  String get goalMuscleTrain;

  /// Muscle option text
  ///
  /// In en, this message translates to:
  /// **'Training with weights or your body weight, twice a week or more. This gets the most protein.'**
  String get goalMuscleTrainText;

  /// Muscle option
  ///
  /// In en, this message translates to:
  /// **'Yes, without strength training'**
  String get goalMuscleKeep;

  /// Muscle option text
  ///
  /// In en, this message translates to:
  /// **'A bit more protein helps your body spare muscle.'**
  String get goalMuscleKeepText;

  /// Muscle option
  ///
  /// In en, this message translates to:
  /// **'Not that important'**
  String get goalMuscleStandard;

  /// Muscle option text
  ///
  /// In en, this message translates to:
  /// **'Protein by the general guideline of the DGE.'**
  String get goalMuscleStandardText;

  /// Why the protein goal has this value
  ///
  /// In en, this message translates to:
  /// **'{perKg} g per kg of body weight'**
  String goalProteinWhy(String perKg);

  /// Protein from the weight at BMI 25
  ///
  /// In en, this message translates to:
  /// **'{perKg} g per kg, based on {kg} (normal weight)'**
  String goalProteinWhyCapped(String perKg, String kg);

  /// Why the fat goal has this value
  ///
  /// In en, this message translates to:
  /// **'30 % of your calories'**
  String get goalFatWhy;

  /// Why the carbs goal has this value
  ///
  /// In en, this message translates to:
  /// **'The rest of your calories'**
  String get goalCarbsWhy;

  /// Tip under the result
  ///
  /// In en, this message translates to:
  /// **'Tip: with strength training (twice a week) you keep even more muscle.'**
  String get goalMuscleTipKeep;

  /// Tip under the result
  ///
  /// In en, this message translates to:
  /// **'Tip: losing slowly (0.25 kg a week) spares your muscles even more.'**
  String get goalMuscleTipSlow;

  /// No description provided for @goalResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Your result'**
  String get goalResultTitle;

  /// No description provided for @goalResultMissing.
  ///
  /// In en, this message translates to:
  /// **'Fill in age, height and weight to see your result here.'**
  String get goalResultMissing;

  /// Energy used at complete rest
  ///
  /// In en, this message translates to:
  /// **'Basal metabolic rate'**
  String get goalResultBmr;

  /// Basal rate × activity
  ///
  /// In en, this message translates to:
  /// **'Total need'**
  String get goalResultTotal;

  /// No description provided for @goalResultGoal.
  ///
  /// In en, this message translates to:
  /// **'Daily goal'**
  String get goalResultGoal;

  /// A rounded estimate
  ///
  /// In en, this message translates to:
  /// **'approx. {kcal} kcal'**
  String goalApprox(String kcal);

  /// No description provided for @goalEstimateNote.
  ///
  /// In en, this message translates to:
  /// **'These are estimates. Your body adapts over time, so your weight usually changes more slowly than calculated.'**
  String get goalEstimateNote;

  /// Shown when the calculated goal was raised to the lower bound
  ///
  /// In en, this message translates to:
  /// **'We do not suggest less than {kcal} kcal per day.'**
  String goalFloorNote(String kcal);

  /// No description provided for @goalMinorTitle.
  ///
  /// In en, this message translates to:
  /// **'Note for under-18s'**
  String get goalMinorTitle;

  /// No description provided for @goalMinorText.
  ///
  /// In en, this message translates to:
  /// **'The formula was developed for adults. While you are still growing, you often need more energy. If you have questions, talk to your paediatrician or family doctor.'**
  String get goalMinorText;

  /// No description provided for @goalApply.
  ///
  /// In en, this message translates to:
  /// **'Use this goal'**
  String get goalApply;

  /// No description provided for @goalSaved.
  ///
  /// In en, this message translates to:
  /// **'Your daily goal has been saved.'**
  String get goalSaved;

  /// No description provided for @goalManualKcal.
  ///
  /// In en, this message translates to:
  /// **'Calories per day'**
  String get goalManualKcal;

  /// No description provided for @goalManualKcalInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a value from 1 to {max} kcal.'**
  String goalManualKcalInvalid(String max);

  /// No description provided for @goalManualMacrosTitle.
  ///
  /// In en, this message translates to:
  /// **'Macronutrients (optional)'**
  String get goalManualMacrosTitle;

  /// No description provided for @goalManualMacrosHint.
  ///
  /// In en, this message translates to:
  /// **'Empty fields are filled with defaults: 15 % protein, 30 % fat and the rest carbohydrates.'**
  String get goalManualMacrosHint;

  /// No description provided for @goalMacroInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a value from 0 to {max} g.'**
  String goalMacroInvalid(String max);

  /// No description provided for @goalBelowFloorTitle.
  ///
  /// In en, this message translates to:
  /// **'Less than {kcal} kcal?'**
  String goalBelowFloorTitle(String kcal);

  /// Gentle confirm dialog for a manual goal below the lower bound
  ///
  /// In en, this message translates to:
  /// **'Your goal is below {kcal} kcal per day. Eating this little for a longer time is best done with medical support. Do you want to save it anyway?'**
  String goalBelowFloorText(String kcal);

  /// No description provided for @goalBelowFloorChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get goalBelowFloorChange;

  /// No description provided for @goalBelowFloorSave.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get goalBelowFloorSave;

  /// No description provided for @profileSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get profileSettingsTitle;

  /// No description provided for @profileInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & info'**
  String get profileInfoTitle;

  /// No description provided for @profileGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Your daily goal'**
  String get profileGoalTitle;

  /// No description provided for @profileGoalNone.
  ///
  /// In en, this message translates to:
  /// **'No goal yet'**
  String get profileGoalNone;

  /// No description provided for @profileGoalNoneText.
  ///
  /// In en, this message translates to:
  /// **'With a goal, the ring on “Today” shows how much is left.'**
  String get profileGoalNoneText;

  /// No description provided for @profileGoalSet.
  ///
  /// In en, this message translates to:
  /// **'Set a goal'**
  String get profileGoalSet;

  /// No description provided for @profileGoalChange.
  ///
  /// In en, this message translates to:
  /// **'Change goal'**
  String get profileGoalChange;

  /// No description provided for @profileGoalKcal.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal per day'**
  String profileGoalKcal(String kcal);

  /// No description provided for @profileTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileTheme;

  /// No description provided for @profileLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get profileLanguage;

  /// Theme or language follows the device setting
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Always written in German
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// Always written in English
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @profileAbout.
  ///
  /// In en, this message translates to:
  /// **'About the app & licences'**
  String get profileAbout;

  /// No description provided for @profileDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get profileDeleteAll;

  /// No description provided for @profileDeleteAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all data?'**
  String get profileDeleteAllTitle;

  /// No description provided for @profileDeleteAllText.
  ///
  /// In en, this message translates to:
  /// **'All local entries and settings will be deleted permanently. Exported backups and your store subscription are unaffected.'**
  String get profileDeleteAllText;

  /// No description provided for @profileDeleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete everything'**
  String get profileDeleteAllConfirm;

  /// No description provided for @profileDeleteAllDone.
  ///
  /// In en, this message translates to:
  /// **'All data has been deleted.'**
  String get profileDeleteAllDone;

  /// No description provided for @mealsTitle.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get mealsTitle;

  /// Today: title of the water card
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get waterTitle;

  /// Today: water drunk and daily goal in litres, e.g. "1,25 / 2 L"
  ///
  /// In en, this message translates to:
  /// **'{amount} / {goal} L'**
  String waterAmountOfGoal(String amount, String goal);

  /// Screen reader: water of the day
  ///
  /// In en, this message translates to:
  /// **'Water: {amount} of {goal} litres'**
  String waterSemantics(String amount, String goal);

  /// Today: button that adds one glass of water, e.g. "250 ml" (with a + icon)
  ///
  /// In en, this message translates to:
  /// **'{ml} ml'**
  String waterAdd(String ml);

  /// Tooltip of the minus button on the water card
  ///
  /// In en, this message translates to:
  /// **'{ml} ml less'**
  String waterRemove(String ml);

  /// Water card: shown once the goal is reached
  ///
  /// In en, this message translates to:
  /// **'Daily goal reached'**
  String get waterGoalReached;

  /// Title of the water settings sheet and tooltip of its button
  ///
  /// In en, this message translates to:
  /// **'Water settings'**
  String get waterSettingsTitle;

  /// Water settings: label of the goal choices
  ///
  /// In en, this message translates to:
  /// **'Daily goal'**
  String get waterGoalLabel;

  /// Water settings: hint below the goal choices
  ///
  /// In en, this message translates to:
  /// **'About 1.5 to 2 litres a day is a common guide, more in the heat or with sport. Coffee, tea and juice spritzers count too.'**
  String get waterGoalHint;

  /// Water settings: label of the glass size choices
  ///
  /// In en, this message translates to:
  /// **'One glass'**
  String get waterGlassLabel;

  /// Water settings: a goal choice in litres
  ///
  /// In en, this message translates to:
  /// **'{amount} L'**
  String waterLitres(String amount);

  /// Water settings: a glass size choice
  ///
  /// In en, this message translates to:
  /// **'{ml} ml'**
  String waterMl(String ml);

  /// Subtitle of the meals entry on the profile tab
  ///
  /// In en, this message translates to:
  /// **'Rename, hide, reorder'**
  String get mealsSubtitle;

  /// No description provided for @mealsHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the handle to change the order. The time decides which meal is suggested when you add food.'**
  String get mealsHint;

  /// Start time of a meal, e.g. "ab 11:00"
  ///
  /// In en, this message translates to:
  /// **'from {time}'**
  String mealsStartTime(String time);

  /// No description provided for @mealsNoStartTime.
  ///
  /// In en, this message translates to:
  /// **'no time'**
  String get mealsNoStartTime;

  /// No description provided for @mealsHidden.
  ///
  /// In en, this message translates to:
  /// **'hidden'**
  String get mealsHidden;

  /// Screen reader label of the visibility switch
  ///
  /// In en, this message translates to:
  /// **'Show {meal}'**
  String mealsShow(String meal);

  /// Screen reader label of the drag handle
  ///
  /// In en, this message translates to:
  /// **'Move {meal}'**
  String mealsMove(String meal);

  /// No description provided for @mealsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add meal'**
  String get mealsAdd;

  /// No description provided for @mealsEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit meal'**
  String get mealsEditTitle;

  /// No description provided for @mealsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New meal'**
  String get mealsNewTitle;

  /// No description provided for @mealsNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mealsNameLabel;

  /// Hint for built-in meals: an empty name restores the default
  ///
  /// In en, this message translates to:
  /// **'Leave empty for “{name}”'**
  String mealsNameDefaultHint(String name);

  /// No description provided for @mealsNameMissing.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name.'**
  String get mealsNameMissing;

  /// No description provided for @mealsStartTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Suggested from'**
  String get mealsStartTimeLabel;

  /// No description provided for @mealsPickTime.
  ///
  /// In en, this message translates to:
  /// **'Choose time'**
  String get mealsPickTime;

  /// No description provided for @mealsClearTime.
  ///
  /// In en, this message translates to:
  /// **'No time'**
  String get mealsClearTime;

  /// No description provided for @mealsLastVisible.
  ///
  /// In en, this message translates to:
  /// **'At least one meal must stay visible.'**
  String get mealsLastVisible;

  /// No description provided for @mealsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{meal}”?'**
  String mealsDeleteTitle(String meal);

  /// No description provided for @mealsDeleteText.
  ///
  /// In en, this message translates to:
  /// **'This meal has no diary entries and will be removed.'**
  String get mealsDeleteText;

  /// No description provided for @mealsDeleted.
  ///
  /// In en, this message translates to:
  /// **'“{meal}” deleted'**
  String mealsDeleted(String meal);

  /// No description provided for @mealsInUseTitle.
  ///
  /// In en, this message translates to:
  /// **'This meal is in use'**
  String get mealsInUseTitle;

  /// No description provided for @mealsInUseText.
  ///
  /// In en, this message translates to:
  /// **'Your diary has entries in “{meal}”. So that past days stay complete, it cannot be deleted – but you can hide it.'**
  String mealsInUseText(String meal);

  /// No description provided for @mealsInUseHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get mealsInUseHide;

  /// No description provided for @myFoodsTitle.
  ///
  /// In en, this message translates to:
  /// **'My foods'**
  String get myFoodsTitle;

  /// No description provided for @myFoodsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No own foods yet'**
  String get myFoodsEmpty;

  /// No description provided for @myFoodsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Create foods that Open Food Facts does not know – for example something you cooked yourself.'**
  String get myFoodsEmptyText;

  /// No description provided for @myFoodsCreate.
  ///
  /// In en, this message translates to:
  /// **'Create own food'**
  String get myFoodsCreate;

  /// Tooltip of the menu button of one own food
  ///
  /// In en, this message translates to:
  /// **'More for {name}'**
  String myFoodsMore(String name);

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About the app'**
  String get aboutTitle;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// About page: section with the links to the privacy policy and the legal notice (website)
  ///
  /// In en, this message translates to:
  /// **'Privacy & legal notice'**
  String get aboutLegalTitle;

  /// No description provided for @aboutPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get aboutPrivacyPolicy;

  /// No description provided for @aboutLegalNotice.
  ///
  /// In en, this message translates to:
  /// **'Legal notice (Impressum)'**
  String get aboutLegalNotice;

  /// No description provided for @aboutOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Open source (MIT)'**
  String get aboutOpenSource;

  /// No description provided for @aboutOpenSourceText.
  ///
  /// In en, this message translates to:
  /// **'The source code is public. You may read it, improve it and share it.'**
  String get aboutOpenSourceText;

  /// No description provided for @aboutSourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code on GitHub'**
  String get aboutSourceCode;

  /// No description provided for @aboutDataSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get aboutDataSourceTitle;

  /// Full Open Food Facts attribution (required by the licence)
  ///
  /// In en, this message translates to:
  /// **'Product data comes from Open Food Facts (openfoodfacts.org) and is available under the Open Database License (ODbL); individual contents under the Database Contents License (DbCL), product photos under Creative Commons BY-SA. The data is maintained by volunteers and may be incomplete or wrong – when in doubt, check the package.'**
  String get aboutDataSourceText;

  /// No description provided for @aboutOpenOff.
  ///
  /// In en, this message translates to:
  /// **'Open openfoodfacts.org'**
  String get aboutOpenOff;

  /// Full BLS attribution: citation with DOI, licence and what was changed (required by CC BY 4.0)
  ///
  /// In en, this message translates to:
  /// **'Most foods with average values come from the Bundeslebensmittelschlüssel (BLS), the German nutrient database of the Max Rubner-Institut. Source: Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0 — Deutsche Nährstoffdatenbank. Karlsruhe. DOI: 10.25826/Data20251217-134202-0. Licence: CC BY 4.0. For the app, selected nutrients were taken over, rounded and converted into a different file format; common foods got short names and typical portions for the search. Dishes the BLS does not have (for example menemen or a cheese sandwich) are calculated from the BLS values of the ingredients of a typical recipe.'**
  String get aboutBlsText;

  /// No description provided for @aboutBlsLicence.
  ///
  /// In en, this message translates to:
  /// **'Licence CC BY 4.0'**
  String get aboutBlsLicence;

  /// About page: source of the USDA dishes
  ///
  /// In en, this message translates to:
  /// **'Many international dishes (for example ramen, pad thai or tacos) come from FoodData Central of the U.S. Department of Agriculture (USDA, FNDDS 2021–2023 database, public domain). The app uses their values per 100 g, counts carbohydrates without fibre as on EU labels and converts sodium to salt.'**
  String get aboutUsdaText;

  /// No description provided for @aboutOffAveragesText.
  ///
  /// In en, this message translates to:
  /// **'For some simple foods that the BLS does not contain (for example “Skyr Vanille”), the app shows typical values: the median of many products sold in Germany from Open Food Facts. These values are also available under the Open Database License (ODbL).'**
  String get aboutOffAveragesText;

  /// No description provided for @aboutNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get aboutNotesTitle;

  /// No description provided for @aboutPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get aboutPrivacyTitle;

  /// No description provided for @aboutPrivacyText.
  ///
  /// In en, this message translates to:
  /// **'Your diary stays on your device. Online searches and barcodes go to Open Food Facts. With your consent AI tools send selected data to Cloudflare and Anthropic. Subscription checks are separate.'**
  String get aboutPrivacyText;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get aboutLicenses;

  /// Title of the statistics page for the current week
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get statsThisWeek;

  /// Title of a past week; week = ISO week number, range like 'Nov 2–8'
  ///
  /// In en, this message translates to:
  /// **'Week {week} · {range}'**
  String statsWeekTitle(String week, String range);

  /// Title of a week of another year, e.g. 'KW 46/2025 · 10.–16. Nov.'
  ///
  /// In en, this message translates to:
  /// **'Week {week}/{year} · {range}'**
  String statsWeekTitleWithYear(String week, String year, String range);

  /// Days of a week inside one month; first/last = day numbers, month = short month name ('Nov' / 'Nov.')
  ///
  /// In en, this message translates to:
  /// **'{month} {first}–{last}'**
  String statsRangeSameMonth(String first, String last, String month);

  /// Days of a week across two months; first/last like 'Oct 26' / '26. Okt.'
  ///
  /// In en, this message translates to:
  /// **'{first} – {last}'**
  String statsRangeTwoMonths(String first, String last);

  /// No description provided for @statsChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Calories per day'**
  String get statsChartTitle;

  /// Legend under the week chart
  ///
  /// In en, this message translates to:
  /// **'Line: your daily goal ({goal} kcal)'**
  String statsGoalLine(String goal);

  /// One day in the screen reader text of the week chart, e.g. 'Montag 1.850 kcal'
  ///
  /// In en, this message translates to:
  /// **'{day} {kcal} kcal'**
  String statsDayKcal(String day, String kcal);

  /// No description provided for @statsDayNoEntries.
  ///
  /// In en, this message translates to:
  /// **'{day} no entries'**
  String statsDayNoEntries(String day);

  /// A day whose entries all have no kcal value
  ///
  /// In en, this message translates to:
  /// **'{day} kcal unknown'**
  String statsDayKcalUnknown(String day);

  /// Tile title; Ø means average
  ///
  /// In en, this message translates to:
  /// **'Ø kcal per day'**
  String get statsAverageKcalTitle;

  /// Screen reader text of the average tile (Ø is not read well)
  ///
  /// In en, this message translates to:
  /// **'Average: {value} kcal per day'**
  String statsAverageKcalSemantics(String value);

  /// No description provided for @statsDaysLoggedTitle.
  ///
  /// In en, this message translates to:
  /// **'Days with entries'**
  String get statsDaysLoggedTitle;

  /// Title of the card with average protein, carbs and fat
  ///
  /// In en, this message translates to:
  /// **'Ø per day'**
  String get statsAverageMacrosTitle;

  /// No description provided for @statsAverageMacroSemantics.
  ///
  /// In en, this message translates to:
  /// **'Average {nutrient}: {value} per day'**
  String statsAverageMacroSemantics(String nutrient, String value);

  /// No description provided for @statsAverageNote.
  ///
  /// In en, this message translates to:
  /// **'Averages only count the days with entries.'**
  String get statsAverageNote;

  /// Range choice on Statistik.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get statsRangeWeek;

  /// Range choice on Statistik.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get statsRangeMonth;

  /// Range choice on Statistik: 13 weeks.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get statsRangeQuarter;

  /// Title of the current month.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get statsThisMonth;

  /// Title of the 13 weeks up to now.
  ///
  /// In en, this message translates to:
  /// **'Last 3 months'**
  String get statsLastQuarter;

  /// Tooltip of ‹ on Statistik.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get statsPreviousPeriod;

  /// Tooltip of › on Statistik.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get statsNextPeriod;

  /// Title of the first card on Statistik.
  ///
  /// In en, this message translates to:
  /// **'Are you on track?'**
  String get statsOnTrackTitle;

  /// Average kcal per day with entries.
  ///
  /// In en, this message translates to:
  /// **'Ø {kcal} kcal a day'**
  String statsAveragePerDay(String kcal);

  /// Average below the goal.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal below your goal'**
  String statsBelowGoal(String kcal);

  /// Average above the goal.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal above your goal'**
  String statsAboveGoal(String kcal);

  /// Average within ±2 % of the goal.
  ///
  /// In en, this message translates to:
  /// **'Right at your goal'**
  String get statsAtGoal;

  /// On-track card without a goal.
  ///
  /// In en, this message translates to:
  /// **'Reference {kcal} kcal. With a goal of your own you see here whether you are on track.'**
  String statsNoGoal(String kcal);

  /// Button on the on-track card without a goal.
  ///
  /// In en, this message translates to:
  /// **'Set a goal'**
  String get statsSetGoal;

  /// Estimated weight change from the kcal balance.
  ///
  /// In en, this message translates to:
  /// **'≈ {kg} kg less (estimate)'**
  String statsWeightLess(String kg);

  /// Estimated weight change from the kcal balance.
  ///
  /// In en, this message translates to:
  /// **'≈ {kg} kg more (estimate)'**
  String statsWeightMore(String kg);

  /// Estimated weight change near zero.
  ///
  /// In en, this message translates to:
  /// **'Weight about the same (estimate)'**
  String get statsWeightSame;

  /// Footnote of the weight estimate.
  ///
  /// In en, this message translates to:
  /// **'Estimate: 7,700 kcal ≈ 1 kg body weight, days with entries only.'**
  String get statsEstimateNote;

  /// Title of the nutrition check card.
  ///
  /// In en, this message translates to:
  /// **'How healthy do you eat?'**
  String get statsHealthTitle;

  /// Nutrition check: all known topics fine.
  ///
  /// In en, this message translates to:
  /// **'Everything in the green – keep it up!'**
  String get statsHealthAllGood;

  /// Nutrition check summary.
  ///
  /// In en, this message translates to:
  /// **'{good} of {total} points in the green'**
  String statsHealthSummary(String good, String total);

  /// Check topic.
  ///
  /// In en, this message translates to:
  /// **'Sugars'**
  String get statsHealthTopicSugars;

  /// Check topic.
  ///
  /// In en, this message translates to:
  /// **'Salt'**
  String get statsHealthTopicSalt;

  /// Check topic.
  ///
  /// In en, this message translates to:
  /// **'Saturated fat'**
  String get statsHealthTopicSaturatedFat;

  /// Check topic.
  ///
  /// In en, this message translates to:
  /// **'Fibre'**
  String get statsHealthTopicFibre;

  /// Check topic.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get statsHealthTopicProtein;

  /// Check topic: meals with entries per day.
  ///
  /// In en, this message translates to:
  /// **'Regular meals'**
  String get statsHealthTopicMeals;

  /// Check level.
  ///
  /// In en, this message translates to:
  /// **'good'**
  String get statsHealthGood;

  /// Check level.
  ///
  /// In en, this message translates to:
  /// **'a bit high'**
  String get statsHealthABitHigh;

  /// Check level.
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get statsHealthHigh;

  /// Check level.
  ///
  /// In en, this message translates to:
  /// **'a bit low'**
  String get statsHealthABitLow;

  /// Check level.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get statsHealthLow;

  /// Check level: no values.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get statsHealthUnknown;

  /// Average per day, e.g. "Ø 48 g".
  ///
  /// In en, this message translates to:
  /// **'Ø {value}'**
  String statsAverageValue(String value);

  /// Meals with entries per day.
  ///
  /// In en, this message translates to:
  /// **'Ø {value} a day'**
  String statsMealsPerDay(String value);

  /// Compared value for regular meals.
  ///
  /// In en, this message translates to:
  /// **'Reference {count} meals'**
  String statsMealsTarget(String count);

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: sweet drinks and sweets are often the biggest sources of sugar.'**
  String get statsTipSugars;

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: bread, cold cuts, cheese and ready meals bring the most salt.'**
  String get statsTipSalt;

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: swap butter, cold cuts, cheese and pastries for plant oil, nuts or fish more often.'**
  String get statsTipSaturatedFat;

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: whole grains, pulses, vegetables and fruit bring fibre.'**
  String get statsTipFibre;

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: quark, skyr, eggs, pulses, fish or lean meat bring protein.'**
  String get statsTipProtein;

  /// Tip of the check.
  ///
  /// In en, this message translates to:
  /// **'Tip: regular meals help against cravings.'**
  String get statsTipMeals;

  /// The food that gave the most, e.g. "Am meisten Zucker: Cola".
  ///
  /// In en, this message translates to:
  /// **'Most {nutrient}: {food}'**
  String statsTipTopSource(String nutrient, String food);

  /// Footnote of the nutrition check.
  ///
  /// In en, this message translates to:
  /// **'A rough orientation for adults based on EU reference intakes and German Nutrition Society advice, not a medical assessment.'**
  String get statsHealthNote;

  /// Chart title of the 3 months.
  ///
  /// In en, this message translates to:
  /// **'Ø calories a day, per week'**
  String get statsChartTitleWeeks;

  /// Hint below the day bars.
  ///
  /// In en, this message translates to:
  /// **'Tap a day for all its nutrients.'**
  String get statsTapDayHint;

  /// Hint below the week bars.
  ///
  /// In en, this message translates to:
  /// **'Tap a week to open it.'**
  String get statsTapWeekHint;

  /// Screen reader label of a week bar.
  ///
  /// In en, this message translates to:
  /// **'Week {week}: Ø {kcal} kcal'**
  String statsWeekBar(String week, String kcal);

  /// Screen reader label of a week bar.
  ///
  /// In en, this message translates to:
  /// **'Week {week}: no entries'**
  String statsWeekBarEmpty(String week);

  /// Title of the meal distribution card.
  ///
  /// In en, this message translates to:
  /// **'When you eat your calories'**
  String get statsMealsTitle;

  /// A percentage.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String statsPercent(String value);

  /// Title of the top foods card.
  ///
  /// In en, this message translates to:
  /// **'Your top 5'**
  String get statsTopFoodsTitle;

  /// Top foods by count.
  ///
  /// In en, this message translates to:
  /// **'Most often'**
  String get statsTopFrequent;

  /// Top foods by kcal.
  ///
  /// In en, this message translates to:
  /// **'Most calories'**
  String get statsTopKcal;

  /// How often a food was logged.
  ///
  /// In en, this message translates to:
  /// **'{count}×'**
  String statsTimes(String count);

  /// Tile: days in a row with entries.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get statsStreakTitle;

  /// Days with entries of the days so far.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String statsDaysLoggedOf(String count, String total);

  /// Title of the weight card.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weightTitle;

  /// Button to enter a weight.
  ///
  /// In en, this message translates to:
  /// **'Log weight'**
  String get weightAdd;

  /// Title of the weight sheet.
  ///
  /// In en, this message translates to:
  /// **'Log your weight'**
  String get weightAddTitle;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Your weight today'**
  String get weightToday;

  /// Unit after the field.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get weightUnit;

  /// A weight.
  ///
  /// In en, this message translates to:
  /// **'{value} kg'**
  String weightKg(String value);

  /// Field error.
  ///
  /// In en, this message translates to:
  /// **'Please enter a weight between 20 and 400 kg.'**
  String get weightInvalid;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Weight saved'**
  String get weightSaved;

  /// List in the weight sheet.
  ///
  /// In en, this message translates to:
  /// **'Latest entries'**
  String get weightLatest;

  /// Tooltip of the delete button.
  ///
  /// In en, this message translates to:
  /// **'Delete the entry of {day}'**
  String weightDelete(String day);

  /// Weight card without any weight.
  ///
  /// In en, this message translates to:
  /// **'Log your weight to see how it changes here.'**
  String get weightEmpty;

  /// When the latest weight was entered.
  ///
  /// In en, this message translates to:
  /// **'last on {date}'**
  String weightLatestOn(String date);

  /// Change in the period, e.g. "−0,8 kg seit 1. Nov.".
  ///
  /// In en, this message translates to:
  /// **'{change} kg since {date}'**
  String weightChangeSince(String change, String date);

  /// Distance to the target weight.
  ///
  /// In en, this message translates to:
  /// **'{diff} kg to go to your target ({target} kg)'**
  String weightToTarget(String diff, String target);

  /// Within 0.1 kg of the target.
  ///
  /// In en, this message translates to:
  /// **'Target weight {kg} kg reached'**
  String weightTargetReached(String kg);

  /// Weight card of a period without weights.
  ///
  /// In en, this message translates to:
  /// **'No weight logged in this period.'**
  String get weightNoneInPeriod;

  /// Screen reader label of the weight line.
  ///
  /// In en, this message translates to:
  /// **'Weight: {values}'**
  String weightChartSemantics(String values);

  /// Profile row and sheet title.
  ///
  /// In en, this message translates to:
  /// **'Target weight'**
  String get weightTargetTitle;

  /// Text of the target sheet.
  ///
  /// In en, this message translates to:
  /// **'Optional: your target shows as a line in the weight chart on \"Statistics\".'**
  String get weightTargetText;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Remove target weight'**
  String get weightTargetRemove;

  /// Profile row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get profileTargetWeightNone;

  /// Real weight change in the period.
  ///
  /// In en, this message translates to:
  /// **'Weight {change} kg (now {kg} kg)'**
  String statsWeightReal(String change, String kg);

  /// Streak sheet without a streak.
  ///
  /// In en, this message translates to:
  /// **'Log something today to start a streak.'**
  String get streakNone;

  /// Streak of 1 after an earlier one.
  ///
  /// In en, this message translates to:
  /// **'New streak started – keep going!'**
  String get streakNewStarted;

  /// Streak sheet.
  ///
  /// In en, this message translates to:
  /// **'Logged today – great!'**
  String get streakTodayDone;

  /// Streak sheet when today is not logged yet.
  ///
  /// In en, this message translates to:
  /// **'Log something today to keep your streak going.'**
  String get streakKeepGoing;

  /// Screen reader label of the week dots.
  ///
  /// In en, this message translates to:
  /// **'Logged on {count} of the last 7 days'**
  String streakWeekSemantics(String count);

  /// Streak sheet footnote.
  ///
  /// In en, this message translates to:
  /// **'The streak counts the days in a row you log something – not how much or little you eat.'**
  String get streakNote;

  /// No description provided for @statsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No entries in this period'**
  String get statsEmptyTitle;

  /// No description provided for @statsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'As soon as you log something, your statistics show up here.'**
  String get statsEmptyText;

  /// Name of the feature that recognises food on a photo with an AI
  ///
  /// In en, this message translates to:
  /// **'AI photo'**
  String get photoTitle;

  /// No description provided for @photoChooseTitle.
  ///
  /// In en, this message translates to:
  /// **'Take a photo of your meal'**
  String get photoChooseTitle;

  /// No description provided for @photoChooseText.
  ///
  /// In en, this message translates to:
  /// **'The AI suggests what\'s on the plate and how much. You check everything before anything is logged.'**
  String get photoChooseText;

  /// No description provided for @photoSentNote.
  ///
  /// In en, this message translates to:
  /// **'Only the photo is sent – downscaled and without location data.'**
  String get photoSentNote;

  /// No description provided for @photoTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get photoTakePhoto;

  /// Button: pick a photo from the photo library
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get photoPickPhoto;

  /// Where the recognised food will be logged, e.g. 'For: Dinner · Today, Nov 14'
  ///
  /// In en, this message translates to:
  /// **'For: {meal} · {day}'**
  String photoTarget(String meal, String day);

  /// Label of the test recognizer (fixed example results, nothing is sent)
  ///
  /// In en, this message translates to:
  /// **'Test AI'**
  String get photoDemoBadge;

  /// No description provided for @photoDemoNote.
  ///
  /// In en, this message translates to:
  /// **'Test AI: nothing is sent. It does not look at your photo and always shows the same example.'**
  String get photoDemoNote;

  /// "Foto vom Etikett": page title
  ///
  /// In en, this message translates to:
  /// **'Read a label'**
  String get labelTitle;

  /// "Foto vom Etikett": heading before the photo
  ///
  /// In en, this message translates to:
  /// **'Take a photo of the nutrition table'**
  String get labelChooseTitle;

  /// "Foto vom Etikett": what happens with the photo
  ///
  /// In en, this message translates to:
  /// **'The AI reads the values and fills in the form for you. You check everything before you save.'**
  String get labelChooseText;

  /// "Foto vom Etikett" with the test AI
  ///
  /// In en, this message translates to:
  /// **'Test AI: nothing is sent. It does not look at your photo and always reads the same example label.'**
  String get labelDemoNote;

  /// "Foto vom Etikett": while the AI works
  ///
  /// In en, this message translates to:
  /// **'The AI is reading the label …'**
  String get labelReading;

  /// "Foto vom Etikett": no table on the photo
  ///
  /// In en, this message translates to:
  /// **'We found no nutrition table on this photo. Take it straight on and sharp, with the whole table.'**
  String get labelFailureNoTable;

  /// "Foto vom Etikett": open the empty form instead
  ///
  /// In en, this message translates to:
  /// **'Enter it yourself'**
  String get labelEnterManually;

  /// "Foto vom Etikett" in a build without AI
  ///
  /// In en, this message translates to:
  /// **'Photo of the label is not in this version yet.'**
  String get labelUnavailableTitle;

  /// Recipes tab: heading of what is left of today's goal.
  ///
  /// In en, this message translates to:
  /// **'Still open today'**
  String get recipesLeftTitle;

  /// Recipes tab: kcal and protein left today (numbers already formatted).
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal · {protein} g protein'**
  String recipesLeftValues(String kcal, String protein);

  /// Recipes tab: kcal left today when the protein goal is reached.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal'**
  String recipesLeftKcalOnly(String kcal);

  /// Recipes tab: shown instead of the values left when the day goal is reached.
  ///
  /// In en, this message translates to:
  /// **'You have reached today\'s calorie goal. The recipes are still proper meals.'**
  String get recipesGoalReached;

  /// Recipes tab: the values are based on the reference intake.
  ///
  /// In en, this message translates to:
  /// **'Based on the reference intake (2,000 kcal) until you set your own goal.'**
  String get recipesReferenceNote;

  /// Recipes tab: label before the meal choice.
  ///
  /// In en, this message translates to:
  /// **'For'**
  String get recipesMealLabel;

  /// Recipes tab: the target of one recipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe with about {kcal} kcal and at least {protein} g protein.'**
  String recipesTarget(String kcal, String protein);

  /// Recipes tab: the target when no protein is missing.
  ///
  /// In en, this message translates to:
  /// **'A recipe with about {kcal} kcal.'**
  String recipesTargetKcalOnly(String kcal);

  /// Recipes tab: label of the wish chips.
  ///
  /// In en, this message translates to:
  /// **'Wishes'**
  String get recipesWishesLabel;

  /// Recipes tab: wish chip.
  ///
  /// In en, this message translates to:
  /// **'Vegetarian'**
  String get recipesWishVegetarian;

  /// Recipes tab: wish chip (at most 20 minutes).
  ///
  /// In en, this message translates to:
  /// **'Quick'**
  String get recipesWishQuick;

  /// Recipes tab: wish chip.
  ///
  /// In en, this message translates to:
  /// **'High protein'**
  String get recipesWishHighProtein;

  /// Recipes tab: label of the free text field.
  ///
  /// In en, this message translates to:
  /// **'What do you have at home? (optional)'**
  String get recipesNoteLabel;

  /// Recipes tab: hint inside the free text field.
  ///
  /// In en, this message translates to:
  /// **'e.g. rice, eggs, peppers'**
  String get recipesNoteHint;

  /// Recipes tab: button that asks the AI.
  ///
  /// In en, this message translates to:
  /// **'Suggest 3 recipes'**
  String get recipesSuggest;

  /// Recipes tab: button after suggestions were shown.
  ///
  /// In en, this message translates to:
  /// **'Suggest 3 new recipes'**
  String get recipesSuggestAgain;

  /// Recipes tab: requests left today.
  ///
  /// In en, this message translates to:
  /// **'{count} of {limit} requests left today'**
  String recipesRemaining(String count, String limit);

  /// Recipes tab: daily limit before the first request.
  ///
  /// In en, this message translates to:
  /// **'{limit} requests per day'**
  String recipesPerDay(String limit);

  /// Recipes tab: what is sent to the AI.
  ///
  /// In en, this message translates to:
  /// **'For the suggestions, your goal, the open values, the meal and your wishes go to the AI server. Our server stores none of it.'**
  String get recipesPrivacy;

  /// Recipes tab: while waiting for the AI.
  ///
  /// In en, this message translates to:
  /// **'The AI is coming up with recipes …'**
  String get recipesLoading;

  /// Recipes tab: below the loading text.
  ///
  /// In en, this message translates to:
  /// **'This takes up to a minute.'**
  String get recipesLoadingHint;

  /// Recipes tab: heading of the AI suggestions.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get recipesIdeasTitle;

  /// Recipes tab: heading of the saved recipes.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get recipesSavedTitle;

  /// Recipes tab: empty list of saved recipes.
  ///
  /// In en, this message translates to:
  /// **'No saved recipes yet. Open a suggestion and tap “Save”.'**
  String get recipesSavedEmpty;

  /// Recipes tab: error.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Check your connection and try again.'**
  String get recipesErrorOffline;

  /// Recipes tab: error.
  ///
  /// In en, this message translates to:
  /// **'That did not work just now. Please try again in a moment.'**
  String get recipesErrorServer;

  /// Recipes tab: daily limit reached.
  ///
  /// In en, this message translates to:
  /// **'All {limit} requests for today are used up. More tomorrow – your saved recipes always open.'**
  String recipesErrorDailyLimit(String limit);

  /// Recipes tab: limit per network reached.
  ///
  /// In en, this message translates to:
  /// **'All requests from this network are used up for today. Try again tomorrow or on another Wi-Fi.'**
  String get recipesErrorNetworkLimit;

  /// Recipes tab: monthly budget spent.
  ///
  /// In en, this message translates to:
  /// **'The AI is taking a break. Please try again later.'**
  String get recipesErrorBudget;

  /// Recipes tab: the AI found nothing that fits.
  ///
  /// In en, this message translates to:
  /// **'The AI could not find recipes for this. Change your wishes or the text.'**
  String get recipesErrorNotPossible;

  /// Recipes tab in a build without AI.
  ///
  /// In en, this message translates to:
  /// **'Recipes are not available in this version yet.'**
  String get recipesUnavailableTitle;

  /// Recipes tab when no meal is visible.
  ///
  /// In en, this message translates to:
  /// **'All meals are hidden. Show at least one under Profile → Meals.'**
  String get recipesNoMeal;

  /// Recipes tab: shown with the test AI.
  ///
  /// In en, this message translates to:
  /// **'Test AI: the recipes are fixed examples, not made for your day.'**
  String get recipesDemoNote;

  /// A recipe's total time.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String recipeMinutes(String minutes);

  /// A recipe's protein.
  ///
  /// In en, this message translates to:
  /// **'{value} g protein'**
  String recipeProtein(String value);

  /// Recipe page: the portion and its weight.
  ///
  /// In en, this message translates to:
  /// **'1 serving · {grams} g'**
  String recipePortion(String grams);

  /// Serving name of a logged recipe.
  ///
  /// In en, this message translates to:
  /// **'1 serving'**
  String get recipePortionLabel;

  /// Recipe page: note above the nutrients.
  ///
  /// In en, this message translates to:
  /// **'The AI estimated the nutrients from the ingredients.'**
  String get recipeEstimateNote;

  /// Recipe page: heading.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get recipeIngredientsTitle;

  /// Recipe page: heading of the steps.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get recipeStepsTitle;

  /// Recipe page: main button; opens the food to log it.
  ///
  /// In en, this message translates to:
  /// **'Cooked – log it'**
  String get recipeCooked;

  /// Recipe page: save the recipe.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get recipeSave;

  /// Recipe page: the recipe is saved (tap removes it).
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get recipeSaved;

  /// Snack bar after removing a saved recipe.
  ///
  /// In en, this message translates to:
  /// **'Removed from saved'**
  String get recipeUnsaved;

  /// Recipe page when the recipe no longer exists.
  ///
  /// In en, this message translates to:
  /// **'This recipe is gone.'**
  String get recipeGone;

  /// Screen-reader label of the photo thumbnail
  ///
  /// In en, this message translates to:
  /// **'Your photo'**
  String get photoThumbnail;

  /// No description provided for @photoAnalysing.
  ///
  /// In en, this message translates to:
  /// **'The AI is looking at your photo …'**
  String get photoAnalysing;

  /// No description provided for @photoScanFoods.
  ///
  /// In en, this message translates to:
  /// **'Finding the foods …'**
  String get photoScanFoods;

  /// No description provided for @photoScanAmounts.
  ///
  /// In en, this message translates to:
  /// **'Estimating amounts …'**
  String get photoScanAmounts;

  /// No description provided for @photoScanNutrients.
  ///
  /// In en, this message translates to:
  /// **'Working out the nutrients …'**
  String get photoScanNutrients;

  /// No description provided for @photoUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'AI photo isn\'t available in this version yet.'**
  String get photoUnavailableTitle;

  /// No description provided for @photoUnavailableText.
  ///
  /// In en, this message translates to:
  /// **'Search for your food in the list or scan the barcode.'**
  String get photoUnavailableText;

  /// No description provided for @photoFailureOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. AI photo needs the internet.'**
  String get photoFailureOffline;

  /// No description provided for @photoFailureTimeout.
  ///
  /// In en, this message translates to:
  /// **'The analysis took too long. Try again in a moment.'**
  String get photoFailureTimeout;

  /// The daily limit of photos per user is reached
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You\'ve already had 1 photo analysed today. You can continue tomorrow.} other{You\'ve already had {count} photos analysed today. You can continue tomorrow.}}'**
  String photoFailureDailyLimit(int count);

  /// The monthly budget of the app's AI costs is used up
  ///
  /// In en, this message translates to:
  /// **'AI photo is no longer available this month.'**
  String get photoFailureBudget;

  /// No description provided for @photoFailureNotFood.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t spot any food in this photo. Try another photo.'**
  String get photoFailureNotFood;

  /// No description provided for @photoFailureUnreadable.
  ///
  /// In en, this message translates to:
  /// **'We can\'t read this photo. Please use another one.'**
  String get photoFailureUnreadable;

  /// No description provided for @photoFailureServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong with the analysis. Try again later.'**
  String get photoFailureServer;

  /// No description provided for @photoFailureCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'The app may not use the camera. You can allow it in your phone\'s settings.'**
  String get photoFailureCameraDenied;

  /// No description provided for @photoFailurePhotosDenied.
  ///
  /// In en, this message translates to:
  /// **'The app may not open your photos. You can allow it in your phone\'s settings.'**
  String get photoFailurePhotosDenied;

  /// No description provided for @photoFailureNoCamera.
  ///
  /// In en, this message translates to:
  /// **'There\'s no camera here. Choose a photo instead.'**
  String get photoFailureNoCamera;

  /// No description provided for @photoAnotherPhoto.
  ///
  /// In en, this message translates to:
  /// **'Another photo'**
  String get photoAnotherPhoto;

  /// Button: back to the normal search instead of the photo
  ///
  /// In en, this message translates to:
  /// **'Search for food'**
  String get photoSearchInstead;

  /// No description provided for @photoReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Check the suggestions'**
  String get photoReviewTitle;

  /// No description provided for @photoReviewHint.
  ///
  /// In en, this message translates to:
  /// **'The AI estimates – check the amounts before you add them.'**
  String get photoReviewHint;

  /// What the AI saw, above the food it was matched to
  ///
  /// In en, this message translates to:
  /// **'Recognised: {name}'**
  String photoRecognizedAs(String name);

  /// How sure the AI is about one suggestion; level = low/medium/high
  ///
  /// In en, this message translates to:
  /// **'{level, select, low{confidence low} medium{confidence medium} high{confidence high} other{}}'**
  String photoConfidence(String level);

  /// No description provided for @photoNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching food found'**
  String get photoNoMatch;

  /// No description provided for @photoChooseFood.
  ///
  /// In en, this message translates to:
  /// **'Choose food'**
  String get photoChooseFood;

  /// No description provided for @photoChangeFood.
  ///
  /// In en, this message translates to:
  /// **'Choose another food'**
  String get photoChangeFood;

  /// The range the AI estimated, e.g. 'AI estimate: 300–400 g'
  ///
  /// In en, this message translates to:
  /// **'AI estimate: {range}'**
  String photoEstimateRange(String range);

  /// Tooltip of the remove button of one suggestion
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String photoRemoveRow(String name);

  /// Button: add a row for something the AI missed
  ///
  /// In en, this message translates to:
  /// **'Add food'**
  String get photoAddRow;

  /// Sum of all rows, e.g. 'Total: 712 kcal'
  ///
  /// In en, this message translates to:
  /// **'Total: {kcal}'**
  String photoTotal(String kcal);

  /// No description provided for @photoFixRowsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a food and a valid amount for each row – or remove the row.'**
  String get photoFixRowsHint;

  /// Main button of the review screen
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to add} =1{Add 1 entry} other{Add {count} entries}}'**
  String photoAddEntries(int count);

  /// SnackBar after adding the reviewed suggestions. slot = breakfast/lunch/dinner/snacks for the built-in meals (German articles), otherwise 'other'.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry} other{{count} entries}} added to {meal}'**
  String photoEntriesAdded(int count, String slot, String meal);

  /// No description provided for @photoRemainingToday.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No AI photos left today} =1{1 AI photo left today} other{{count} AI photos left today}}'**
  String photoRemainingToday(int count);

  /// Header of the consent page for all AI features (KI-Foto, label, estimate, recipes)
  ///
  /// In en, this message translates to:
  /// **'AI features'**
  String get aiConsentHeader;

  /// No description provided for @photoConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow AI features?'**
  String get photoConsentTitle;

  /// No description provided for @photoConsentIntro.
  ///
  /// In en, this message translates to:
  /// **'AI photo, label reading, “Estimate with AI” and recipes use an AI: it recognises food in photos, estimates nutrition values and suggests recipes.'**
  String get photoConsentIntro;

  /// No description provided for @photoConsentWhatTitle.
  ///
  /// In en, this message translates to:
  /// **'What is sent'**
  String get photoConsentWhatTitle;

  /// No description provided for @photoConsentWhatText.
  ///
  /// In en, this message translates to:
  /// **'Only what each feature needs: the photo (downscaled, without location data), the search term or your recipe request (meal, calories, protein, your goal and your note).'**
  String get photoConsentWhatText;

  /// No description provided for @photoConsentWhoTitle.
  ///
  /// In en, this message translates to:
  /// **'To whom'**
  String get photoConsentWhoTitle;

  /// No description provided for @photoConsentWhoText.
  ///
  /// In en, this message translates to:
  /// **'Our server on Cloudflare processes the request and forwards it to Anthropic (Claude) for analysis.'**
  String get photoConsentWhoText;

  /// No description provided for @photoConsentNotTitle.
  ///
  /// In en, this message translates to:
  /// **'What is not sent'**
  String get photoConsentNotTitle;

  /// No description provided for @photoConsentNotText.
  ///
  /// In en, this message translates to:
  /// **'The app sends no full diary entries, weight or age. Keep personal details out of photos and free text.'**
  String get photoConsentNotText;

  /// No description provided for @photoConsentEstimateTitle.
  ///
  /// In en, this message translates to:
  /// **'Only estimates'**
  String get photoConsentEstimateTitle;

  /// No description provided for @photoConsentEstimateText.
  ///
  /// In en, this message translates to:
  /// **'The AI can be wrong. You check every suggestion before anything is logged.'**
  String get photoConsentEstimateText;

  /// No description provided for @photoConsentWithdrawTitle.
  ///
  /// In en, this message translates to:
  /// **'You can change your mind'**
  String get photoConsentWithdrawTitle;

  /// No description provided for @photoConsentWithdrawText.
  ///
  /// In en, this message translates to:
  /// **'You can withdraw your permission any time in Profile under “AI features allowed”.'**
  String get photoConsentWithdrawText;

  /// No description provided for @photoConsentAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get photoConsentAllow;

  /// No description provided for @photoConsentNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get photoConsentNotNow;

  /// Switch in Profile: whether meal photos may be sent to the AI
  ///
  /// In en, this message translates to:
  /// **'AI features allowed'**
  String get profilePhotoConsent;

  /// No description provided for @profilePhotoConsentOn.
  ///
  /// In en, this message translates to:
  /// **'Photos, search terms and recipe requests go to the AI server.'**
  String get profilePhotoConsentOn;

  /// No description provided for @profilePhotoConsentOff.
  ///
  /// In en, this message translates to:
  /// **'Off – nothing is sent to the AI.'**
  String get profilePhotoConsentOff;

  /// No description provided for @profilePhotoConsentWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'AI features are off. Nothing more will be sent to the AI.'**
  String get profilePhotoConsentWithdrawn;

  /// No description provided for @aboutPrivacyPhotoText.
  ///
  /// In en, this message translates to:
  /// **'AI photo: only if you allow it, the photo of your meal – downscaled and without location data – goes to the app\'s AI server to recognise the food. Diary data is never sent.'**
  String get aboutPrivacyPhotoText;

  /// Review screen of the test AI: makes clear the suggestions do not come from the photo
  ///
  /// In en, this message translates to:
  /// **'Test AI: it does not look at your photo and always shows the same example.'**
  String get photoDemoReviewNote;

  /// Marks a food whose nutrition values the AI estimated (KI-Foto or "Estimate with AI" in the search; not checked data)
  ///
  /// In en, this message translates to:
  /// **'AI estimate'**
  String get aiEstimateLabel;

  /// Button in a review row: log the AI's own estimate instead of the matched food
  ///
  /// In en, this message translates to:
  /// **'Use AI estimate'**
  String get photoUseAiEstimate;

  /// No description provided for @ratingAiEstimate.
  ///
  /// In en, this message translates to:
  /// **'AI estimates get no traffic-light rating – the values are only estimated.'**
  String get ratingAiEstimate;

  /// Row in Profile that opens the reminder settings
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get profileReminders;

  /// No description provided for @profileRemindersOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get profileRemindersOn;

  /// No description provided for @profileRemindersOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get profileRemindersOff;

  /// Title of the reminder settings page
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersTitle;

  /// Main switch on the reminder settings page
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersMasterTitle;

  /// No description provided for @remindersMasterText.
  ///
  /// In en, this message translates to:
  /// **'Short notes from the app. They are planned on your phone only – nothing is sent anywhere.'**
  String get remindersMasterText;

  /// Switch: one reminder per meal if nothing is logged for it
  ///
  /// In en, this message translates to:
  /// **'Forgot a meal?'**
  String get remindersMealsTitle;

  /// No description provided for @remindersMealsText.
  ///
  /// In en, this message translates to:
  /// **'Only if nothing is logged for that meal on that day yet.'**
  String get remindersMealsText;

  /// Reminder time of one meal, e.g. 'um 10:00'
  ///
  /// In en, this message translates to:
  /// **'at {time}'**
  String remindersMealAt(String time);

  /// A meal without reminder time
  ///
  /// In en, this message translates to:
  /// **'No reminder'**
  String get remindersMealOff;

  /// Semantics label of the switch of one meal's reminder
  ///
  /// In en, this message translates to:
  /// **'Reminder for {meal}'**
  String remindersMealSwitch(String meal);

  /// No description provided for @remindersEveningTitle.
  ///
  /// In en, this message translates to:
  /// **'Evening reminder'**
  String get remindersEveningTitle;

  /// Subtitle of the evening reminder switch
  ///
  /// In en, this message translates to:
  /// **'Every evening: log your whole day.'**
  String get remindersEveningText;

  /// No description provided for @remindersWeeklyTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly review'**
  String get remindersWeeklyTitle;

  /// Subtitle of the weekly review switch
  ///
  /// In en, this message translates to:
  /// **'Sundays: your week in the statistics.'**
  String get remindersWeeklyText;

  /// No description provided for @remindersGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Goal reached'**
  String get remindersGoalTitle;

  /// No description provided for @remindersGoalText.
  ///
  /// In en, this message translates to:
  /// **'When you reach your calorie or protein goal for the day.'**
  String get remindersGoalText;

  /// No description provided for @remindersGoalNeedsGoal.
  ///
  /// In en, this message translates to:
  /// **'Works only with your own daily goal.'**
  String get remindersGoalNeedsGoal;

  /// Row that opens a time picker
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get remindersTime;

  /// Shown when the system does not allow notifications
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get remindersDeniedTitle;

  /// No description provided for @remindersDeniedIos.
  ///
  /// In en, this message translates to:
  /// **'Mealtrack AI may not send you notifications right now. You can allow them in the iPhone settings: Apps → Mealtrack AI → Notifications → “Allow Notifications”.'**
  String get remindersDeniedIos;

  /// No description provided for @remindersDeniedAndroid.
  ///
  /// In en, this message translates to:
  /// **'Mealtrack AI may not send you notifications right now. You can allow them in your phone\'s settings: Apps → Mealtrack AI → Notifications.'**
  String get remindersDeniedAndroid;

  /// No description provided for @remindersOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get remindersOpenSettings;

  /// No description provided for @remindersEnabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Reminders are on. You can change them in Profile.'**
  String get remindersEnabledSnack;

  /// Card on Today that offers reminders
  ///
  /// In en, this message translates to:
  /// **'Turn on reminders?'**
  String get todayRemindersCardTitle;

  /// No description provided for @todayRemindersCardText.
  ///
  /// In en, this message translates to:
  /// **'A short note when a meal is not logged yet – and on Sunday your week in review.'**
  String get todayRemindersCardText;

  /// No description provided for @todayRemindersCardButton.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get todayRemindersCardButton;

  /// Title of the meal reminder, e.g. 'Frühstück schon eingetragen?'
  ///
  /// In en, this message translates to:
  /// **'{meal} logged yet?'**
  String notificationMealTitle(String meal);

  /// Text of the meal reminder. slot = breakfast/lunch/dinner/snacks for the built-in meals (German articles), otherwise 'other'.
  ///
  /// In en, this message translates to:
  /// **'Nothing is logged for {meal} today yet – tap here to add it.'**
  String notificationMealBody(String slot, String meal);

  /// No description provided for @notificationEveningTitle.
  ///
  /// In en, this message translates to:
  /// **'All logged?'**
  String get notificationEveningTitle;

  /// No description provided for @notificationEveningBody.
  ///
  /// In en, this message translates to:
  /// **'Remember to log your whole day.'**
  String get notificationEveningBody;

  /// No description provided for @notificationWeeklyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your week in review'**
  String get notificationWeeklyTitle;

  /// No description provided for @notificationWeeklyBody.
  ///
  /// In en, this message translates to:
  /// **'Your week is done – have a look at your statistics.'**
  String get notificationWeeklyBody;

  /// Neutral, never judging
  ///
  /// In en, this message translates to:
  /// **'Calorie goal reached'**
  String get notificationGoalKcalTitle;

  /// No description provided for @notificationGoalKcalBody.
  ///
  /// In en, this message translates to:
  /// **'You have reached your calorie goal for today.'**
  String get notificationGoalKcalBody;

  /// No description provided for @notificationGoalProteinTitle.
  ///
  /// In en, this message translates to:
  /// **'Protein goal done!'**
  String get notificationGoalProteinTitle;

  /// No description provided for @notificationGoalProteinBody.
  ///
  /// In en, this message translates to:
  /// **'Nice – you reached your protein goal for today.'**
  String get notificationGoalProteinBody;

  /// Android notification channel name
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get notificationChannelReminders;

  /// No description provided for @notificationChannelRemindersText.
  ///
  /// In en, this message translates to:
  /// **'Meals, evening and weekly review'**
  String get notificationChannelRemindersText;

  /// Android notification channel name
  ///
  /// In en, this message translates to:
  /// **'Goal reached'**
  String get notificationChannelGoals;

  /// No description provided for @notificationChannelGoalsText.
  ///
  /// In en, this message translates to:
  /// **'When you reach a daily goal'**
  String get notificationChannelGoalsText;

  /// Profile row with a switch: the Live Activity (Lock Screen and Dynamic Island, iOS only).
  ///
  /// In en, this message translates to:
  /// **'Live Activity'**
  String get profileLiveActivity;

  /// Subtitle of the Live Activity row.
  ///
  /// In en, this message translates to:
  /// **'Show calories, macros and active fasts on your Lock Screen and in the Dynamic Island.'**
  String get profileLiveActivityText;

  /// Subtitle of the Live Activity row when Live Activities are turned off for the app in the iOS settings.
  ///
  /// In en, this message translates to:
  /// **'Turned off in iOS Settings: Mealtrack AI → Live Activities'**
  String get profileLiveActivityDisabled;

  /// Live Activity headline with a goal: kcal left today. kcal is already formatted (may be 'at most 850').
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal left'**
  String liveActivityLeft(String kcal);

  /// Live Activity headline above the goal. Neutral wording, no warning.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal over your goal'**
  String liveActivityOver(String kcal);

  /// Live Activity headline without a goal: kcal eaten today.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal eaten'**
  String liveActivityEaten(String kcal);

  /// Live Activity second line: kcal eaten of the daily goal.
  ///
  /// In en, this message translates to:
  /// **'{eaten} of {goal} kcal'**
  String liveActivityOfGoal(String eaten, String goal);

  /// Live Activity after midnight: the numbers are from yesterday until the app is opened.
  ///
  /// In en, this message translates to:
  /// **'Open the app for today'**
  String get liveActivityStale;

  /// Screen reader label of the small check mark on search rows whose values come from the lists bundled with the app (BLS, Open Food Facts averages)
  ///
  /// In en, this message translates to:
  /// **'checked values'**
  String get searchCheckedValues;

  /// Card at the end of the search results that offers the AI estimate
  ///
  /// In en, this message translates to:
  /// **'Not what you\'re looking for?'**
  String get estimatePromptTitle;

  /// Search: card title when the search names a restaurant chain (McDonald's, Burger King …)
  ///
  /// In en, this message translates to:
  /// **'Something from {chain}?'**
  String estimateChainTitle(String chain);

  /// Search: text below the chain card title
  ///
  /// In en, this message translates to:
  /// **'The AI knows many of the chain\'s products. The values are estimates, check them quickly.'**
  String get estimateChainText;

  /// Button in the search: ask the AI (our server, Claude) for typical variants of the search term with estimated nutrition values
  ///
  /// In en, this message translates to:
  /// **'Estimate with AI'**
  String get estimateButton;

  /// Small note below the "Estimate with AI" button: what leaves the phone
  ///
  /// In en, this message translates to:
  /// **'For this, your search term is sent to the AI server.'**
  String get estimatePrivacyNote;

  /// Section title above the foods the AI estimated for the search term
  ///
  /// In en, this message translates to:
  /// **'AI estimate'**
  String get estimateSectionTitle;

  /// Shown while the AI estimate for the search term loads
  ///
  /// In en, this message translates to:
  /// **'The AI is estimating typical variants …'**
  String get estimateLoading;

  /// Small note below the AI estimates in the search
  ///
  /// In en, this message translates to:
  /// **'Estimated by the AI – the values can be far off. Tap a variant to open it.'**
  String get estimateResultNote;

  /// AI estimate in the search: no internet connection
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. The AI estimate needs internet.'**
  String get estimateFailureOffline;

  /// AI estimate in the search: the daily limit per user is reached
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You\'ve used up today\'s AI estimates (1 per day). You can continue tomorrow.} other{You\'ve used up today\'s AI estimates ({count} per day). You can continue tomorrow.}}'**
  String estimateFailureDailyLimit(int count);

  /// AI estimate in the search: too many estimates from one network (IP address) today
  ///
  /// In en, this message translates to:
  /// **'This network has already asked for a lot of AI estimates today. Try again tomorrow or over another network, for example mobile data.'**
  String get estimateFailureNetworkLimit;

  /// AI estimate in the search: the monthly budget of the app's AI costs is used up
  ///
  /// In en, this message translates to:
  /// **'AI estimates are no longer available this month.'**
  String get estimateFailureBudget;

  /// AI estimate in the search: the search term is not a food or drink
  ///
  /// In en, this message translates to:
  /// **'The AI can\'t estimate this – is it a food or a drink?'**
  String get estimateFailureNotFood;

  /// AI estimate in the search: any other problem (server error, timeout, unreadable answer)
  ///
  /// In en, this message translates to:
  /// **'Something went wrong with the AI estimate. Try again in a moment.'**
  String get estimateFailureServer;

  /// Comparison of the average with the period before.
  ///
  /// In en, this message translates to:
  /// **'{difference, select, less{{kcal} kcal less a day than } more{{kcal} kcal more a day than } other{The same as }}{range, select, week{last week} month{last month} other{the 3 months before}}'**
  String statsVsPrevious(String difference, String kcal, String range);

  /// Days in a row with entries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String statsStreakValue(int count);

  /// Days near the kcal goal.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} days within your goal (±10%)'**
  String statsDaysNearGoal(String count, String total);

  /// Days with enough protein.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} days with at least {grams} g protein'**
  String statsProteinDays(String count, String total, String grams);

  /// Screen reader label of the flame.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Streak: 1 day in a row} other{Streak: {count} days in a row}}'**
  String streakSemantics(int count);

  /// Title of the streak sheet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No streak yet} =1{1 day in a row} other{{count} days in a row}}'**
  String streakDays(int count);

  /// Longest streak.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Record: none yet} =1{Record: 1 day} other{Record: {count} days}}'**
  String streakRecord(int count);

  /// Milestone card title.
  ///
  /// In en, this message translates to:
  /// **'{count} days in a row – great!'**
  String streakMilestoneTitle(int count);

  /// Milestone card text.
  ///
  /// In en, this message translates to:
  /// **'You logged {count} days in a row.'**
  String streakMilestoneText(int count);

  /// Today: title of the fasting card with the plan, e.g. "Fasten · 16:8"
  ///
  /// In en, this message translates to:
  /// **'Fasting · {plan}'**
  String fastingTitle(String plan);

  /// Fasting card when no fast runs
  ///
  /// In en, this message translates to:
  /// **'Start after your last meal of the day.'**
  String get fastingIdleHint;

  /// Button: start a fast
  ///
  /// In en, this message translates to:
  /// **'Start fasting'**
  String get fastingStart;

  /// Button: end the running fast
  ///
  /// In en, this message translates to:
  /// **'End fast'**
  String get fastingEnd;

  /// Fasting time left, e.g. "noch 5 h 12 min"
  ///
  /// In en, this message translates to:
  /// **'{time} to go'**
  String fastingRemaining(String time);

  /// Time fasted so far
  ///
  /// In en, this message translates to:
  /// **'{time} fasted'**
  String fastingElapsed(String time);

  /// When the fast is complete (today)
  ///
  /// In en, this message translates to:
  /// **'Goal at {time}'**
  String fastingGoalAt(String time);

  /// When the fast is complete (tomorrow)
  ///
  /// In en, this message translates to:
  /// **'Goal tomorrow at {time}'**
  String fastingGoalTomorrowAt(String time);

  /// The planned fasting time is reached
  ///
  /// In en, this message translates to:
  /// **'Done!'**
  String get fastingDone;

  /// Fast complete: since when the user may eat
  ///
  /// In en, this message translates to:
  /// **'Your fasting window ended at {time}.'**
  String fastingDoneSince(String time);

  /// Button with the start time of the fast (tap to change it)
  ///
  /// In en, this message translates to:
  /// **'Started {time}'**
  String fastingStartedAt(String time);

  /// Screen reader / time picker title: change the start of the fast
  ///
  /// In en, this message translates to:
  /// **'Change start'**
  String get fastingChangeStart;

  /// A duration
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String fastingHoursMinutes(int hours, int minutes);

  /// A duration in whole hours
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String fastingHours(int hours);

  /// A duration under an hour
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String fastingMinutes(int minutes);

  /// Title of the fasting settings sheet and tooltip of its button
  ///
  /// In en, this message translates to:
  /// **'Fasting settings'**
  String get fastingSettingsTitle;

  /// Fasting settings: the plan
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get fastingPlanLabel;

  /// What the chosen plan means
  ///
  /// In en, this message translates to:
  /// **'Fast for {fast} hours, eat within {eat} hours.'**
  String fastingPlanText(int fast, int eat);

  /// Fasting settings: hint below the plans
  ///
  /// In en, this message translates to:
  /// **'16:8 is the usual start. While fasting, water, unsweetened tea and black coffee are fine.'**
  String get fastingPlanHint;

  /// Fasting settings: opens the hint who should not fast
  ///
  /// In en, this message translates to:
  /// **'Who should not fast'**
  String get fastingWhoNot;

  /// Title of the hint before the first fast
  ///
  /// In en, this message translates to:
  /// **'Before you fast'**
  String get fastingHintTitle;

  /// Hint before the first fast: intro to the list
  ///
  /// In en, this message translates to:
  /// **'Intermittent fasting is not for everyone. Please don\'t fast if you …'**
  String get fastingHintIntro;

  /// Hint before the first fast: one item per line
  ///
  /// In en, this message translates to:
  /// **'are pregnant or breastfeeding\nare under 18\nhave or had an eating disorder\nare underweight\ntreat diabetes with insulin or glucose-lowering tablets'**
  String get fastingHintItems;

  /// Hint before the first fast: last sentence
  ///
  /// In en, this message translates to:
  /// **'If you are ill or take medication regularly, ask your doctor first.'**
  String get fastingHintDoctor;

  /// Hint before the first fast: start button
  ///
  /// In en, this message translates to:
  /// **'I am at least 18 and want to start'**
  String get fastingHintConfirm;

  /// Snack bar after ending a fast before its goal
  ///
  /// In en, this message translates to:
  /// **'Fast ended after {time}.'**
  String fastingEndedEarly(String time);

  /// Snack bar after ending a fast that reached its goal
  ///
  /// In en, this message translates to:
  /// **'Well done – {time} fasted!'**
  String fastingEndedDone(String time);

  /// Snack bar after logging food during a fast
  ///
  /// In en, this message translates to:
  /// **'You\'re still fasting ({time} left). End your fast?'**
  String fastingPromptRunning(String time);

  /// Snack bar after logging food after the fasting goal
  ///
  /// In en, this message translates to:
  /// **'Fasting goal reached. End your fast now?'**
  String get fastingPromptDone;

  /// Snack bar action: end the fast
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get fastingPromptAction;

  /// Notification when the fasting time is over; also on the Live Activity
  ///
  /// In en, this message translates to:
  /// **'Fast complete'**
  String get notificationFastingDoneTitle;

  /// Notification when the fasting time is over
  ///
  /// In en, this message translates to:
  /// **'Your {hours}-hour fasting window has ended.'**
  String notificationFastingDoneBody(int hours);

  /// Android notification channel name
  ///
  /// In en, this message translates to:
  /// **'Fasting'**
  String get notificationChannelFasting;

  /// Android notification channel description
  ///
  /// In en, this message translates to:
  /// **'When your fasting time is over'**
  String get notificationChannelFastingText;

  /// Fasting card: a planned start later today
  ///
  /// In en, this message translates to:
  /// **'starts at {time}'**
  String fastingPlannedHeadline(String time);

  /// Fasting card: time until the planned start, e.g. "in 1 h 18 min"
  ///
  /// In en, this message translates to:
  /// **'in {time}'**
  String fastingPlannedIn(String time);

  /// Button with the start of the fast today (tap to change it)
  ///
  /// In en, this message translates to:
  /// **'Start today {time}'**
  String fastingStartToday(String time);

  /// Button with the start of the fast yesterday (tap to change it)
  ///
  /// In en, this message translates to:
  /// **'Start yesterday {time}'**
  String fastingStartYesterday(String time);

  /// Live Activity: a fast that starts later, e.g. "Beginn 20:00 · Ziel 12:00"
  ///
  /// In en, this message translates to:
  /// **'Start {start} · goal {end}'**
  String fastingLiveActivityPlanned(String start, String end);

  /// Appearance sheet: heading above the three dark designs
  ///
  /// In en, this message translates to:
  /// **'Dark design'**
  String get appearanceDarkStyle;

  /// Appearance sheet: hint under the dark design heading
  ///
  /// In en, this message translates to:
  /// **'Used whenever the app is dark.'**
  String get appearanceDarkStyleHint;

  /// Dark design: blurred food photo behind see-through cards
  ///
  /// In en, this message translates to:
  /// **'Glass & photo'**
  String get darkStyleGlass;

  /// Dark design: every card in its own colour
  ///
  /// In en, this message translates to:
  /// **'Colourful cards'**
  String get darkStyleColorful;

  /// Dark design: evening sky with stars
  ///
  /// In en, this message translates to:
  /// **'Evening sky'**
  String get darkStyleSky;

  /// Screen reader: the chosen dark design
  ///
  /// In en, this message translates to:
  /// **'{name}, selected'**
  String darkStyleSelected(String name);

  /// Onboarding: skips the whole onboarding
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// Onboarding: next question
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onboardingNext;

  /// Onboarding: previous question
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// Onboarding: first and last button
  ///
  /// In en, this message translates to:
  /// **'Let\'s go'**
  String get onboardingStart;

  /// Onboarding: welcome title
  ///
  /// In en, this message translates to:
  /// **'Great to have you here!'**
  String get onboardingWelcomeTitle;

  /// Onboarding: welcome text
  ///
  /// In en, this message translates to:
  /// **'A few short questions, then we work out your daily goal. It takes about a minute.'**
  String get onboardingWelcomeText;

  /// No description provided for @onboardingFoodTomatoes.
  ///
  /// In en, this message translates to:
  /// **'Tomatoes'**
  String get onboardingFoodTomatoes;

  /// No description provided for @onboardingFoodChickpeas.
  ///
  /// In en, this message translates to:
  /// **'Chickpeas'**
  String get onboardingFoodChickpeas;

  /// No description provided for @onboardingFoodSweetPotato.
  ///
  /// In en, this message translates to:
  /// **'Sweet potato'**
  String get onboardingFoodSweetPotato;

  /// No description provided for @onboardingFoodAvocado.
  ///
  /// In en, this message translates to:
  /// **'Avocado'**
  String get onboardingFoodAvocado;

  /// No description provided for @onboardingWelcomePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get onboardingWelcomePhotoTitle;

  /// No description provided for @onboardingWelcomePhotoText.
  ///
  /// In en, this message translates to:
  /// **'AI estimates the calories'**
  String get onboardingWelcomePhotoText;

  /// No description provided for @onboardingWelcomeScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan a product'**
  String get onboardingWelcomeScanTitle;

  /// No description provided for @onboardingWelcomeScanText.
  ///
  /// In en, this message translates to:
  /// **'With a traffic light at a glance'**
  String get onboardingWelcomeScanText;

  /// No description provided for @onboardingWelcomeGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'Your daily goal'**
  String get onboardingWelcomeGoalTitle;

  /// No description provided for @onboardingWelcomeGoalText.
  ///
  /// In en, this message translates to:
  /// **'Worked out in a minute'**
  String get onboardingWelcomeGoalText;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'What is your goal?'**
  String get onboardingDirectionTitle;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Lose weight'**
  String get onboardingLose;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Keep my weight'**
  String get onboardingMaintain;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Gain weight'**
  String get onboardingGain;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'Your sex'**
  String get onboardingSexTitle;

  /// Onboarding hint
  ///
  /// In en, this message translates to:
  /// **'Your body uses a little more or less energy depending on your sex.'**
  String get onboardingSexText;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How old are you?'**
  String get onboardingAgeTitle;

  /// Onboarding wheel item
  ///
  /// In en, this message translates to:
  /// **'{years} years'**
  String onboardingYears(int years);

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How tall are you?'**
  String get onboardingHeightTitle;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How much do you weigh?'**
  String get onboardingWeightTitle;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'What is your target weight?'**
  String get onboardingTargetTitle;

  /// Onboarding: no target weight
  ///
  /// In en, this message translates to:
  /// **'Not sure yet'**
  String get onboardingTargetUnknown;

  /// Onboarding: target below current weight
  ///
  /// In en, this message translates to:
  /// **'{kg} less than now'**
  String onboardingTargetDifference(String kg);

  /// Onboarding: target above current weight
  ///
  /// In en, this message translates to:
  /// **'{kg} more than now'**
  String onboardingTargetMore(String kg);

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How fast do you want to lose weight?'**
  String get onboardingPaceTitle;

  /// Onboarding answer: 0.25 kg per week
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get onboardingPaceSlow;

  /// Onboarding answer text
  ///
  /// In en, this message translates to:
  /// **'0.25 kg per week – kindest to your muscles'**
  String get onboardingPaceSlowText;

  /// Onboarding answer: 0.5 kg per week
  ///
  /// In en, this message translates to:
  /// **'Faster'**
  String get onboardingPaceFast;

  /// Onboarding answer text
  ///
  /// In en, this message translates to:
  /// **'0.5 kg per week'**
  String get onboardingPaceFastText;

  /// Onboarding: rough date of reaching the target
  ///
  /// In en, this message translates to:
  /// **'You will reach your goal around {when}.'**
  String onboardingEta(String when);

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'Do you do strength training?'**
  String get onboardingTrainingTitle;

  /// Onboarding hint
  ///
  /// In en, this message translates to:
  /// **'With weights or your own body weight. It decides how much protein you need.'**
  String get onboardingTrainingText;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get onboardingTrainingNone;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Now and then'**
  String get onboardingTrainingSometimes;

  /// Onboarding answer text
  ///
  /// In en, this message translates to:
  /// **'about once a week'**
  String get onboardingTrainingSometimesText;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Regularly'**
  String get onboardingTrainingRegularly;

  /// Onboarding answer text
  ///
  /// In en, this message translates to:
  /// **'twice a week or more'**
  String get onboardingTrainingRegularlyText;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How active is your everyday life?'**
  String get onboardingActivityTitle;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'How should your app look?'**
  String get onboardingDesignTitle;

  /// Onboarding hint
  ///
  /// In en, this message translates to:
  /// **'Tap a design – the app shows it right away.'**
  String get onboardingDesignText;

  /// No description provided for @onboardingDesignLater.
  ///
  /// In en, this message translates to:
  /// **'You can change this later in the settings.'**
  String get onboardingDesignLater;

  /// Onboarding design tile
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get onboardingDesignLight;

  /// Onboarding question
  ///
  /// In en, this message translates to:
  /// **'Shall we remind you?'**
  String get onboardingRemindersTitle;

  /// Onboarding text
  ///
  /// In en, this message translates to:
  /// **'A short note when a meal is still missing – and your weekly review on Sundays. You can turn it off any time.'**
  String get onboardingRemindersText;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Yes, remind me'**
  String get onboardingRemindersYes;

  /// Onboarding answer
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get onboardingRemindersLater;

  /// Onboarding: calculating
  ///
  /// In en, this message translates to:
  /// **'Creating your plan …'**
  String get onboardingBuildingTitle;

  /// Onboarding checklist
  ///
  /// In en, this message translates to:
  /// **'Basal metabolic rate worked out'**
  String get onboardingBuildingBmr;

  /// Onboarding checklist
  ///
  /// In en, this message translates to:
  /// **'Calorie goal set'**
  String get onboardingBuildingKcal;

  /// Onboarding checklist
  ///
  /// In en, this message translates to:
  /// **'Protein, carbs and fat adjusted'**
  String get onboardingBuildingMacros;

  /// Onboarding: result title
  ///
  /// In en, this message translates to:
  /// **'Your daily goal'**
  String get onboardingResultTitle;

  /// Onboarding: unit under the goal
  ///
  /// In en, this message translates to:
  /// **'kcal per day'**
  String get onboardingResultKcal;

  /// Onboarding: result hint
  ///
  /// In en, this message translates to:
  /// **'You can adjust it any time in your profile.'**
  String get onboardingResultText;

  /// Profile: opens the onboarding questions
  ///
  /// In en, this message translates to:
  /// **'Work out my goal again'**
  String get onboardingRedo;

  /// Profile: subtitle
  ///
  /// In en, this message translates to:
  /// **'The questions from the start once more'**
  String get onboardingRedoText;

  /// Product page: button for a product without photo; opens the camera to add one (checked by the AI, then uploaded to Open Food Facts)
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get productPhotoAdd;

  /// Shown once before the first product photo
  ///
  /// In en, this message translates to:
  /// **'Your photo will be public'**
  String get productPhotoTermsTitle;

  /// Terms before the first product photo: where it goes
  ///
  /// In en, this message translates to:
  /// **'The photo goes to Open Food Facts, a free food database. Everyone can see it there, also in other apps (licence CC BY-SA).'**
  String get productPhotoTermsPublic;

  /// Terms before the first product photo: what to photograph
  ///
  /// In en, this message translates to:
  /// **'Only photograph the pack – no people, nothing private in the background.'**
  String get productPhotoTermsPack;

  /// Terms before the first product photo: the AI check
  ///
  /// In en, this message translates to:
  /// **'The AI first checks that it is exactly this product. If not, nothing is uploaded.'**
  String get productPhotoTermsCheck;

  /// Button: accept the terms for product photos
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get productPhotoTermsAccept;

  /// Product photo: heading above the camera buttons
  ///
  /// In en, this message translates to:
  /// **'Front of the pack'**
  String get productPhotoChooseTitle;

  /// Product photo: hint above the camera buttons
  ///
  /// In en, this message translates to:
  /// **'Hold the pack straight and in good light, so brand and variety are easy to read.'**
  String get productPhotoChooseText;

  /// Product photo with the test AI
  ///
  /// In en, this message translates to:
  /// **'Test AI: nothing is uploaded.'**
  String get productPhotoDemoNote;

  /// Product photo: while the AI checks
  ///
  /// In en, this message translates to:
  /// **'The AI is checking that it is the right product …'**
  String get productPhotoChecking;

  /// Product photo: step while checking
  ///
  /// In en, this message translates to:
  /// **'Reading the pack …'**
  String get productPhotoStepRead;

  /// Product photo: step while checking
  ///
  /// In en, this message translates to:
  /// **'Comparing with the product …'**
  String get productPhotoStepCompare;

  /// Product photo: step while checking
  ///
  /// In en, this message translates to:
  /// **'Uploading to Open Food Facts …'**
  String get productPhotoStepUpload;

  /// Product photo: success
  ///
  /// In en, this message translates to:
  /// **'Thanks! Your photo is now on Open Food Facts.'**
  String get productPhotoDoneTitle;

  /// Product photo: success with the test AI
  ///
  /// In en, this message translates to:
  /// **'Test AI: the photo was checked but not uploaded.'**
  String get productPhotoDoneDemo;

  /// Product photo: button that closes the success page
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get productPhotoDone;

  /// Product photo rejected: another product; seen = what the AI read on the pack, product = the product's name
  ///
  /// In en, this message translates to:
  /// **'The photo shows “{seen}”, not “{product}”. Please photograph exactly this product.'**
  String productPhotoWrongProduct(String seen, String product);

  /// Product photo rejected: another product, without what the AI read
  ///
  /// In en, this message translates to:
  /// **'This looks like another product. Please photograph exactly “{product}”.'**
  String productPhotoWrongProductUnknown(String product);

  /// Product photo rejected: no readable pack
  ///
  /// In en, this message translates to:
  /// **'No pack is readable on the photo. Photograph the front straight and in good light.'**
  String get productPhotoNoPackage;

  /// Product photo rejected: a face is visible
  ///
  /// In en, this message translates to:
  /// **'A person is visible on the photo. Please only photograph the pack.'**
  String get productPhotoFace;

  /// Product photo: someone else added one meanwhile
  ///
  /// In en, this message translates to:
  /// **'This product has a photo by now.'**
  String get productPhotoAlreadyThere;

  /// Product photo: barcode unknown at Open Food Facts
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts does not have this product.'**
  String get productPhotoUnknown;

  /// Product photo: leave without a photo
  ///
  /// In en, this message translates to:
  /// **'Back to the product'**
  String get productPhotoBack;

  /// Product page: short label in the small square of a product without photo (a tap adds one)
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get productPhotoAddShort;

  /// About page: says that the pictures of the simple foods are AI-made examples
  ///
  /// In en, this message translates to:
  /// **'The pictures of the simple foods (for example “Bread roll”) are example pictures made with AI, not photos of the real products.'**
  String get aboutFoodPicturesText;

  /// No description provided for @aiProRequired.
  ///
  /// In en, this message translates to:
  /// **'Your free AI actions are used up. Mealtrack AI Pro keeps them going.'**
  String get aiProRequired;

  /// No description provided for @proGetPro.
  ///
  /// In en, this message translates to:
  /// **'Get Mealtrack AI Pro'**
  String get proGetPro;

  /// No description provided for @proTitle.
  ///
  /// In en, this message translates to:
  /// **'Mealtrack AI Pro'**
  String get proTitle;

  /// No description provided for @proTagline.
  ///
  /// In en, this message translates to:
  /// **'Every AI feature, every day.'**
  String get proTagline;

  /// No description provided for @proBenefitPhoto.
  ///
  /// In en, this message translates to:
  /// **'AI photo: snap your meal, see the calories'**
  String get proBenefitPhoto;

  /// No description provided for @proBenefitLabel.
  ///
  /// In en, this message translates to:
  /// **'Let AI read nutrition labels'**
  String get proBenefitLabel;

  /// No description provided for @proBenefitEstimate.
  ///
  /// In en, this message translates to:
  /// **'AI estimates when the search finds nothing'**
  String get proBenefitEstimate;

  /// No description provided for @proBenefitRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipe ideas that fit your day'**
  String get proBenefitRecipes;

  /// No description provided for @proFairUse.
  ///
  /// In en, this message translates to:
  /// **'Fair use: up to {photos} photos, {estimates} estimates and {recipes} recipe requests a day, shared across up to {devices} devices.'**
  String proFairUse(int photos, int estimates, int recipes, int devices);

  /// No description provided for @proPlanYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get proPlanYearly;

  /// No description provided for @proPlanMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get proPlanMonthly;

  /// No description provided for @proPerYear.
  ///
  /// In en, this message translates to:
  /// **'{price} / year'**
  String proPerYear(Object price);

  /// No description provided for @proPerMonth.
  ///
  /// In en, this message translates to:
  /// **'{price} / month'**
  String proPerMonth(Object price);

  /// No description provided for @proTrialBadge.
  ///
  /// In en, this message translates to:
  /// **'7 days free'**
  String get proTrialBadge;

  /// No description provided for @proStartTrial.
  ///
  /// In en, this message translates to:
  /// **'Try 7 days free'**
  String get proStartTrial;

  /// No description provided for @proBuy.
  ///
  /// In en, this message translates to:
  /// **'Get Pro'**
  String get proBuy;

  /// No description provided for @proTrialTerms.
  ///
  /// In en, this message translates to:
  /// **'7 days free, then {price} a year.'**
  String proTrialTerms(Object price);

  /// No description provided for @proRenewal.
  ///
  /// In en, this message translates to:
  /// **'The subscription renews automatically at the same price unless you cancel it at least 24 hours before the end of the period. You can cancel at any time in your iPhone\'s Settings (your name → Subscriptions). Payment is charged to your Apple ID.'**
  String get proRenewal;

  /// No description provided for @proRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchase'**
  String get proRestore;

  /// No description provided for @proRedeemCode.
  ///
  /// In en, this message translates to:
  /// **'Redeem code'**
  String get proRedeemCode;

  /// No description provided for @proTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use (EULA)'**
  String get proTermsLink;

  /// No description provided for @proPrivacyLink.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get proPrivacyLink;

  /// No description provided for @proPending.
  ///
  /// In en, this message translates to:
  /// **'The purchase is still waiting for approval (for example Ask to Buy). Pro unlocks as soon as it is approved.'**
  String get proPending;

  /// No description provided for @proPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'The purchase did not go through. Please try again.'**
  String get proPurchaseFailed;

  /// No description provided for @proActivating.
  ///
  /// In en, this message translates to:
  /// **'Activating Pro …'**
  String get proActivating;

  /// No description provided for @proOfflineAfterPurchase.
  ///
  /// In en, this message translates to:
  /// **'Your purchase reached Apple. Pro unlocks as soon as the app reaches the server again.'**
  String get proOfflineAfterPurchase;

  /// No description provided for @proTooManyDevices.
  ///
  /// In en, this message translates to:
  /// **'Your subscription is already used on {count} other devices. A device frees its place after 30 days without use.'**
  String proTooManyDevices(Object count);

  /// No description provided for @proNothingToRestore.
  ///
  /// In en, this message translates to:
  /// **'We found no active subscription for your Apple ID.'**
  String get proNothingToRestore;

  /// No description provided for @proStoreUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The App Store cannot be reached right now. Please try again later.'**
  String get proStoreUnavailable;

  /// No description provided for @proThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you! Mealtrack AI Pro is now active.'**
  String get proThanks;

  /// No description provided for @proActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Mealtrack AI Pro is active'**
  String get proActiveTitle;

  /// No description provided for @proActiveUntil.
  ///
  /// In en, this message translates to:
  /// **'Current period until {date}'**
  String proActiveUntil(Object date);

  /// No description provided for @proManage.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get proManage;

  /// No description provided for @profileProFree.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Free AI actions used up} =1{1 of {total} free AI actions left} other{{count} of {total} free AI actions left}}'**
  String profileProFree(num count, Object total);

  /// No description provided for @profileProUntil.
  ///
  /// In en, this message translates to:
  /// **'Pro until {date}'**
  String profileProUntil(Object date);

  /// No description provided for @profileProUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unlock every AI feature'**
  String get profileProUnknown;

  /// No description provided for @proOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Please try again in a moment.'**
  String get proOffline;

  /// No description provided for @remindersTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tips for your day'**
  String get remindersTipsTitle;

  /// No description provided for @remindersTipsText.
  ///
  /// In en, this message translates to:
  /// **'When you are close to your daily fat, sugar, salt or calories, and before lunch after a big morning.'**
  String get remindersTipsText;

  /// No description provided for @notificationChannelTips.
  ///
  /// In en, this message translates to:
  /// **'Tips for your day'**
  String get notificationChannelTips;

  /// No description provided for @notificationChannelTipsText.
  ///
  /// In en, this message translates to:
  /// **'Notes on fat, sugar, salt and calories'**
  String get notificationChannelTipsText;

  /// No description provided for @notificationLimitKcalTitle.
  ///
  /// In en, this message translates to:
  /// **'Almost at your calorie goal'**
  String get notificationLimitKcalTitle;

  /// No description provided for @notificationLimitKcalBody.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal left for today.'**
  String notificationLimitKcalBody(Object kcal);

  /// No description provided for @notificationLimitFatTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch your fat'**
  String get notificationLimitFatTitle;

  /// No description provided for @notificationLimitFatLeft.
  ///
  /// In en, this message translates to:
  /// **'{left} g left until your {goal} g of fat today.'**
  String notificationLimitFatLeft(String left, String goal);

  /// No description provided for @notificationLimitFatReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached your goal of {goal} g of fat for today.'**
  String notificationLimitFatReached(Object goal);

  /// No description provided for @notificationLimitSugarsTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch your sugar'**
  String get notificationLimitSugarsTitle;

  /// No description provided for @notificationLimitSugarsLeft.
  ///
  /// In en, this message translates to:
  /// **'{left} g left until the reference of {goal} g of sugar a day.'**
  String notificationLimitSugarsLeft(String left, String goal);

  /// No description provided for @notificationLimitSugarsReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached the reference of {goal} g of sugar for today.'**
  String notificationLimitSugarsReached(Object goal);

  /// No description provided for @notificationLimitSaltTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch your salt'**
  String get notificationLimitSaltTitle;

  /// No description provided for @notificationLimitSaltLeft.
  ///
  /// In en, this message translates to:
  /// **'{left} g left until the reference of {goal} g of salt a day.'**
  String notificationLimitSaltLeft(String left, String goal);

  /// No description provided for @notificationLimitSaltReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached the reference of {goal} g of salt for today.'**
  String notificationLimitSaltReached(Object goal);

  /// No description provided for @notificationBigMorningTitle.
  ///
  /// In en, this message translates to:
  /// **'A hearty start to the day'**
  String get notificationBigMorningTitle;

  /// No description provided for @notificationBigMorningBody.
  ///
  /// In en, this message translates to:
  /// **'{eaten} kcal so far – {left} kcal left for the rest of the day.'**
  String notificationBigMorningBody(String eaten, String left);

  /// No description provided for @notificationBigMorningAllEaten.
  ///
  /// In en, this message translates to:
  /// **'{eaten} kcal so far – that already reaches your daily goal. Light meals suit the rest of today.'**
  String notificationBigMorningAllEaten(Object eaten);

  /// No description provided for @notificationBigMorningWeight.
  ///
  /// In en, this message translates to:
  /// **'You are on your way to {kg} kg 💪'**
  String notificationBigMorningWeight(Object kg);

  /// No description provided for @notificationBigMorningKeepGoing.
  ///
  /// In en, this message translates to:
  /// **'Stick with your goal 💪'**
  String get notificationBigMorningKeepGoing;

  /// No description provided for @startWithoutGoal.
  ///
  /// In en, this message translates to:
  /// **'Start without a goal'**
  String get startWithoutGoal;

  /// No description provided for @diaryOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your diary is ready'**
  String get diaryOnlyTitle;

  /// No description provided for @diaryOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'We need confirmed age, height and weight to calculate a new goal. You can add them in your profile.'**
  String get diaryOnlyBody;

  /// No description provided for @targetClamped.
  ///
  /// In en, this message translates to:
  /// **'The calorie floor limits the selected pace, so we cannot show a target date.'**
  String get targetClamped;

  /// No description provided for @unsafeGoal.
  ///
  /// In en, this message translates to:
  /// **'We cannot set a weight loss goal at this weight. Go back to review your target.'**
  String get unsafeGoal;

  /// No description provided for @macroMismatch.
  ///
  /// In en, this message translates to:
  /// **'These macros provide significantly more energy than your calorie goal. Save anyway?'**
  String get macroMismatch;

  /// No description provided for @recipeBatch.
  ///
  /// In en, this message translates to:
  /// **'One request gives up to three recipes'**
  String get recipeBatch;

  /// No description provided for @recipeRequestsLeft.
  ///
  /// In en, this message translates to:
  /// **'Requests left today · {count}'**
  String recipeRequestsLeft(Object count);

  /// No description provided for @proInactive.
  ///
  /// In en, this message translates to:
  /// **'The store reported a purchase but no active subscription was confirmed. Check again or restore purchases.'**
  String get proInactive;

  /// No description provided for @proCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check purchase again'**
  String get proCheckAgain;

  /// No description provided for @searchBrandsOnline.
  ///
  /// In en, this message translates to:
  /// **'Search brands online at Open Food Facts'**
  String get searchBrandsOnline;

  /// No description provided for @repeatMeal.
  ///
  /// In en, this message translates to:
  /// **'Repeat yesterday’s {meal}'**
  String repeatMeal(Object meal);

  /// No description provided for @backupTitle.
  ///
  /// In en, this message translates to:
  /// **'Diary backup'**
  String get backupTitle;

  /// No description provided for @backupInfo.
  ///
  /// In en, this message translates to:
  /// **'The encrypted file includes meals, foods, weights, daily goal, recipes, water and completed fasts. Settings and active timers are excluded. Store the file and password separately. Recovery requires the password.'**
  String get backupInfo;

  /// No description provided for @backupPassword.
  ///
  /// In en, this message translates to:
  /// **'Password · at least 12 characters'**
  String get backupPassword;

  /// No description provided for @repeatPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat password'**
  String get repeatPassword;

  /// No description provided for @restoreDiary.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreDiary;

  /// No description provided for @exportDiary.
  ///
  /// In en, this message translates to:
  /// **'Back up'**
  String get exportDiary;

  /// No description provided for @openBackup.
  ///
  /// In en, this message translates to:
  /// **'Select and verify file'**
  String get openBackup;

  /// No description provided for @backupPreview.
  ///
  /// In en, this message translates to:
  /// **'{entries} entries, {foods} foods and {weights} weight records. This replaces your entire diary, including your goal and active timers. This cannot be undone.'**
  String backupPreview(Object entries, Object foods, Object weights);

  /// No description provided for @replaceDiary.
  ///
  /// In en, this message translates to:
  /// **'Replace diary'**
  String get replaceDiary;

  /// No description provided for @backupRestored.
  ///
  /// In en, this message translates to:
  /// **'Diary restored.'**
  String get backupRestored;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup saved.'**
  String get backupSaved;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed. Check the password, file and available storage.'**
  String get backupFailed;

  /// No description provided for @healthExplanation.
  ///
  /// In en, this message translates to:
  /// **'When you request a summary, Mealtrack reads today’s steps, active energy and weight from {service}. This optional view never stores or sends the values. Revoke access in system settings.'**
  String healthExplanation(Object service);

  /// No description provided for @healthRead.
  ///
  /// In en, this message translates to:
  /// **'Read today’s data'**
  String get healthRead;

  /// No description provided for @healthUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No data available. Check access and whether today’s measurements exist.'**
  String get healthUnavailable;

  /// No description provided for @healthSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get healthSteps;

  /// No description provided for @healthActive.
  ///
  /// In en, this message translates to:
  /// **'Active energy'**
  String get healthActive;

  /// No description provided for @healthWeight.
  ///
  /// In en, this message translates to:
  /// **'Latest weight today'**
  String get healthWeight;

  /// No description provided for @healthMissing.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get healthMissing;

  /// No description provided for @profileDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get profileDataTitle;

  /// No description provided for @backupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup and restore'**
  String get backupSubtitle;

  /// No description provided for @dayRingLegend.
  ///
  /// In en, this message translates to:
  /// **'Day timeline · Meals by time'**
  String get dayRingLegend;

  /// No description provided for @ageUnitShort.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get ageUnitShort;

  /// No description provided for @photoCheckItem.
  ///
  /// In en, this message translates to:
  /// **'Review item'**
  String get photoCheckItem;

  /// No description provided for @photoConfirmItem.
  ///
  /// In en, this message translates to:
  /// **'Confirm choice'**
  String get photoConfirmItem;

  /// No description provided for @mealHistory.
  ///
  /// In en, this message translates to:
  /// **'Log {meal} again'**
  String mealHistory(Object meal);

  /// No description provided for @copyDay.
  ///
  /// In en, this message translates to:
  /// **'Log for {day}'**
  String copyDay(Object day);

  /// No description provided for @copySource.
  ///
  /// In en, this message translates to:
  /// **'Meal from {date}'**
  String copySource(Object date);

  /// No description provided for @copySourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get copySourceTitle;

  /// No description provided for @copyIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete data'**
  String get copyIncomplete;

  /// No description provided for @copyConflict.
  ///
  /// In en, this message translates to:
  /// **'The meal has changed. Check your entries.'**
  String get copyConflict;

  /// No description provided for @undoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not undo this. Check your diary.'**
  String get undoFailed;

  /// No description provided for @backupMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get backupMismatch;

  /// No description provided for @backupTooShort.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 12 characters.'**
  String get backupTooShort;

  /// No description provided for @backupTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file exceeds 32 MB.'**
  String get backupTooLarge;

  /// No description provided for @backupReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this backup. Check your password and file. Your diary is unchanged.'**
  String get backupReadFailed;

  /// No description provided for @backupWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your backup. Check the destination and free space.'**
  String get backupWriteFailed;

  /// No description provided for @backupRollback.
  ///
  /// In en, this message translates to:
  /// **'Restore failed. Your previous diary is intact.'**
  String get backupRollback;

  /// No description provided for @backupSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Data restored. Some preferences could not be reset. Review your profile.'**
  String get backupSyncFailed;

  /// No description provided for @backupNow.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get backupNow;

  /// No description provided for @backupFromFile.
  ///
  /// In en, this message translates to:
  /// **'In this backup'**
  String get backupFromFile;

  /// No description provided for @backupEntries.
  ///
  /// In en, this message translates to:
  /// **'Diary entries'**
  String get backupEntries;

  /// No description provided for @backupWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight records'**
  String get backupWeight;

  /// No description provided for @backupFoods.
  ///
  /// In en, this message translates to:
  /// **'Foods'**
  String get backupFoods;

  /// No description provided for @backupWater.
  ///
  /// In en, this message translates to:
  /// **'Water log days'**
  String get backupWater;

  /// No description provided for @backupRecipes.
  ///
  /// In en, this message translates to:
  /// **'Saved recipes'**
  String get backupRecipes;

  /// No description provided for @backupFasts.
  ///
  /// In en, this message translates to:
  /// **'Completed fasts'**
  String get backupFasts;

  /// No description provided for @backupPeriod.
  ///
  /// In en, this message translates to:
  /// **'Entries from {first} to {last}'**
  String backupPeriod(Object first, Object last);

  /// No description provided for @backupWarning.
  ///
  /// In en, this message translates to:
  /// **'This backup replaces the entire diary and daily goal. It removes active timers and your target weight. This cannot be undone.'**
  String get backupWarning;

  /// No description provided for @backupEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no diary entries in this backup.'**
  String get backupEmpty;

  /// No description provided for @backupSafety.
  ///
  /// In en, this message translates to:
  /// **'I agree to replace my current diary.'**
  String get backupSafety;

  /// No description provided for @backupBefore.
  ///
  /// In en, this message translates to:
  /// **'Back up current diary first'**
  String get backupBefore;

  /// No description provided for @backupShow.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get backupShow;

  /// No description provided for @backupHide.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get backupHide;

  /// No description provided for @localDraft.
  ///
  /// In en, this message translates to:
  /// **'Local draft · The operator’s address is still missing.'**
  String get localDraft;

  /// No description provided for @legalExternal.
  ///
  /// In en, this message translates to:
  /// **'Open published version'**
  String get legalExternal;

  /// No description provided for @photoConsentAllowAge.
  ///
  /// In en, this message translates to:
  /// **'By choosing “Allow”, you confirm that you are at least 16.'**
  String get photoConsentAllowAge;

  /// No description provided for @photoConsentAgeBlock.
  ///
  /// In en, this message translates to:
  /// **'AI features are for ages 16 and up. You can continue using your diary without AI.'**
  String get photoConsentAgeBlock;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
