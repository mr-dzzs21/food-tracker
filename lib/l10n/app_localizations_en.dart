// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mealtrack AI';

  @override
  String get tabToday => 'Today';

  @override
  String get tabRecipes => 'Recipes';

  @override
  String get tabStats => 'Statistics';

  @override
  String get tabProfile => 'Profile';

  @override
  String get navAddFood => 'Add food';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionSave => 'Save';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionAdd => 'Add';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionClose => 'Close';

  @override
  String get mealBreakfast => 'Breakfast';

  @override
  String get mealLunch => 'Lunch';

  @override
  String get mealDinner => 'Dinner';

  @override
  String get mealSnacks => 'Snacks';

  @override
  String get failureInvalidBarcode =>
      'This barcode looks invalid. Please scan it again.';

  @override
  String get failureNotFound =>
      'We don\'t know this product yet. You can add it yourself.';

  @override
  String get failureNotFood => 'This doesn\'t seem to be a food product.';

  @override
  String get failureIncomplete =>
      'Nutrition values are missing for this product. You can fill them in yourself.';

  @override
  String get failureOffline =>
      'You\'re offline. Your diary still works – product search needs internet.';

  @override
  String get failureTimeout =>
      'Open Food Facts isn\'t responding right now. Try again in a moment.';

  @override
  String get failureRateLimited =>
      'Too many requests in a short time. Wait a minute, then try again.';

  @override
  String get failureServer =>
      'Open Food Facts has a problem right now. Try again later.';

  @override
  String get failureMaintenance =>
      'Open Food Facts is unavailable right now (maintenance or high load). Try again later.';

  @override
  String get errorGeneric => 'Something went wrong.';

  @override
  String get productUnknownName => 'Unknown product';

  @override
  String get mealUnnamed => 'Meal';

  @override
  String mealAddTooltip(String slot, String meal) {
    return 'Add to $meal';
  }

  @override
  String dayTitleToday(String date) {
    return 'Today, $date';
  }

  @override
  String dayTitleYesterday(String date) {
    return 'Yesterday, $date';
  }

  @override
  String dayTitleTomorrow(String date) {
    return 'Tomorrow, $date';
  }

  @override
  String get dayPrevious => 'Previous day';

  @override
  String get dayNext => 'Next day';

  @override
  String get dayPick => 'Choose a day';

  @override
  String get dayJumpToday => 'Today';

  @override
  String get dayTodayBadge => 'Today';

  @override
  String get todayGoalCardTitle => 'Set your daily goal';

  @override
  String get todayGoalCardButton => 'Set goal';

  @override
  String get todayGoalCardDismiss => 'Hide this hint';

  @override
  String get todayRingLeft => 'kcal left';

  @override
  String get todayRingEaten => 'kcal eaten';

  @override
  String get todayRingOver => 'kcal above your goal';

  @override
  String todayRingSemanticsLeft(String left, String goal, String eaten) {
    return '$left kcal left of $goal kcal. Eaten: $eaten kcal.';
  }

  @override
  String todayRingSemanticsOver(String over, String goal, String eaten) {
    return '$over kcal above your goal of $goal kcal. Eaten: $eaten kcal.';
  }

  @override
  String todayRingSemanticsEaten(String eaten, String reference) {
    return '$eaten kcal eaten of a reference intake of $reference kcal. No daily goal set.';
  }

  @override
  String get todayBarEaten => 'eaten';

  @override
  String get todayBarGoal => 'Goal';

  @override
  String get todayBarReference => 'Reference';

  @override
  String get dayRingNow => 'now';

  @override
  String dayRingMeal(String meal, String time) {
    return '$meal at $time';
  }

  @override
  String dayRingMeals(String meals) {
    return 'Your day: $meals';
  }

  @override
  String get dayRingEmpty => 'Your day: no meal yet';

  @override
  String todayRingOfReference(String reference) {
    return 'of $reference kcal (reference)';
  }

  @override
  String get todayReferenceNote =>
      'Without a goal, the ring and bars show the EU reference intakes for adults.';

  @override
  String get todayAllNutrients => 'All nutrients';

  @override
  String get nutrientsTitle => 'Nutrients';

  @override
  String nutrientsTargetGoal(String value) {
    return 'Goal $value';
  }

  @override
  String nutrientsTargetReference(String value) {
    return 'Reference $value';
  }

  @override
  String nutrientsTargetRecommendation(String value) {
    return 'Recommended $value';
  }

  @override
  String nutrientsTopSources(String sources) {
    return 'Most from: $sources';
  }

  @override
  String get nutrientsSugarsPart => 'of which sugars';

  @override
  String get nutrientsSaturatedFatPart => 'of which saturates';

  @override
  String nutrientsMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries without a value',
      one: '1 entry without a value',
    );
    return '$_temp0';
  }

  @override
  String get nutrientsEmpty => 'Nothing logged for this day yet.';

  @override
  String get nutrientsNote =>
      'Reference values: EU reference intakes for adults. Fibre: at least 30 g a day, as recommended by the German Nutrition Society. A general orientation, not a personal goal.';

  @override
  String todayMissingValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Values are missing for $count entries',
      one: 'Values are missing for 1 entry',
    );
    return '$_temp0';
  }

  @override
  String get todayEmptyDay =>
      'Nothing logged yet. Tap + next to a meal to add food.';

  @override
  String todayMacroOfGoal(String eaten, String goal) {
    return '$eaten of $goal g';
  }

  @override
  String todayMacroOfReference(String eaten, String reference) {
    return '$eaten of $reference g (reference)';
  }

  @override
  String todayMacroCompact(String eaten, String goal) {
    return '$eaten/$goal g';
  }

  @override
  String todayMealEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
      zero: 'Nothing yet',
    );
    return '$_temp0';
  }

  @override
  String todayMealTileSemantics(String meal, String entries, String kcal) {
    return '$meal: $entries, $kcal kcal';
  }

  @override
  String get todayMealTileHint => 'Show entries';

  @override
  String get mealSheetEmpty => 'Nothing logged here yet.';

  @override
  String nutrientWithValue(String nutrient, String value) {
    return '$nutrient: $value';
  }

  @override
  String totalAtLeast(String value) {
    return 'at least $value';
  }

  @override
  String totalAtMost(String value) {
    return 'at most $value';
  }

  @override
  String unitGrams(String value) {
    return '$value g';
  }

  @override
  String unitKcal(String value) {
    return '$value kcal';
  }

  @override
  String get diaryEntryDeleted => 'Entry deleted';

  @override
  String get entryAmountLabel => 'Amount';

  @override
  String get entryMealLabel => 'Meal';

  @override
  String get amountInvalid => 'Please enter an amount between 0 and 10,000.';

  @override
  String get nutrientKcal => 'Energy';

  @override
  String get nutrientFat => 'Fat';

  @override
  String get nutrientSaturatedFat => 'Saturates';

  @override
  String get nutrientCarbs => 'Carbohydrate';

  @override
  String get nutrientSugars => 'Sugars';

  @override
  String get nutrientFibre => 'Fibre';

  @override
  String get nutrientProtein => 'Protein';

  @override
  String get nutrientSalt => 'Salt';

  @override
  String get ratingLevelLow => 'low';

  @override
  String get ratingLevelMedium => 'medium';

  @override
  String get ratingLevelHigh => 'high';

  @override
  String get ratingNoData => 'no data';

  @override
  String get ratingTitle => 'Rating';

  @override
  String ratingRowSemantics(String nutrient, String level, String value) {
    return '$nutrient: $level, $value';
  }

  @override
  String get ratingNotRated =>
      'This type of product gets no traffic-light rating (e.g. water, coffee, tea, spices, baby food, alcohol). You can see the nutrition values below.';

  @override
  String get ratingNoCategory =>
      'The product type is unknown, so there is no traffic-light rating.';

  @override
  String get ratingSuspicious =>
      'These values look inconsistent and may be wrong.';

  @override
  String get plusFibreSource => 'source of fibre';

  @override
  String get plusFibreHigh => 'high in fibre';

  @override
  String get plusProteinSource => 'source of protein';

  @override
  String get plusProteinHigh => 'high in protein';

  @override
  String plusPointRow(String label, String value) {
    return '$label · $value';
  }

  @override
  String get productImageCaption =>
      'Photo: Open Food Facts contributors, CC BY-SA';

  @override
  String get foodPictureOpen => 'Enlarge photo';

  @override
  String get productFavouriteAdd => 'Add to favourites';

  @override
  String get productFavouriteRemove => 'Remove from favourites';

  @override
  String get productAmountTitle => 'How much?';

  @override
  String productServingChip(String amount) {
    return '1 serving ($amount)';
  }

  @override
  String foodPortionLabel(String portion, String amount) {
    return '$portion ($amount)';
  }

  @override
  String productLastAmountChip(String amount) {
    return 'Last time: $amount';
  }

  @override
  String productDay(String day) {
    return 'Day: $day';
  }

  @override
  String productAdded(String slot, String meal) {
    return 'Added to $meal';
  }

  @override
  String productAddToMeal(
    String amount,
    String slot,
    String meal,
    String kcal,
  ) {
    return 'Add $amount to $meal · $kcal';
  }

  @override
  String get productNutritionTitle => 'Nutrition facts';

  @override
  String get productPer100g => 'per 100 g';

  @override
  String get productPer100ml => 'per 100 ml';

  @override
  String productPerServing(String amount) {
    return 'per serving ($amount)';
  }

  @override
  String get productAttribution => 'Data: Open Food Facts (ODbL)';

  @override
  String get blsAttribution =>
      'Data: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0)';

  @override
  String get blsOpenWebsite => 'Open blsdb.de';

  @override
  String get productAverageChip => 'Average values';

  @override
  String get productCreateOwn => 'Add it yourself';

  @override
  String get productCompleteValues => 'Complete the values';

  @override
  String get productGone => 'This food no longer exists.';

  @override
  String get disclaimerShort =>
      'Data from Open Food Facts. Values can be wrong. The rating is for guidance only and is not medical advice.';

  @override
  String get searchSubmit => 'Search';

  @override
  String get scannerTitle => 'Scan barcode';

  @override
  String get scannerHint => 'Point the camera at a barcode.';

  @override
  String get scannerPreviewLabel => 'Camera for scanning barcodes';

  @override
  String get scannerTorchOn => 'Turn on the light';

  @override
  String get scannerTorchOff => 'Turn off the light';

  @override
  String get scannerPermissionTitle => 'No access to the camera';

  @override
  String get scannerPermissionText =>
      'To scan, allow camera access in your device settings (Settings › Mealtrack AI › Camera). Until then you can use the search.';

  @override
  String get scannerUnsupported => 'There is no camera here. Use the search.';

  @override
  String get scannerError =>
      'The camera could not start. Try again or use the search.';

  @override
  String get searchLocalTitle => 'On your device';

  @override
  String get searchFoodsTitle => 'Foods';

  @override
  String get searchFoodsAttribution =>
      'Average values: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0), USDA FoodData Central (public domain) and Open Food Facts (ODbL)';

  @override
  String get searchMoreFoods => 'More foods (BLS)';

  @override
  String get searchFewerFoods => 'Hide more foods';

  @override
  String get searchOnlineTitle => 'Brand products (Germany)';

  @override
  String get searchNoOnlineResults => 'No results at Open Food Facts.';

  @override
  String get searchNoResultsHint =>
      'Check the spelling or add the food yourself.';

  @override
  String get searchLoadMore => 'Load more';

  @override
  String searchShowWithoutKcal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count products without calories',
      one: 'Show 1 product without calories',
    );
    return '$_temp0';
  }

  @override
  String get searchHideWithoutKcal => 'Hide products without calories';

  @override
  String foodKcalPer100g(String kcal) {
    return '$kcal kcal per 100 g';
  }

  @override
  String foodKcalPer100ml(String kcal) {
    return '$kcal kcal per 100 ml';
  }

  @override
  String get foodKcalUnknown => 'Calories unknown';

  @override
  String get addFoodSearchHint => 'Search foods';

  @override
  String get addFoodChooseMeal => 'Choose meal';

  @override
  String get addFoodPhotoTitle => 'Take a photo';

  @override
  String get addFoodPhotoHint => 'AI counts the calories on your plate';

  @override
  String get addFoodScanTitle => 'Scan a barcode';

  @override
  String get addFoodScanHint => 'Packaged food';

  @override
  String get addFoodManualTitle => 'Enter manually';

  @override
  String get addFoodManualHint => 'Name and nutrition values';

  @override
  String get addFoodLabelTitle => 'Photo of the label';

  @override
  String get addFoodLabelHint => 'Nutrition table on the pack';

  @override
  String get addFoodSegmentRecent => 'Recent';

  @override
  String get addFoodSegmentFavourites => 'Favourites';

  @override
  String get addFoodSegmentOwn => 'My foods';

  @override
  String get addFoodRecentEmpty =>
      'Nothing here yet. Foods you add to your diary appear here.';

  @override
  String get addFoodFavouritesEmpty =>
      'No favourites yet. Tap the star on a product page.';

  @override
  String get addFoodOwnEmpty =>
      'No own foods yet. Create one with “Enter manually”.';

  @override
  String get foodFormNewTitle => 'New food';

  @override
  String get foodFormEditTitle => 'Edit food';

  @override
  String foodFormRequired(String label) {
    return '$label *';
  }

  @override
  String get foodFormRequiredHint => '* required';

  @override
  String get foodFormFromLabel =>
      'Read from the label by the AI. Compare the values with the pack before you save.';

  @override
  String get foodFormName => 'Name';

  @override
  String get foodFormBrand => 'Brand (optional)';

  @override
  String get foodFormBarcode => 'Barcode';

  @override
  String get foodFormIsLiquid => 'Drink (values per 100 ml)';

  @override
  String get foodFormNutrientsPer100g => 'Nutrition per 100 g';

  @override
  String get foodFormNutrientsPer100ml => 'Nutrition per 100 ml';

  @override
  String get foodFormPortionTitle => 'Portion (optional)';

  @override
  String get foodFormPortionSize => 'Size of one portion';

  @override
  String get foodFormPortionLabel => 'Portion name';

  @override
  String get foodFormPortionLabelHint => 'e.g. 1 slice';

  @override
  String get foodFormNameMissing => 'Please enter a name.';

  @override
  String get foodFormKcalMissing => 'Please enter the calories.';

  @override
  String get foodFormNotANumber => 'Please enter a number.';

  @override
  String foodFormOutOfRange(String max) {
    return 'Allowed: 0 to $max';
  }

  @override
  String get foodFormSaturatesAboveFat => 'Can\'t be more than fat.';

  @override
  String get foodFormSugarsAboveCarbs => 'Can\'t be more than carbohydrate.';

  @override
  String get foodFormPortionSizeMissing =>
      'Please also enter the size of one portion.';

  @override
  String foodFormDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get foodFormDeleteText => 'Entries in your diary are kept.';

  @override
  String foodFormDeleted(String name) {
    return '“$name” deleted';
  }

  @override
  String get linkOpenFailed => 'The link could not be opened.';

  @override
  String get disclaimerGoals =>
      'These are estimates for healthy adults. If you are ill, pregnant, breastfeeding or unsure, talk to a doctor or a registered dietitian.';

  @override
  String get helpEdTitle => 'Help with eating disorders';

  @override
  String get helpEdText =>
      'If food or weight is weighing heavily on you, talk to someone you trust or a doctor. In Germany, the eating disorder helpline of the BIÖG (Federal Institute for Public Health) gives anonymous advice in German:';

  @override
  String helpEdCall(String number) {
    return 'Call $number';
  }

  @override
  String get helpEdHours =>
      'Mon–Thu 10 am–10 pm, Fri–Sun 10 am–6 pm (German time)';

  @override
  String helpEdWebsite(String address) {
    return 'Website: $address';
  }

  @override
  String get goalTitle => 'Daily goal';

  @override
  String get goalModeCalculate => 'Calculate';

  @override
  String get goalModeManual => 'Enter myself';

  @override
  String get goalSexLabel => 'Sex';

  @override
  String get goalSexMale => 'male';

  @override
  String get goalSexFemale => 'female';

  @override
  String get goalSexUnspecified => 'not specified';

  @override
  String get goalAgeLabel => 'Age';

  @override
  String get goalAgeSuffix => 'years';

  @override
  String get goalHeightLabel => 'Height';

  @override
  String get goalWeightLabel => 'Weight';

  @override
  String get goalAgeInvalid => 'Please enter an age from 1 to 120 years.';

  @override
  String get goalHeightInvalid => 'Please enter a height from 100 to 250 cm.';

  @override
  String get goalWeightInvalid => 'Please enter a weight from 30 to 300 kg.';

  @override
  String get goalActivityLabel => 'How active are you?';

  @override
  String get goalActivityLow => 'Not very active';

  @override
  String get goalActivityLowText =>
      'Mostly sitting, little exercise in your free time';

  @override
  String get goalActivityLight => 'Somewhat active';

  @override
  String get goalActivityLightText =>
      'Sitting, but regularly walking or cycling, or sport 1–2 times a week';

  @override
  String get goalActivityActive => 'Active';

  @override
  String get goalActivityActiveText =>
      'A lot of standing or walking at work, or sport 3–5 times a week';

  @override
  String get goalActivityVeryActive => 'Very active';

  @override
  String get goalActivityVeryActiveText =>
      'Hard physical work or a lot of sport';

  @override
  String get goalTypeLabel => 'Your goal';

  @override
  String get goalTypeMaintain => 'Keep my weight';

  @override
  String get goalTypeLoseSlow => 'Lose slowly\n(0.25 kg/week)';

  @override
  String get goalTypeLose => 'Lose weight\n(0.5 kg/week)';

  @override
  String get goalTypeGainSlow => 'Gain slowly\n(0.25 kg/week)';

  @override
  String get goalTargetWeightLabel => 'Target weight (optional)';

  @override
  String goalTargetEta(String kg, int weeks, String when) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks weeks',
      one: '1 week',
    );
    return '$kg to go – at this pace about $_temp0, so until around $when.';
  }

  @override
  String goalEtaEarly(String month) {
    return 'early $month';
  }

  @override
  String goalEtaMid(String month) {
    return 'mid-$month';
  }

  @override
  String goalEtaLate(String month) {
    return 'late $month';
  }

  @override
  String goalTargetNeedsLose(String target) {
    return 'To reach $target, pick a pace for losing weight above.';
  }

  @override
  String goalTargetNeedsGain(String target) {
    return 'To reach $target, pick “Gain slowly” above.';
  }

  @override
  String get goalTargetLowTitle => 'This target is very low';

  @override
  String goalTargetLowText(
    String height,
    String target,
    String bmi,
    String min,
  ) {
    return 'At $height, $target would be a BMI of $bmi. A healthy BMI starts at 18.5 – at your height from about $min.';
  }

  @override
  String get goalUnderweightTitle => 'Losing weight is not recommended for you';

  @override
  String goalUnderweightText(String height, String weight, String bmi) {
    return 'At $height and $weight your BMI is $bmi – already below 18.5, the healthy range.';
  }

  @override
  String get goalMuscleLabelLose => 'Keep your muscles while losing weight?';

  @override
  String get goalMuscleLabelMaintain => 'Keep your muscles?';

  @override
  String get goalMuscleLabelGain => 'Build muscle?';

  @override
  String get goalMuscleTrain => 'Yes, with strength training';

  @override
  String get goalMuscleTrainText =>
      'Training with weights or your body weight, twice a week or more. This gets the most protein.';

  @override
  String get goalMuscleKeep => 'Yes, without strength training';

  @override
  String get goalMuscleKeepText =>
      'A bit more protein helps your body spare muscle.';

  @override
  String get goalMuscleStandard => 'Not that important';

  @override
  String get goalMuscleStandardText =>
      'Protein by the general guideline of the DGE.';

  @override
  String goalProteinWhy(String perKg) {
    return '$perKg g per kg of body weight';
  }

  @override
  String goalProteinWhyCapped(String perKg, String kg) {
    return '$perKg g per kg, based on $kg (normal weight)';
  }

  @override
  String get goalFatWhy => '30 % of your calories';

  @override
  String get goalCarbsWhy => 'The rest of your calories';

  @override
  String get goalMuscleTipKeep =>
      'Tip: with strength training (twice a week) you keep even more muscle.';

  @override
  String get goalMuscleTipSlow =>
      'Tip: losing slowly (0.25 kg a week) spares your muscles even more.';

  @override
  String get goalResultTitle => 'Your result';

  @override
  String get goalResultMissing =>
      'Fill in age, height and weight to see your result here.';

  @override
  String get goalResultBmr => 'Basal metabolic rate';

  @override
  String get goalResultTotal => 'Total need';

  @override
  String get goalResultGoal => 'Daily goal';

  @override
  String goalApprox(String kcal) {
    return 'approx. $kcal kcal';
  }

  @override
  String get goalEstimateNote =>
      'These are estimates. Your body adapts over time, so your weight usually changes more slowly than calculated.';

  @override
  String goalFloorNote(String kcal) {
    return 'We do not suggest less than $kcal kcal per day.';
  }

  @override
  String get goalMinorTitle => 'Note for under-18s';

  @override
  String get goalMinorText =>
      'The formula was developed for adults. While you are still growing, you often need more energy. If you have questions, talk to your paediatrician or family doctor.';

  @override
  String get goalApply => 'Use this goal';

  @override
  String get goalSaved => 'Your daily goal has been saved.';

  @override
  String get goalManualKcal => 'Calories per day';

  @override
  String goalManualKcalInvalid(String max) {
    return 'Please enter a value from 1 to $max kcal.';
  }

  @override
  String get goalManualMacrosTitle => 'Macronutrients (optional)';

  @override
  String get goalManualMacrosHint =>
      'Empty fields are filled with defaults: 15 % protein, 30 % fat and the rest carbohydrates.';

  @override
  String goalMacroInvalid(String max) {
    return 'Please enter a value from 0 to $max g.';
  }

  @override
  String goalBelowFloorTitle(String kcal) {
    return 'Less than $kcal kcal?';
  }

  @override
  String goalBelowFloorText(String kcal) {
    return 'Your goal is below $kcal kcal per day. Eating this little for a longer time is best done with medical support. Do you want to save it anyway?';
  }

  @override
  String get goalBelowFloorChange => 'Change';

  @override
  String get goalBelowFloorSave => 'Save anyway';

  @override
  String get profileSettingsTitle => 'Settings';

  @override
  String get profileInfoTitle => 'Help & info';

  @override
  String get profileGoalTitle => 'Your daily goal';

  @override
  String get profileGoalNone => 'No goal yet';

  @override
  String get profileGoalNoneText =>
      'With a goal, the ring on “Today” shows how much is left.';

  @override
  String get profileGoalSet => 'Set a goal';

  @override
  String get profileGoalChange => 'Change goal';

  @override
  String profileGoalKcal(String kcal) {
    return '$kcal kcal per day';
  }

  @override
  String get profileTheme => 'Appearance';

  @override
  String get profileLanguage => 'Language';

  @override
  String get settingSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get profileAbout => 'About the app & licences';

  @override
  String get profileDeleteAll => 'Delete all data';

  @override
  String get profileDeleteAllTitle => 'Delete all data?';

  @override
  String get profileDeleteAllText =>
      'All local entries and settings will be deleted permanently. Exported backups and your store subscription are unaffected.';

  @override
  String get profileDeleteAllConfirm => 'Delete everything';

  @override
  String get profileDeleteAllDone => 'All data has been deleted.';

  @override
  String get mealsTitle => 'Meals';

  @override
  String get waterTitle => 'Water';

  @override
  String waterAmountOfGoal(String amount, String goal) {
    return '$amount / $goal L';
  }

  @override
  String waterSemantics(String amount, String goal) {
    return 'Water: $amount of $goal litres';
  }

  @override
  String waterAdd(String ml) {
    return '$ml ml';
  }

  @override
  String waterRemove(String ml) {
    return '$ml ml less';
  }

  @override
  String get waterGoalReached => 'Daily goal reached';

  @override
  String get waterSettingsTitle => 'Water settings';

  @override
  String get waterGoalLabel => 'Daily goal';

  @override
  String get waterGoalHint =>
      'About 1.5 to 2 litres a day is a common guide, more in the heat or with sport. Coffee, tea and juice spritzers count too.';

  @override
  String get waterGlassLabel => 'One glass';

  @override
  String waterLitres(String amount) {
    return '$amount L';
  }

  @override
  String waterMl(String ml) {
    return '$ml ml';
  }

  @override
  String get mealsSubtitle => 'Rename, hide, reorder';

  @override
  String get mealsHint =>
      'Drag the handle to change the order. The time decides which meal is suggested when you add food.';

  @override
  String mealsStartTime(String time) {
    return 'from $time';
  }

  @override
  String get mealsNoStartTime => 'no time';

  @override
  String get mealsHidden => 'hidden';

  @override
  String mealsShow(String meal) {
    return 'Show $meal';
  }

  @override
  String mealsMove(String meal) {
    return 'Move $meal';
  }

  @override
  String get mealsAdd => 'Add meal';

  @override
  String get mealsEditTitle => 'Edit meal';

  @override
  String get mealsNewTitle => 'New meal';

  @override
  String get mealsNameLabel => 'Name';

  @override
  String mealsNameDefaultHint(String name) {
    return 'Leave empty for “$name”';
  }

  @override
  String get mealsNameMissing => 'Please enter a name.';

  @override
  String get mealsStartTimeLabel => 'Suggested from';

  @override
  String get mealsPickTime => 'Choose time';

  @override
  String get mealsClearTime => 'No time';

  @override
  String get mealsLastVisible => 'At least one meal must stay visible.';

  @override
  String mealsDeleteTitle(String meal) {
    return 'Delete “$meal”?';
  }

  @override
  String get mealsDeleteText =>
      'This meal has no diary entries and will be removed.';

  @override
  String mealsDeleted(String meal) {
    return '“$meal” deleted';
  }

  @override
  String get mealsInUseTitle => 'This meal is in use';

  @override
  String mealsInUseText(String meal) {
    return 'Your diary has entries in “$meal”. So that past days stay complete, it cannot be deleted – but you can hide it.';
  }

  @override
  String get mealsInUseHide => 'Hide';

  @override
  String get myFoodsTitle => 'My foods';

  @override
  String get myFoodsEmpty => 'No own foods yet';

  @override
  String get myFoodsEmptyText =>
      'Create foods that Open Food Facts does not know – for example something you cooked yourself.';

  @override
  String get myFoodsCreate => 'Create own food';

  @override
  String myFoodsMore(String name) {
    return 'More for $name';
  }

  @override
  String get aboutTitle => 'About the app';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutLegalTitle => 'Privacy & legal notice';

  @override
  String get aboutPrivacyPolicy => 'Privacy policy';

  @override
  String get aboutLegalNotice => 'Legal notice (Impressum)';

  @override
  String get aboutOpenSource => 'Open source (MIT)';

  @override
  String get aboutOpenSourceText =>
      'The source code is public. You may read it, improve it and share it.';

  @override
  String get aboutSourceCode => 'Source code on GitHub';

  @override
  String get aboutDataSourceTitle => 'Data sources';

  @override
  String get aboutDataSourceText =>
      'Product data comes from Open Food Facts (openfoodfacts.org) and is available under the Open Database License (ODbL); individual contents under the Database Contents License (DbCL), product photos under Creative Commons BY-SA. The data is maintained by volunteers and may be incomplete or wrong – when in doubt, check the package.';

  @override
  String get aboutOpenOff => 'Open openfoodfacts.org';

  @override
  String get aboutBlsText =>
      'Most foods with average values come from the Bundeslebensmittelschlüssel (BLS), the German nutrient database of the Max Rubner-Institut. Source: Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0 — Deutsche Nährstoffdatenbank. Karlsruhe. DOI: 10.25826/Data20251217-134202-0. Licence: CC BY 4.0. For the app, selected nutrients were taken over, rounded and converted into a different file format; common foods got short names and typical portions for the search. Dishes the BLS does not have (for example menemen or a cheese sandwich) are calculated from the BLS values of the ingredients of a typical recipe.';

  @override
  String get aboutBlsLicence => 'Licence CC BY 4.0';

  @override
  String get aboutUsdaText =>
      'Many international dishes (for example ramen, pad thai or tacos) come from FoodData Central of the U.S. Department of Agriculture (USDA, FNDDS 2021–2023 database, public domain). The app uses their values per 100 g, counts carbohydrates without fibre as on EU labels and converts sodium to salt.';

  @override
  String get aboutOffAveragesText =>
      'For some simple foods that the BLS does not contain (for example “Skyr Vanille”), the app shows typical values: the median of many products sold in Germany from Open Food Facts. These values are also available under the Open Database License (ODbL).';

  @override
  String get aboutNotesTitle => 'Good to know';

  @override
  String get aboutPrivacyTitle => 'Privacy';

  @override
  String get aboutPrivacyText =>
      'Your diary stays on your device. Online searches and barcodes go to Open Food Facts. With your consent AI tools send selected data to Cloudflare and Anthropic. Subscription checks are separate.';

  @override
  String get aboutLicenses => 'Open-source licences';

  @override
  String get statsThisWeek => 'This week';

  @override
  String statsWeekTitle(String week, String range) {
    return 'Week $week · $range';
  }

  @override
  String statsWeekTitleWithYear(String week, String year, String range) {
    return 'Week $week/$year · $range';
  }

  @override
  String statsRangeSameMonth(String first, String last, String month) {
    return '$month $first–$last';
  }

  @override
  String statsRangeTwoMonths(String first, String last) {
    return '$first – $last';
  }

  @override
  String get statsChartTitle => 'Calories per day';

  @override
  String statsGoalLine(String goal) {
    return 'Line: your daily goal ($goal kcal)';
  }

  @override
  String statsDayKcal(String day, String kcal) {
    return '$day $kcal kcal';
  }

  @override
  String statsDayNoEntries(String day) {
    return '$day no entries';
  }

  @override
  String statsDayKcalUnknown(String day) {
    return '$day kcal unknown';
  }

  @override
  String get statsAverageKcalTitle => 'Ø kcal per day';

  @override
  String statsAverageKcalSemantics(String value) {
    return 'Average: $value kcal per day';
  }

  @override
  String get statsDaysLoggedTitle => 'Days with entries';

  @override
  String get statsAverageMacrosTitle => 'Ø per day';

  @override
  String statsAverageMacroSemantics(String nutrient, String value) {
    return 'Average $nutrient: $value per day';
  }

  @override
  String get statsAverageNote => 'Averages only count the days with entries.';

  @override
  String get statsRangeWeek => 'Week';

  @override
  String get statsRangeMonth => 'Month';

  @override
  String get statsRangeQuarter => '3 months';

  @override
  String get statsThisMonth => 'This month';

  @override
  String get statsLastQuarter => 'Last 3 months';

  @override
  String get statsPreviousPeriod => 'Earlier';

  @override
  String get statsNextPeriod => 'Later';

  @override
  String get statsOnTrackTitle => 'Are you on track?';

  @override
  String statsAveragePerDay(String kcal) {
    return 'Ø $kcal kcal a day';
  }

  @override
  String statsBelowGoal(String kcal) {
    return '$kcal kcal below your goal';
  }

  @override
  String statsAboveGoal(String kcal) {
    return '$kcal kcal above your goal';
  }

  @override
  String get statsAtGoal => 'Right at your goal';

  @override
  String statsNoGoal(String kcal) {
    return 'Reference $kcal kcal. With a goal of your own you see here whether you are on track.';
  }

  @override
  String get statsSetGoal => 'Set a goal';

  @override
  String statsWeightLess(String kg) {
    return '≈ $kg kg less (estimate)';
  }

  @override
  String statsWeightMore(String kg) {
    return '≈ $kg kg more (estimate)';
  }

  @override
  String get statsWeightSame => 'Weight about the same (estimate)';

  @override
  String get statsEstimateNote =>
      'Estimate: 7,700 kcal ≈ 1 kg body weight, days with entries only.';

  @override
  String get statsHealthTitle => 'How healthy do you eat?';

  @override
  String get statsHealthAllGood => 'Everything in the green – keep it up!';

  @override
  String statsHealthSummary(String good, String total) {
    return '$good of $total points in the green';
  }

  @override
  String get statsHealthTopicSugars => 'Sugars';

  @override
  String get statsHealthTopicSalt => 'Salt';

  @override
  String get statsHealthTopicSaturatedFat => 'Saturated fat';

  @override
  String get statsHealthTopicFibre => 'Fibre';

  @override
  String get statsHealthTopicProtein => 'Protein';

  @override
  String get statsHealthTopicMeals => 'Regular meals';

  @override
  String get statsHealthGood => 'good';

  @override
  String get statsHealthABitHigh => 'a bit high';

  @override
  String get statsHealthHigh => 'high';

  @override
  String get statsHealthABitLow => 'a bit low';

  @override
  String get statsHealthLow => 'low';

  @override
  String get statsHealthUnknown => 'unknown';

  @override
  String statsAverageValue(String value) {
    return 'Ø $value';
  }

  @override
  String statsMealsPerDay(String value) {
    return 'Ø $value a day';
  }

  @override
  String statsMealsTarget(String count) {
    return 'Reference $count meals';
  }

  @override
  String get statsTipSugars =>
      'Tip: sweet drinks and sweets are often the biggest sources of sugar.';

  @override
  String get statsTipSalt =>
      'Tip: bread, cold cuts, cheese and ready meals bring the most salt.';

  @override
  String get statsTipSaturatedFat =>
      'Tip: swap butter, cold cuts, cheese and pastries for plant oil, nuts or fish more often.';

  @override
  String get statsTipFibre =>
      'Tip: whole grains, pulses, vegetables and fruit bring fibre.';

  @override
  String get statsTipProtein =>
      'Tip: quark, skyr, eggs, pulses, fish or lean meat bring protein.';

  @override
  String get statsTipMeals => 'Tip: regular meals help against cravings.';

  @override
  String statsTipTopSource(String nutrient, String food) {
    return 'Most $nutrient: $food';
  }

  @override
  String get statsHealthNote =>
      'A rough orientation for adults based on EU reference intakes and German Nutrition Society advice, not a medical assessment.';

  @override
  String get statsChartTitleWeeks => 'Ø calories a day, per week';

  @override
  String get statsTapDayHint => 'Tap a day for all its nutrients.';

  @override
  String get statsTapWeekHint => 'Tap a week to open it.';

  @override
  String statsWeekBar(String week, String kcal) {
    return 'Week $week: Ø $kcal kcal';
  }

  @override
  String statsWeekBarEmpty(String week) {
    return 'Week $week: no entries';
  }

  @override
  String get statsMealsTitle => 'When you eat your calories';

  @override
  String statsPercent(String value) {
    return '$value%';
  }

  @override
  String get statsTopFoodsTitle => 'Your top 5';

  @override
  String get statsTopFrequent => 'Most often';

  @override
  String get statsTopKcal => 'Most calories';

  @override
  String statsTimes(String count) {
    return '$count×';
  }

  @override
  String get statsStreakTitle => 'Streak';

  @override
  String statsDaysLoggedOf(String count, String total) {
    return '$count of $total';
  }

  @override
  String get weightTitle => 'Weight';

  @override
  String get weightAdd => 'Log weight';

  @override
  String get weightAddTitle => 'Log your weight';

  @override
  String get weightToday => 'Your weight today';

  @override
  String get weightUnit => 'kg';

  @override
  String weightKg(String value) {
    return '$value kg';
  }

  @override
  String get weightInvalid => 'Please enter a weight between 20 and 400 kg.';

  @override
  String get weightSaved => 'Weight saved';

  @override
  String get weightLatest => 'Latest entries';

  @override
  String weightDelete(String day) {
    return 'Delete the entry of $day';
  }

  @override
  String get weightEmpty => 'Log your weight to see how it changes here.';

  @override
  String weightLatestOn(String date) {
    return 'last on $date';
  }

  @override
  String weightChangeSince(String change, String date) {
    return '$change kg since $date';
  }

  @override
  String weightToTarget(String diff, String target) {
    return '$diff kg to go to your target ($target kg)';
  }

  @override
  String weightTargetReached(String kg) {
    return 'Target weight $kg kg reached';
  }

  @override
  String get weightNoneInPeriod => 'No weight logged in this period.';

  @override
  String weightChartSemantics(String values) {
    return 'Weight: $values';
  }

  @override
  String get weightTargetTitle => 'Target weight';

  @override
  String get weightTargetText =>
      'Optional: your target shows as a line in the weight chart on \"Statistics\".';

  @override
  String get weightTargetRemove => 'Remove target weight';

  @override
  String get profileTargetWeightNone => 'Not set';

  @override
  String statsWeightReal(String change, String kg) {
    return 'Weight $change kg (now $kg kg)';
  }

  @override
  String get streakNone => 'Log something today to start a streak.';

  @override
  String get streakNewStarted => 'New streak started – keep going!';

  @override
  String get streakTodayDone => 'Logged today – great!';

  @override
  String get streakKeepGoing =>
      'Log something today to keep your streak going.';

  @override
  String streakWeekSemantics(String count) {
    return 'Logged on $count of the last 7 days';
  }

  @override
  String get streakNote =>
      'The streak counts the days in a row you log something – not how much or little you eat.';

  @override
  String get statsEmptyTitle => 'No entries in this period';

  @override
  String get statsEmptyText =>
      'As soon as you log something, your statistics show up here.';

  @override
  String get photoTitle => 'AI photo';

  @override
  String get photoChooseTitle => 'Take a photo of your meal';

  @override
  String get photoChooseText =>
      'The AI suggests what\'s on the plate and how much. You check everything before anything is logged.';

  @override
  String get photoSentNote =>
      'Only the photo is sent – downscaled and without location data.';

  @override
  String get photoTakePhoto => 'Take photo';

  @override
  String get photoPickPhoto => 'Choose photo';

  @override
  String photoTarget(String meal, String day) {
    return 'For: $meal · $day';
  }

  @override
  String get photoDemoBadge => 'Test AI';

  @override
  String get photoDemoNote =>
      'Test AI: nothing is sent. It does not look at your photo and always shows the same example.';

  @override
  String get labelTitle => 'Read a label';

  @override
  String get labelChooseTitle => 'Take a photo of the nutrition table';

  @override
  String get labelChooseText =>
      'The AI reads the values and fills in the form for you. You check everything before you save.';

  @override
  String get labelDemoNote =>
      'Test AI: nothing is sent. It does not look at your photo and always reads the same example label.';

  @override
  String get labelReading => 'The AI is reading the label …';

  @override
  String get labelFailureNoTable =>
      'We found no nutrition table on this photo. Take it straight on and sharp, with the whole table.';

  @override
  String get labelEnterManually => 'Enter it yourself';

  @override
  String get labelUnavailableTitle =>
      'Photo of the label is not in this version yet.';

  @override
  String get recipesLeftTitle => 'Still open today';

  @override
  String recipesLeftValues(String kcal, String protein) {
    return '$kcal kcal · $protein g protein';
  }

  @override
  String recipesLeftKcalOnly(String kcal) {
    return '$kcal kcal';
  }

  @override
  String get recipesGoalReached =>
      'You have reached today\'s calorie goal. The recipes are still proper meals.';

  @override
  String get recipesReferenceNote =>
      'Based on the reference intake (2,000 kcal) until you set your own goal.';

  @override
  String get recipesMealLabel => 'For';

  @override
  String recipesTarget(String kcal, String protein) {
    return 'A recipe with about $kcal kcal and at least $protein g protein.';
  }

  @override
  String recipesTargetKcalOnly(String kcal) {
    return 'A recipe with about $kcal kcal.';
  }

  @override
  String get recipesWishesLabel => 'Wishes';

  @override
  String get recipesWishVegetarian => 'Vegetarian';

  @override
  String get recipesWishQuick => 'Quick';

  @override
  String get recipesWishHighProtein => 'High protein';

  @override
  String get recipesNoteLabel => 'What do you have at home? (optional)';

  @override
  String get recipesNoteHint => 'e.g. rice, eggs, peppers';

  @override
  String get recipesSuggest => 'Suggest 3 recipes';

  @override
  String get recipesSuggestAgain => 'Suggest 3 new recipes';

  @override
  String recipesRemaining(String count, String limit) {
    return '$count of $limit requests left today';
  }

  @override
  String recipesPerDay(String limit) {
    return '$limit requests per day';
  }

  @override
  String get recipesPrivacy =>
      'For the suggestions, your goal, the open values, the meal and your wishes go to the AI server. Our server stores none of it.';

  @override
  String get recipesLoading => 'The AI is coming up with recipes …';

  @override
  String get recipesLoadingHint => 'This takes up to a minute.';

  @override
  String get recipesIdeasTitle => 'Suggestions';

  @override
  String get recipesSavedTitle => 'Saved';

  @override
  String get recipesSavedEmpty =>
      'No saved recipes yet. Open a suggestion and tap “Save”.';

  @override
  String get recipesErrorOffline =>
      'You are offline. Check your connection and try again.';

  @override
  String get recipesErrorServer =>
      'That did not work just now. Please try again in a moment.';

  @override
  String recipesErrorDailyLimit(String limit) {
    return 'All $limit requests for today are used up. More tomorrow – your saved recipes always open.';
  }

  @override
  String get recipesErrorNetworkLimit =>
      'All requests from this network are used up for today. Try again tomorrow or on another Wi-Fi.';

  @override
  String get recipesErrorBudget =>
      'The AI is taking a break. Please try again later.';

  @override
  String get recipesErrorNotPossible =>
      'The AI could not find recipes for this. Change your wishes or the text.';

  @override
  String get recipesUnavailableTitle =>
      'Recipes are not available in this version yet.';

  @override
  String get recipesNoMeal =>
      'All meals are hidden. Show at least one under Profile → Meals.';

  @override
  String get recipesDemoNote =>
      'Test AI: the recipes are fixed examples, not made for your day.';

  @override
  String recipeMinutes(String minutes) {
    return '$minutes min';
  }

  @override
  String recipeProtein(String value) {
    return '$value g protein';
  }

  @override
  String recipePortion(String grams) {
    return '1 serving · $grams g';
  }

  @override
  String get recipePortionLabel => '1 serving';

  @override
  String get recipeEstimateNote =>
      'The AI estimated the nutrients from the ingredients.';

  @override
  String get recipeIngredientsTitle => 'Ingredients';

  @override
  String get recipeStepsTitle => 'Method';

  @override
  String get recipeCooked => 'Cooked – log it';

  @override
  String get recipeSave => 'Save';

  @override
  String get recipeSaved => 'Saved';

  @override
  String get recipeUnsaved => 'Removed from saved';

  @override
  String get recipeGone => 'This recipe is gone.';

  @override
  String get photoThumbnail => 'Your photo';

  @override
  String get photoAnalysing => 'The AI is looking at your photo …';

  @override
  String get photoScanFoods => 'Finding the foods …';

  @override
  String get photoScanAmounts => 'Estimating amounts …';

  @override
  String get photoScanNutrients => 'Working out the nutrients …';

  @override
  String get photoUnavailableTitle =>
      'AI photo isn\'t available in this version yet.';

  @override
  String get photoUnavailableText =>
      'Search for your food in the list or scan the barcode.';

  @override
  String get photoFailureOffline =>
      'You\'re offline. AI photo needs the internet.';

  @override
  String get photoFailureTimeout =>
      'The analysis took too long. Try again in a moment.';

  @override
  String photoFailureDailyLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You\'ve already had $count photos analysed today. You can continue tomorrow.',
      one: 'You\'ve already had 1 photo analysed today. You can continue tomorrow.',
    );
    return '$_temp0';
  }

  @override
  String get photoFailureBudget =>
      'AI photo is no longer available this month.';

  @override
  String get photoFailureNotFood =>
      'We couldn\'t spot any food in this photo. Try another photo.';

  @override
  String get photoFailureUnreadable =>
      'We can\'t read this photo. Please use another one.';

  @override
  String get photoFailureServer =>
      'Something went wrong with the analysis. Try again later.';

  @override
  String get photoFailureCameraDenied =>
      'The app may not use the camera. You can allow it in your phone\'s settings.';

  @override
  String get photoFailurePhotosDenied =>
      'The app may not open your photos. You can allow it in your phone\'s settings.';

  @override
  String get photoFailureNoCamera =>
      'There\'s no camera here. Choose a photo instead.';

  @override
  String get photoAnotherPhoto => 'Another photo';

  @override
  String get photoSearchInstead => 'Search for food';

  @override
  String get photoReviewTitle => 'Check the suggestions';

  @override
  String get photoReviewHint =>
      'The AI estimates – check the amounts before you add them.';

  @override
  String photoRecognizedAs(String name) {
    return 'Recognised: $name';
  }

  @override
  String photoConfidence(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'low': 'confidence low',
      'medium': 'confidence medium',
      'high': 'confidence high',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get photoNoMatch => 'No matching food found';

  @override
  String get photoChooseFood => 'Choose food';

  @override
  String get photoChangeFood => 'Choose another food';

  @override
  String photoEstimateRange(String range) {
    return 'AI estimate: $range';
  }

  @override
  String photoRemoveRow(String name) {
    return 'Remove $name';
  }

  @override
  String get photoAddRow => 'Add food';

  @override
  String photoTotal(String kcal) {
    return 'Total: $kcal';
  }

  @override
  String get photoFixRowsHint =>
      'Choose a food and a valid amount for each row – or remove the row.';

  @override
  String photoAddEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count entries',
      one: 'Add 1 entry',
      zero: 'Nothing to add',
    );
    return '$_temp0';
  }

  @override
  String photoEntriesAdded(int count, String slot, String meal) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0 added to $meal';
  }

  @override
  String photoRemainingToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count AI photos left today',
      one: '1 AI photo left today',
      zero: 'No AI photos left today',
    );
    return '$_temp0';
  }

  @override
  String get aiConsentHeader => 'AI features';

  @override
  String get photoConsentTitle => 'Allow AI features?';

  @override
  String get photoConsentIntro =>
      'AI photo, label reading, “Estimate with AI” and recipes use an AI: it recognises food in photos, estimates nutrition values and suggests recipes.';

  @override
  String get photoConsentWhatTitle => 'What is sent';

  @override
  String get photoConsentWhatText =>
      'Only what each feature needs: the photo (downscaled, without location data), the search term or your recipe request (meal, calories, protein, your goal and your note).';

  @override
  String get photoConsentWhoTitle => 'To whom';

  @override
  String get photoConsentWhoText =>
      'Our server on Cloudflare processes the request and forwards it to Anthropic (Claude) for analysis.';

  @override
  String get photoConsentNotTitle => 'What is not sent';

  @override
  String get photoConsentNotText =>
      'The app sends no full diary entries, weight or age. Keep personal details out of photos and free text.';

  @override
  String get photoConsentEstimateTitle => 'Only estimates';

  @override
  String get photoConsentEstimateText =>
      'The AI can be wrong. You check every suggestion before anything is logged.';

  @override
  String get photoConsentWithdrawTitle => 'You can change your mind';

  @override
  String get photoConsentWithdrawText =>
      'You can withdraw your permission any time in Profile under “AI features allowed”.';

  @override
  String get photoConsentAllow => 'Allow';

  @override
  String get photoConsentNotNow => 'Not now';

  @override
  String get profilePhotoConsent => 'AI features allowed';

  @override
  String get profilePhotoConsentOn =>
      'Photos, search terms and recipe requests go to the AI server.';

  @override
  String get profilePhotoConsentOff => 'Off – nothing is sent to the AI.';

  @override
  String get profilePhotoConsentWithdrawn =>
      'AI features are off. Nothing more will be sent to the AI.';

  @override
  String get aboutPrivacyPhotoText =>
      'AI photo: only if you allow it, the photo of your meal – downscaled and without location data – goes to the app\'s AI server to recognise the food. Diary data is never sent.';

  @override
  String get photoDemoReviewNote =>
      'Test AI: it does not look at your photo and always shows the same example.';

  @override
  String get aiEstimateLabel => 'AI estimate';

  @override
  String get photoUseAiEstimate => 'Use AI estimate';

  @override
  String get ratingAiEstimate =>
      'AI estimates get no traffic-light rating – the values are only estimated.';

  @override
  String get profileReminders => 'Reminders';

  @override
  String get profileRemindersOn => 'On';

  @override
  String get profileRemindersOff => 'Off';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remindersMasterTitle => 'Reminders';

  @override
  String get remindersMasterText =>
      'Short notes from the app. They are planned on your phone only – nothing is sent anywhere.';

  @override
  String get remindersMealsTitle => 'Forgot a meal?';

  @override
  String get remindersMealsText =>
      'Only if nothing is logged for that meal on that day yet.';

  @override
  String remindersMealAt(String time) {
    return 'at $time';
  }

  @override
  String get remindersMealOff => 'No reminder';

  @override
  String remindersMealSwitch(String meal) {
    return 'Reminder for $meal';
  }

  @override
  String get remindersEveningTitle => 'Evening reminder';

  @override
  String get remindersEveningText => 'Every evening: log your whole day.';

  @override
  String get remindersWeeklyTitle => 'Weekly review';

  @override
  String get remindersWeeklyText => 'Sundays: your week in the statistics.';

  @override
  String get remindersGoalTitle => 'Goal reached';

  @override
  String get remindersGoalText =>
      'When you reach your calorie or protein goal for the day.';

  @override
  String get remindersGoalNeedsGoal => 'Works only with your own daily goal.';

  @override
  String get remindersTime => 'Time';

  @override
  String get remindersDeniedTitle => 'Notifications are off';

  @override
  String get remindersDeniedIos =>
      'Mealtrack AI may not send you notifications right now. You can allow them in the iPhone settings: Apps → Mealtrack AI → Notifications → “Allow Notifications”.';

  @override
  String get remindersDeniedAndroid =>
      'Mealtrack AI may not send you notifications right now. You can allow them in your phone\'s settings: Apps → Mealtrack AI → Notifications.';

  @override
  String get remindersOpenSettings => 'Open settings';

  @override
  String get remindersEnabledSnack =>
      'Reminders are on. You can change them in Profile.';

  @override
  String get todayRemindersCardTitle => 'Turn on reminders?';

  @override
  String get todayRemindersCardText =>
      'A short note when a meal is not logged yet – and on Sunday your week in review.';

  @override
  String get todayRemindersCardButton => 'Turn on';

  @override
  String notificationMealTitle(String meal) {
    return '$meal logged yet?';
  }

  @override
  String notificationMealBody(String slot, String meal) {
    return 'Nothing is logged for $meal today yet – tap here to add it.';
  }

  @override
  String get notificationEveningTitle => 'All logged?';

  @override
  String get notificationEveningBody => 'Remember to log your whole day.';

  @override
  String get notificationWeeklyTitle => 'Your week in review';

  @override
  String get notificationWeeklyBody =>
      'Your week is done – have a look at your statistics.';

  @override
  String get notificationGoalKcalTitle => 'Calorie goal reached';

  @override
  String get notificationGoalKcalBody =>
      'You have reached your calorie goal for today.';

  @override
  String get notificationGoalProteinTitle => 'Protein goal done!';

  @override
  String get notificationGoalProteinBody =>
      'Nice – you reached your protein goal for today.';

  @override
  String get notificationChannelReminders => 'Reminders';

  @override
  String get notificationChannelRemindersText =>
      'Meals, evening and weekly review';

  @override
  String get notificationChannelGoals => 'Goal reached';

  @override
  String get notificationChannelGoalsText => 'When you reach a daily goal';

  @override
  String get profileLiveActivity => 'Live Activity';

  @override
  String get profileLiveActivityText =>
      'Show calories, macros and active fasts on your Lock Screen and in the Dynamic Island.';

  @override
  String get profileLiveActivityDisabled =>
      'Turned off in iOS Settings: Mealtrack AI → Live Activities';

  @override
  String liveActivityLeft(String kcal) {
    return '$kcal kcal left';
  }

  @override
  String liveActivityOver(String kcal) {
    return '$kcal kcal over your goal';
  }

  @override
  String liveActivityEaten(String kcal) {
    return '$kcal kcal eaten';
  }

  @override
  String liveActivityOfGoal(String eaten, String goal) {
    return '$eaten of $goal kcal';
  }

  @override
  String get liveActivityStale => 'Open the app for today';

  @override
  String get searchCheckedValues => 'checked values';

  @override
  String get estimatePromptTitle => 'Not what you\'re looking for?';

  @override
  String estimateChainTitle(String chain) {
    return 'Something from $chain?';
  }

  @override
  String get estimateChainText =>
      'The AI knows many of the chain\'s products. The values are estimates, check them quickly.';

  @override
  String get estimateButton => 'Estimate with AI';

  @override
  String get estimatePrivacyNote =>
      'For this, your search term is sent to the AI server.';

  @override
  String get estimateSectionTitle => 'AI estimate';

  @override
  String get estimateLoading => 'The AI is estimating typical variants …';

  @override
  String get estimateResultNote =>
      'Estimated by the AI – the values can be far off. Tap a variant to open it.';

  @override
  String get estimateFailureOffline =>
      'You\'re offline. The AI estimate needs internet.';

  @override
  String estimateFailureDailyLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You\'ve used up today\'s AI estimates ($count per day). You can continue tomorrow.',
      one: 'You\'ve used up today\'s AI estimates (1 per day). You can continue tomorrow.',
    );
    return '$_temp0';
  }

  @override
  String get estimateFailureNetworkLimit =>
      'This network has already asked for a lot of AI estimates today. Try again tomorrow or over another network, for example mobile data.';

  @override
  String get estimateFailureBudget =>
      'AI estimates are no longer available this month.';

  @override
  String get estimateFailureNotFood =>
      'The AI can\'t estimate this – is it a food or a drink?';

  @override
  String get estimateFailureServer =>
      'Something went wrong with the AI estimate. Try again in a moment.';

  @override
  String statsVsPrevious(String difference, String kcal, String range) {
    String _temp0 = intl.Intl.selectLogic(difference, {
      'less': '$kcal kcal less a day than ',
      'more': '$kcal kcal more a day than ',
      'other': 'The same as ',
    });
    String _temp1 = intl.Intl.selectLogic(range, {
      'week': 'last week',
      'month': 'last month',
      'other': 'the 3 months before',
    });
    return '$_temp0$_temp1';
  }

  @override
  String statsStreakValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String statsDaysNearGoal(String count, String total) {
    return '$count of $total days within your goal (±10%)';
  }

  @override
  String statsProteinDays(String count, String total, String grams) {
    return '$count of $total days with at least $grams g protein';
  }

  @override
  String streakSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Streak: $count days in a row',
      one: 'Streak: 1 day in a row',
    );
    return '$_temp0';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days in a row',
      one: '1 day in a row',
      zero: 'No streak yet',
    );
    return '$_temp0';
  }

  @override
  String streakRecord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Record: $count days',
      one: 'Record: 1 day',
      zero: 'Record: none yet',
    );
    return '$_temp0';
  }

  @override
  String streakMilestoneTitle(int count) {
    return '$count days in a row – great!';
  }

  @override
  String streakMilestoneText(int count) {
    return 'You logged $count days in a row.';
  }

  @override
  String fastingTitle(String plan) {
    return 'Fasting · $plan';
  }

  @override
  String get fastingIdleHint => 'Start after your last meal of the day.';

  @override
  String get fastingStart => 'Start fasting';

  @override
  String get fastingEnd => 'End fast';

  @override
  String fastingRemaining(String time) {
    return '$time to go';
  }

  @override
  String fastingElapsed(String time) {
    return '$time fasted';
  }

  @override
  String fastingGoalAt(String time) {
    return 'Goal at $time';
  }

  @override
  String fastingGoalTomorrowAt(String time) {
    return 'Goal tomorrow at $time';
  }

  @override
  String get fastingDone => 'Done!';

  @override
  String fastingDoneSince(String time) {
    return 'Your fasting window ended at $time.';
  }

  @override
  String fastingStartedAt(String time) {
    return 'Started $time';
  }

  @override
  String get fastingChangeStart => 'Change start';

  @override
  String fastingHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String fastingHours(int hours) {
    return '$hours h';
  }

  @override
  String fastingMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get fastingSettingsTitle => 'Fasting settings';

  @override
  String get fastingPlanLabel => 'Plan';

  @override
  String fastingPlanText(int fast, int eat) {
    return 'Fast for $fast hours, eat within $eat hours.';
  }

  @override
  String get fastingPlanHint =>
      '16:8 is the usual start. While fasting, water, unsweetened tea and black coffee are fine.';

  @override
  String get fastingWhoNot => 'Who should not fast';

  @override
  String get fastingHintTitle => 'Before you fast';

  @override
  String get fastingHintIntro =>
      'Intermittent fasting is not for everyone. Please don\'t fast if you …';

  @override
  String get fastingHintItems =>
      'are pregnant or breastfeeding\nare under 18\nhave or had an eating disorder\nare underweight\ntreat diabetes with insulin or glucose-lowering tablets';

  @override
  String get fastingHintDoctor =>
      'If you are ill or take medication regularly, ask your doctor first.';

  @override
  String get fastingHintConfirm => 'I am at least 18 and want to start';

  @override
  String fastingEndedEarly(String time) {
    return 'Fast ended after $time.';
  }

  @override
  String fastingEndedDone(String time) {
    return 'Well done – $time fasted!';
  }

  @override
  String fastingPromptRunning(String time) {
    return 'You\'re still fasting ($time left). End your fast?';
  }

  @override
  String get fastingPromptDone => 'Fasting goal reached. End your fast now?';

  @override
  String get fastingPromptAction => 'End';

  @override
  String get notificationFastingDoneTitle => 'Fast complete';

  @override
  String notificationFastingDoneBody(int hours) {
    return 'Your $hours-hour fasting window has ended.';
  }

  @override
  String get notificationChannelFasting => 'Fasting';

  @override
  String get notificationChannelFastingText => 'When your fasting time is over';

  @override
  String fastingPlannedHeadline(String time) {
    return 'starts at $time';
  }

  @override
  String fastingPlannedIn(String time) {
    return 'in $time';
  }

  @override
  String fastingStartToday(String time) {
    return 'Start today $time';
  }

  @override
  String fastingStartYesterday(String time) {
    return 'Start yesterday $time';
  }

  @override
  String fastingLiveActivityPlanned(String start, String end) {
    return 'Start $start · goal $end';
  }

  @override
  String get appearanceDarkStyle => 'Dark design';

  @override
  String get appearanceDarkStyleHint => 'Used whenever the app is dark.';

  @override
  String get darkStyleGlass => 'Glass & photo';

  @override
  String get darkStyleColorful => 'Colourful cards';

  @override
  String get darkStyleSky => 'Evening sky';

  @override
  String darkStyleSelected(String name) {
    return '$name, selected';
  }

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Continue';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingStart => 'Let\'s go';

  @override
  String get onboardingWelcomeTitle => 'Great to have you here!';

  @override
  String get onboardingWelcomeText =>
      'A few short questions, then we work out your daily goal. It takes about a minute.';

  @override
  String get onboardingFoodTomatoes => 'Tomatoes';

  @override
  String get onboardingFoodChickpeas => 'Chickpeas';

  @override
  String get onboardingFoodSweetPotato => 'Sweet potato';

  @override
  String get onboardingFoodAvocado => 'Avocado';

  @override
  String get onboardingWelcomePhotoTitle => 'Take a photo';

  @override
  String get onboardingWelcomePhotoText => 'AI estimates the calories';

  @override
  String get onboardingWelcomeScanTitle => 'Scan a product';

  @override
  String get onboardingWelcomeScanText => 'With a traffic light at a glance';

  @override
  String get onboardingWelcomeGoalTitle => 'Your daily goal';

  @override
  String get onboardingWelcomeGoalText => 'Worked out in a minute';

  @override
  String get onboardingDirectionTitle => 'What is your goal?';

  @override
  String get onboardingLose => 'Lose weight';

  @override
  String get onboardingMaintain => 'Keep my weight';

  @override
  String get onboardingGain => 'Gain weight';

  @override
  String get onboardingSexTitle => 'Your sex';

  @override
  String get onboardingSexText =>
      'Your body uses a little more or less energy depending on your sex.';

  @override
  String get onboardingAgeTitle => 'How old are you?';

  @override
  String onboardingYears(int years) {
    return '$years years';
  }

  @override
  String get onboardingHeightTitle => 'How tall are you?';

  @override
  String get onboardingWeightTitle => 'How much do you weigh?';

  @override
  String get onboardingTargetTitle => 'What is your target weight?';

  @override
  String get onboardingTargetUnknown => 'Not sure yet';

  @override
  String onboardingTargetDifference(String kg) {
    return '$kg less than now';
  }

  @override
  String onboardingTargetMore(String kg) {
    return '$kg more than now';
  }

  @override
  String get onboardingPaceTitle => 'How fast do you want to lose weight?';

  @override
  String get onboardingPaceSlow => 'Steady';

  @override
  String get onboardingPaceSlowText =>
      '0.25 kg per week – kindest to your muscles';

  @override
  String get onboardingPaceFast => 'Faster';

  @override
  String get onboardingPaceFastText => '0.5 kg per week';

  @override
  String onboardingEta(String when) {
    return 'You will reach your goal around $when.';
  }

  @override
  String get onboardingTrainingTitle => 'Do you do strength training?';

  @override
  String get onboardingTrainingText =>
      'With weights or your own body weight. It decides how much protein you need.';

  @override
  String get onboardingTrainingNone => 'No';

  @override
  String get onboardingTrainingSometimes => 'Now and then';

  @override
  String get onboardingTrainingSometimesText => 'about once a week';

  @override
  String get onboardingTrainingRegularly => 'Regularly';

  @override
  String get onboardingTrainingRegularlyText => 'twice a week or more';

  @override
  String get onboardingActivityTitle => 'How active is your everyday life?';

  @override
  String get onboardingDesignTitle => 'How should your app look?';

  @override
  String get onboardingDesignText =>
      'Tap a design – the app shows it right away.';

  @override
  String get onboardingDesignLater =>
      'You can change this later in the settings.';

  @override
  String get onboardingDesignLight => 'Light';

  @override
  String get onboardingRemindersTitle => 'Shall we remind you?';

  @override
  String get onboardingRemindersText =>
      'A short note when a meal is still missing – and your weekly review on Sundays. You can turn it off any time.';

  @override
  String get onboardingRemindersYes => 'Yes, remind me';

  @override
  String get onboardingRemindersLater => 'Later';

  @override
  String get onboardingBuildingTitle => 'Creating your plan …';

  @override
  String get onboardingBuildingBmr => 'Basal metabolic rate worked out';

  @override
  String get onboardingBuildingKcal => 'Calorie goal set';

  @override
  String get onboardingBuildingMacros => 'Protein, carbs and fat adjusted';

  @override
  String get onboardingResultTitle => 'Your daily goal';

  @override
  String get onboardingResultKcal => 'kcal per day';

  @override
  String get onboardingResultText =>
      'You can adjust it any time in your profile.';

  @override
  String get onboardingRedo => 'Work out my goal again';

  @override
  String get onboardingRedoText => 'The questions from the start once more';

  @override
  String get productPhotoAdd => 'Add photo';

  @override
  String get productPhotoTermsTitle => 'Your photo will be public';

  @override
  String get productPhotoTermsPublic =>
      'The photo goes to Open Food Facts, a free food database. Everyone can see it there, also in other apps (licence CC BY-SA).';

  @override
  String get productPhotoTermsPack =>
      'Only photograph the pack – no people, nothing private in the background.';

  @override
  String get productPhotoTermsCheck =>
      'The AI first checks that it is exactly this product. If not, nothing is uploaded.';

  @override
  String get productPhotoTermsAccept => 'Got it';

  @override
  String get productPhotoChooseTitle => 'Front of the pack';

  @override
  String get productPhotoChooseText =>
      'Hold the pack straight and in good light, so brand and variety are easy to read.';

  @override
  String get productPhotoDemoNote => 'Test AI: nothing is uploaded.';

  @override
  String get productPhotoChecking =>
      'The AI is checking that it is the right product …';

  @override
  String get productPhotoStepRead => 'Reading the pack …';

  @override
  String get productPhotoStepCompare => 'Comparing with the product …';

  @override
  String get productPhotoStepUpload => 'Uploading to Open Food Facts …';

  @override
  String get productPhotoDoneTitle =>
      'Thanks! Your photo is now on Open Food Facts.';

  @override
  String get productPhotoDoneDemo =>
      'Test AI: the photo was checked but not uploaded.';

  @override
  String get productPhotoDone => 'Done';

  @override
  String productPhotoWrongProduct(String seen, String product) {
    return 'The photo shows “$seen”, not “$product”. Please photograph exactly this product.';
  }

  @override
  String productPhotoWrongProductUnknown(String product) {
    return 'This looks like another product. Please photograph exactly “$product”.';
  }

  @override
  String get productPhotoNoPackage =>
      'No pack is readable on the photo. Photograph the front straight and in good light.';

  @override
  String get productPhotoFace =>
      'A person is visible on the photo. Please only photograph the pack.';

  @override
  String get productPhotoAlreadyThere => 'This product has a photo by now.';

  @override
  String get productPhotoUnknown =>
      'Open Food Facts does not have this product.';

  @override
  String get productPhotoBack => 'Back to the product';

  @override
  String get productPhotoAddShort => 'Photo';

  @override
  String get aboutFoodPicturesText =>
      'The pictures of the simple foods (for example “Bread roll”) are example pictures made with AI, not photos of the real products.';

  @override
  String get aiProRequired =>
      'Your free AI actions are used up. Mealtrack AI Pro keeps them going.';

  @override
  String get proGetPro => 'Get Mealtrack AI Pro';

  @override
  String get proTitle => 'Mealtrack AI Pro';

  @override
  String get proTagline => 'Every AI feature, every day.';

  @override
  String get proBenefitPhoto => 'AI photo: snap your meal, see the calories';

  @override
  String get proBenefitLabel => 'Let AI read nutrition labels';

  @override
  String get proBenefitEstimate => 'AI estimates when the search finds nothing';

  @override
  String get proBenefitRecipes => 'Recipe ideas that fit your day';

  @override
  String proFairUse(int photos, int estimates, int recipes, int devices) {
    return 'Fair use: up to $photos photos, $estimates estimates and $recipes recipe requests a day, shared across up to $devices devices.';
  }

  @override
  String get proPlanYearly => 'Yearly';

  @override
  String get proPlanMonthly => 'Monthly';

  @override
  String proPerYear(Object price) {
    return '$price / year';
  }

  @override
  String proPerMonth(Object price) {
    return '$price / month';
  }

  @override
  String get proTrialBadge => '7 days free';

  @override
  String get proStartTrial => 'Try 7 days free';

  @override
  String get proBuy => 'Get Pro';

  @override
  String proTrialTerms(Object price) {
    return '7 days free, then $price a year.';
  }

  @override
  String get proRenewal =>
      'The subscription renews automatically at the same price unless you cancel it at least 24 hours before the end of the period. You can cancel at any time in your iPhone\'s Settings (your name → Subscriptions). Payment is charged to your Apple ID.';

  @override
  String get proRestore => 'Restore purchase';

  @override
  String get proRedeemCode => 'Redeem code';

  @override
  String get proTermsLink => 'Terms of Use (EULA)';

  @override
  String get proPrivacyLink => 'Privacy Policy';

  @override
  String get proPending =>
      'The purchase is still waiting for approval (for example Ask to Buy). Pro unlocks as soon as it is approved.';

  @override
  String get proPurchaseFailed =>
      'The purchase did not go through. Please try again.';

  @override
  String get proActivating => 'Activating Pro …';

  @override
  String get proOfflineAfterPurchase =>
      'Your purchase reached Apple. Pro unlocks as soon as the app reaches the server again.';

  @override
  String proTooManyDevices(Object count) {
    return 'Your subscription is already used on $count other devices. A device frees its place after 30 days without use.';
  }

  @override
  String get proNothingToRestore =>
      'We found no active subscription for your Apple ID.';

  @override
  String get proStoreUnavailable =>
      'The App Store cannot be reached right now. Please try again later.';

  @override
  String get proThanks => 'Thank you! Mealtrack AI Pro is now active.';

  @override
  String get proActiveTitle => 'Mealtrack AI Pro is active';

  @override
  String proActiveUntil(Object date) {
    return 'Current period until $date';
  }

  @override
  String get proManage => 'Manage subscription';

  @override
  String profileProFree(num count, Object total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count of $total free AI actions left',
      one: '1 of $total free AI actions left',
      zero: 'Free AI actions used up',
    );
    return '$_temp0';
  }

  @override
  String profileProUntil(Object date) {
    return 'Pro until $date';
  }

  @override
  String get profileProUnknown => 'Unlock every AI feature';

  @override
  String get proOffline => 'No connection. Please try again in a moment.';

  @override
  String get remindersTipsTitle => 'Tips for your day';

  @override
  String get remindersTipsText =>
      'When you are close to your daily fat, sugar, salt or calories, and before lunch after a big morning.';

  @override
  String get notificationChannelTips => 'Tips for your day';

  @override
  String get notificationChannelTipsText =>
      'Notes on fat, sugar, salt and calories';

  @override
  String get notificationLimitKcalTitle => 'Almost at your calorie goal';

  @override
  String notificationLimitKcalBody(Object kcal) {
    return '$kcal kcal left for today.';
  }

  @override
  String get notificationLimitFatTitle => 'Watch your fat';

  @override
  String notificationLimitFatLeft(String left, String goal) {
    return '$left g left until your $goal g of fat today.';
  }

  @override
  String notificationLimitFatReached(Object goal) {
    return 'You have reached your goal of $goal g of fat for today.';
  }

  @override
  String get notificationLimitSugarsTitle => 'Watch your sugar';

  @override
  String notificationLimitSugarsLeft(String left, String goal) {
    return '$left g left until the reference of $goal g of sugar a day.';
  }

  @override
  String notificationLimitSugarsReached(Object goal) {
    return 'You have reached the reference of $goal g of sugar for today.';
  }

  @override
  String get notificationLimitSaltTitle => 'Watch your salt';

  @override
  String notificationLimitSaltLeft(String left, String goal) {
    return '$left g left until the reference of $goal g of salt a day.';
  }

  @override
  String notificationLimitSaltReached(Object goal) {
    return 'You have reached the reference of $goal g of salt for today.';
  }

  @override
  String get notificationBigMorningTitle => 'A hearty start to the day';

  @override
  String notificationBigMorningBody(String eaten, String left) {
    return '$eaten kcal so far – $left kcal left for the rest of the day.';
  }

  @override
  String notificationBigMorningAllEaten(Object eaten) {
    return '$eaten kcal so far – that already reaches your daily goal. Light meals suit the rest of today.';
  }

  @override
  String notificationBigMorningWeight(Object kg) {
    return 'You are on your way to $kg kg 💪';
  }

  @override
  String get notificationBigMorningKeepGoing => 'Stick with your goal 💪';

  @override
  String get startWithoutGoal => 'Start without a goal';

  @override
  String get diaryOnlyTitle => 'Your diary is ready';

  @override
  String get diaryOnlyBody =>
      'We need confirmed age, height and weight to calculate a new goal. You can add them in your profile.';

  @override
  String get targetClamped =>
      'The calorie floor limits the selected pace, so we cannot show a target date.';

  @override
  String get unsafeGoal =>
      'We cannot set a weight loss goal at this weight. Go back to review your target.';

  @override
  String get macroMismatch =>
      'These macros provide significantly more energy than your calorie goal. Save anyway?';

  @override
  String get recipeBatch => 'One request gives up to three recipes';

  @override
  String recipeRequestsLeft(Object count) {
    return 'Requests left today · $count';
  }

  @override
  String get proInactive =>
      'The store reported a purchase but no active subscription was confirmed. Check again or restore purchases.';

  @override
  String get proCheckAgain => 'Check purchase again';

  @override
  String get searchBrandsOnline => 'Search brands online at Open Food Facts';

  @override
  String repeatMeal(Object meal) {
    return 'Repeat yesterday’s $meal';
  }

  @override
  String get backupTitle => 'Diary backup';

  @override
  String get backupInfo =>
      'The encrypted file includes meals, foods, weights, daily goal, recipes, water and completed fasts. Settings and active timers are excluded. Store the file and password separately. Recovery requires the password.';

  @override
  String get backupPassword => 'Password · at least 12 characters';

  @override
  String get repeatPassword => 'Repeat password';

  @override
  String get restoreDiary => 'Restore';

  @override
  String get exportDiary => 'Back up';

  @override
  String get openBackup => 'Select and verify file';

  @override
  String backupPreview(Object entries, Object foods, Object weights) {
    return '$entries entries, $foods foods and $weights weight records. This replaces your entire diary, including your goal and active timers. This cannot be undone.';
  }

  @override
  String get replaceDiary => 'Replace diary';

  @override
  String get backupRestored => 'Diary restored.';

  @override
  String get backupSaved => 'Encrypted backup saved.';

  @override
  String get backupFailed =>
      'Operation failed. Check the password, file and available storage.';

  @override
  String healthExplanation(Object service) {
    return 'When you request a summary, Mealtrack reads today’s steps, active energy and weight from $service. This optional view never stores or sends the values. Revoke access in system settings.';
  }

  @override
  String get healthRead => 'Read today’s data';

  @override
  String get healthUnavailable =>
      'No data available. Check access and whether today’s measurements exist.';

  @override
  String get healthSteps => 'Steps';

  @override
  String get healthActive => 'Active energy';

  @override
  String get healthWeight => 'Latest weight today';

  @override
  String get healthMissing => 'Unavailable';

  @override
  String get profileDataTitle => 'Your data';

  @override
  String get backupSubtitle => 'Encrypted backup and restore';

  @override
  String get dayRingLegend => 'Day timeline · Meals by time';

  @override
  String get ageUnitShort => 'years';

  @override
  String get photoCheckItem => 'Review item';

  @override
  String get photoConfirmItem => 'Confirm choice';

  @override
  String mealHistory(Object meal) {
    return 'Log $meal again';
  }

  @override
  String copyDay(Object day) {
    return 'Log for $day';
  }

  @override
  String copySource(Object date) {
    return 'Meal from $date';
  }

  @override
  String get copySourceTitle => 'Last 30 days';

  @override
  String get copyIncomplete => 'Incomplete data';

  @override
  String get copyConflict => 'The meal has changed. Check your entries.';

  @override
  String get undoFailed => 'Could not undo this. Check your diary.';

  @override
  String get backupMismatch => 'Passwords do not match.';

  @override
  String get backupTooShort => 'Enter at least 12 characters.';

  @override
  String get backupTooLarge => 'The file exceeds 32 MB.';

  @override
  String get backupReadFailed =>
      'Could not open this backup. Check your password and file. Your diary is unchanged.';

  @override
  String get backupWriteFailed =>
      'Could not save your backup. Check the destination and free space.';

  @override
  String get backupRollback => 'Restore failed. Your previous diary is intact.';

  @override
  String get backupSyncFailed =>
      'Data restored. Some preferences could not be reset. Review your profile.';

  @override
  String get backupNow => 'On this device';

  @override
  String get backupFromFile => 'In this backup';

  @override
  String get backupEntries => 'Diary entries';

  @override
  String get backupWeight => 'Weight records';

  @override
  String get backupFoods => 'Foods';

  @override
  String get backupWater => 'Water log days';

  @override
  String get backupRecipes => 'Saved recipes';

  @override
  String get backupFasts => 'Completed fasts';

  @override
  String backupPeriod(Object first, Object last) {
    return 'Entries from $first to $last';
  }

  @override
  String get backupWarning =>
      'This backup replaces the entire diary and daily goal. It removes active timers and your target weight. This cannot be undone.';

  @override
  String get backupEmpty => 'There are no diary entries in this backup.';

  @override
  String get backupSafety => 'I agree to replace my current diary.';

  @override
  String get backupBefore => 'Back up current diary first';

  @override
  String get backupShow => 'Show password';

  @override
  String get backupHide => 'Hide password';

  @override
  String get localDraft =>
      'Local draft · The operator’s address is still missing.';

  @override
  String get legalExternal => 'Open published version';

  @override
  String get photoConsentAllowAge =>
      'By choosing “Allow”, you confirm that you are at least 16.';

  @override
  String get photoConsentAgeBlock =>
      'AI features are for ages 16 and up. You can continue using your diary without AI.';
}
