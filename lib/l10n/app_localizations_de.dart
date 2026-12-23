// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Mealtrack AI';

  @override
  String get tabToday => 'Heute';

  @override
  String get tabRecipes => 'Rezepte';

  @override
  String get tabStats => 'Statistik';

  @override
  String get tabProfile => 'Profil';

  @override
  String get navAddFood => 'Essen hinzufügen';

  @override
  String get actionRetry => 'Nochmal versuchen';

  @override
  String get actionCancel => 'Abbrechen';

  @override
  String get actionSave => 'Speichern';

  @override
  String get actionDelete => 'Löschen';

  @override
  String get actionUndo => 'Rückgängig';

  @override
  String get actionAdd => 'Hinzufügen';

  @override
  String get actionEdit => 'Bearbeiten';

  @override
  String get actionClose => 'Schließen';

  @override
  String get mealBreakfast => 'Frühstück';

  @override
  String get mealLunch => 'Mittagessen';

  @override
  String get mealDinner => 'Abendessen';

  @override
  String get mealSnacks => 'Snacks';

  @override
  String get failureInvalidBarcode =>
      'Dieser Barcode sieht ungültig aus. Scanne ihn bitte noch einmal.';

  @override
  String get failureNotFound =>
      'Dieses Produkt kennen wir noch nicht. Du kannst es selbst eintragen.';

  @override
  String get failureNotFood => 'Das scheint kein Lebensmittel zu sein.';

  @override
  String get failureIncomplete =>
      'Für dieses Produkt fehlen Nährwerte. Du kannst sie selbst ergänzen.';

  @override
  String get failureOffline =>
      'Du bist offline. Dein Tagebuch funktioniert weiter – für die Produktsuche brauchst du Internet.';

  @override
  String get failureTimeout =>
      'Open Food Facts antwortet gerade nicht. Versuch es gleich noch mal.';

  @override
  String get failureRateLimited =>
      'Zu viele Anfragen in kurzer Zeit. Warte eine Minute und versuch es dann noch mal.';

  @override
  String get failureServer =>
      'Bei Open Food Facts gibt es gerade ein Problem. Versuch es später noch mal.';

  @override
  String get failureMaintenance =>
      'Open Food Facts ist gerade nicht erreichbar (Wartung oder Überlastung). Versuch es später noch mal.';

  @override
  String get errorGeneric => 'Etwas ist schiefgelaufen.';

  @override
  String get productUnknownName => 'Unbekanntes Produkt';

  @override
  String get mealUnnamed => 'Mahlzeit';

  @override
  String mealAddTooltip(String slot, String meal) {
    String _temp0 = intl.Intl.selectLogic(slot, {
      'breakfast': 'Zum Frühstück hinzufügen',
      'lunch': 'Zum Mittagessen hinzufügen',
      'dinner': 'Zum Abendessen hinzufügen',
      'snacks': 'Zu den Snacks hinzufügen',
      'other': 'Zu $meal hinzufügen',
    });
    return '$_temp0';
  }

  @override
  String dayTitleToday(String date) {
    return 'Heute, $date';
  }

  @override
  String dayTitleYesterday(String date) {
    return 'Gestern, $date';
  }

  @override
  String dayTitleTomorrow(String date) {
    return 'Morgen, $date';
  }

  @override
  String get dayPrevious => 'Vorheriger Tag';

  @override
  String get dayNext => 'Nächster Tag';

  @override
  String get dayPick => 'Tag auswählen';

  @override
  String get dayJumpToday => 'Heute';

  @override
  String get dayTodayBadge => 'Heute';

  @override
  String get todayGoalCardTitle => 'Leg dein Tagesziel fest';

  @override
  String get todayGoalCardButton => 'Ziel festlegen';

  @override
  String get todayGoalCardDismiss => 'Hinweis ausblenden';

  @override
  String get todayRingLeft => 'kcal übrig';

  @override
  String get todayRingEaten => 'kcal gegessen';

  @override
  String get todayRingOver => 'kcal über deinem Ziel';

  @override
  String todayRingSemanticsLeft(String left, String goal, String eaten) {
    return '$left kcal übrig von $goal kcal. Gegessen: $eaten kcal.';
  }

  @override
  String todayRingSemanticsOver(String over, String goal, String eaten) {
    return '$over kcal über deinem Ziel von $goal kcal. Gegessen: $eaten kcal.';
  }

  @override
  String todayRingSemanticsEaten(String eaten, String reference) {
    return '$eaten kcal gegessen von $reference kcal Richtwert. Kein Tagesziel festgelegt.';
  }

  @override
  String get todayBarEaten => 'gegessen';

  @override
  String get todayBarGoal => 'Ziel';

  @override
  String get todayBarReference => 'Richtwert';

  @override
  String get dayRingNow => 'jetzt';

  @override
  String dayRingMeal(String meal, String time) {
    return '$meal um $time';
  }

  @override
  String dayRingMeals(String meals) {
    return 'Tagesverlauf: $meals';
  }

  @override
  String get dayRingEmpty => 'Tagesverlauf: noch keine Mahlzeit';

  @override
  String todayRingOfReference(String reference) {
    return 'von $reference kcal (Richtwert)';
  }

  @override
  String get todayReferenceNote =>
      'Ohne Ziel zeigen Ring und Balken die EU-Richtwerte für Erwachsene.';

  @override
  String get todayAllNutrients => 'Alle Nährwerte';

  @override
  String get nutrientsTitle => 'Nährwerte';

  @override
  String nutrientsTargetGoal(String value) {
    return 'Ziel $value';
  }

  @override
  String nutrientsTargetReference(String value) {
    return 'Richtwert $value';
  }

  @override
  String nutrientsTargetRecommendation(String value) {
    return 'Empfehlung $value';
  }

  @override
  String nutrientsTopSources(String sources) {
    return 'Am meisten: $sources';
  }

  @override
  String get nutrientsSugarsPart => 'davon Zucker';

  @override
  String get nutrientsSaturatedFatPart => 'davon gesättigte Fettsäuren';

  @override
  String nutrientsMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge ohne Angabe',
      one: '1 Eintrag ohne Angabe',
    );
    return '$_temp0';
  }

  @override
  String get nutrientsEmpty => 'Für diesen Tag ist noch nichts eingetragen.';

  @override
  String get nutrientsNote =>
      'Richtwerte: EU-Referenzmengen für Erwachsene. Ballaststoffe: mindestens 30 g am Tag laut Deutscher Gesellschaft für Ernährung. Eine Orientierung, kein persönliches Ziel.';

  @override
  String todayMissingValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Für $count Einträge fehlen Angaben',
      one: 'Für 1 Eintrag fehlen Angaben',
    );
    return '$_temp0';
  }

  @override
  String get todayEmptyDay =>
      'Noch nichts eingetragen. Tippe bei einer Mahlzeit auf +, um etwas hinzuzufügen.';

  @override
  String todayMacroOfGoal(String eaten, String goal) {
    return '$eaten von $goal g';
  }

  @override
  String todayMacroOfReference(String eaten, String reference) {
    return '$eaten von $reference g (Richtwert)';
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
      other: '$count Einträge',
      one: '1 Eintrag',
      zero: 'Noch nichts',
    );
    return '$_temp0';
  }

  @override
  String todayMealTileSemantics(String meal, String entries, String kcal) {
    return '$meal: $entries, $kcal kcal';
  }

  @override
  String get todayMealTileHint => 'Einträge anzeigen';

  @override
  String get mealSheetEmpty => 'Hier ist noch nichts eingetragen.';

  @override
  String nutrientWithValue(String nutrient, String value) {
    return '$nutrient: $value';
  }

  @override
  String totalAtLeast(String value) {
    return 'mind. $value';
  }

  @override
  String totalAtMost(String value) {
    return 'höchstens $value';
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
  String get diaryEntryDeleted => 'Eintrag gelöscht';

  @override
  String get entryAmountLabel => 'Menge';

  @override
  String get entryMealLabel => 'Mahlzeit';

  @override
  String get amountInvalid => 'Bitte gib eine Menge zwischen 0 und 10.000 ein.';

  @override
  String get nutrientKcal => 'Energie';

  @override
  String get nutrientFat => 'Fett';

  @override
  String get nutrientSaturatedFat => 'gesättigte Fettsäuren';

  @override
  String get nutrientCarbs => 'Kohlenhydrate';

  @override
  String get nutrientSugars => 'Zucker';

  @override
  String get nutrientFibre => 'Ballaststoffe';

  @override
  String get nutrientProtein => 'Eiweiß';

  @override
  String get nutrientSalt => 'Salz';

  @override
  String get ratingLevelLow => 'niedrig';

  @override
  String get ratingLevelMedium => 'mittel';

  @override
  String get ratingLevelHigh => 'hoch';

  @override
  String get ratingNoData => 'keine Angabe';

  @override
  String get ratingTitle => 'Bewertung';

  @override
  String ratingRowSemantics(String nutrient, String level, String value) {
    return '$nutrient: $level, $value';
  }

  @override
  String get ratingNotRated =>
      'Für diese Produktart gibt es keine Ampel-Bewertung (z. B. Wasser, Kaffee, Tee, Gewürze, Babynahrung, Alkohol). Die Nährwerte siehst du unten.';

  @override
  String get ratingNoCategory =>
      'Die Produktart ist unbekannt, deshalb gibt es keine Ampel-Bewertung.';

  @override
  String get ratingSuspicious =>
      'Diese Angaben wirken unstimmig und könnten fehlerhaft sein.';

  @override
  String get plusFibreSource => 'Ballaststoffquelle';

  @override
  String get plusFibreHigh => 'hoher Ballaststoffgehalt';

  @override
  String get plusProteinSource => 'Proteinquelle';

  @override
  String get plusProteinHigh => 'hoher Proteingehalt';

  @override
  String plusPointRow(String label, String value) {
    return '$label · $value';
  }

  @override
  String get productImageCaption =>
      'Foto: Open Food Facts-Mitwirkende, CC BY-SA';

  @override
  String get foodPictureOpen => 'Foto vergrößern';

  @override
  String get productFavouriteAdd => 'Zu Favoriten hinzufügen';

  @override
  String get productFavouriteRemove => 'Aus Favoriten entfernen';

  @override
  String get productAmountTitle => 'Wie viel?';

  @override
  String productServingChip(String amount) {
    return '1 Portion ($amount)';
  }

  @override
  String foodPortionLabel(String portion, String amount) {
    return '$portion ($amount)';
  }

  @override
  String productLastAmountChip(String amount) {
    return 'Zuletzt: $amount';
  }

  @override
  String productDay(String day) {
    return 'Tag: $day';
  }

  @override
  String productAdded(String slot, String meal) {
    String _temp0 = intl.Intl.selectLogic(slot, {
      'breakfast': 'Zum Frühstück hinzugefügt',
      'lunch': 'Zum Mittagessen hinzugefügt',
      'dinner': 'Zum Abendessen hinzugefügt',
      'snacks': 'Zu den Snacks hinzugefügt',
      'other': 'Zu $meal hinzugefügt',
    });
    return '$_temp0';
  }

  @override
  String productAddToMeal(
    String amount,
    String slot,
    String meal,
    String kcal,
  ) {
    String _temp0 = intl.Intl.selectLogic(slot, {
      'breakfast': 'zum Frühstück',
      'lunch': 'zum Mittagessen',
      'dinner': 'zum Abendessen',
      'snacks': 'zu den Snacks',
      'other': 'zu $meal',
    });
    return '$amount $_temp0 · $kcal';
  }

  @override
  String get productNutritionTitle => 'Nährwerte';

  @override
  String get productPer100g => 'pro 100 g';

  @override
  String get productPer100ml => 'pro 100 ml';

  @override
  String productPerServing(String amount) {
    return 'pro Portion ($amount)';
  }

  @override
  String get productAttribution => 'Daten: Open Food Facts (ODbL)';

  @override
  String get blsAttribution =>
      'Daten: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0)';

  @override
  String get blsOpenWebsite => 'blsdb.de öffnen';

  @override
  String get productAverageChip => 'Durchschnittswerte';

  @override
  String get productCreateOwn => 'Selbst eintragen';

  @override
  String get productCompleteValues => 'Werte ergänzen';

  @override
  String get productGone => 'Dieses Lebensmittel gibt es nicht mehr.';

  @override
  String get disclaimerShort =>
      'Daten von Open Food Facts. Werte können fehlerhaft sein. Die Bewertung ist eine Orientierung und keine medizinische Beratung.';

  @override
  String get searchSubmit => 'Suchen';

  @override
  String get scannerTitle => 'Barcode scannen';

  @override
  String get scannerHint => 'Halte die Kamera auf einen Barcode.';

  @override
  String get scannerPreviewLabel => 'Kamera zum Scannen von Barcodes';

  @override
  String get scannerTorchOn => 'Licht einschalten';

  @override
  String get scannerTorchOff => 'Licht ausschalten';

  @override
  String get scannerPermissionTitle => 'Kein Zugriff auf die Kamera';

  @override
  String get scannerPermissionText =>
      'Zum Scannen erlaube den Kamerazugriff in den Einstellungen deines Geräts (Einstellungen › Mealtrack AI › Kamera). Bis dahin kannst du die Suche nutzen.';

  @override
  String get scannerUnsupported =>
      'Hier gibt es keine Kamera. Nutze die Suche.';

  @override
  String get scannerError =>
      'Die Kamera konnte nicht starten. Versuch es noch mal oder nutze die Suche.';

  @override
  String get searchLocalTitle => 'Auf deinem Gerät';

  @override
  String get searchFoodsTitle => 'Lebensmittel';

  @override
  String get searchFoodsAttribution =>
      'Durchschnittswerte: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0), USDA FoodData Central (gemeinfrei) und Open Food Facts (ODbL)';

  @override
  String get searchMoreFoods => 'Weitere Lebensmittel (BLS)';

  @override
  String get searchFewerFoods => 'Weitere Lebensmittel ausblenden';

  @override
  String get searchOnlineTitle => 'Markenprodukte (Deutschland)';

  @override
  String get searchNoOnlineResults => 'Keine Treffer bei Open Food Facts.';

  @override
  String get searchNoResultsHint =>
      'Prüf die Schreibweise oder trag das Lebensmittel selbst ein.';

  @override
  String get searchLoadMore => 'Mehr laden';

  @override
  String searchShowWithoutKcal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Produkte ohne Kalorienangabe zeigen',
      one: '1 Produkt ohne Kalorienangabe zeigen',
    );
    return '$_temp0';
  }

  @override
  String get searchHideWithoutKcal => 'Produkte ohne Kalorienangabe ausblenden';

  @override
  String foodKcalPer100g(String kcal) {
    return '$kcal kcal pro 100 g';
  }

  @override
  String foodKcalPer100ml(String kcal) {
    return '$kcal kcal pro 100 ml';
  }

  @override
  String get foodKcalUnknown => 'Kalorien unbekannt';

  @override
  String get addFoodSearchHint => 'Lebensmittel suchen';

  @override
  String get addFoodChooseMeal => 'Mahlzeit wählen';

  @override
  String get addFoodPhotoTitle => 'Foto machen';

  @override
  String get addFoodPhotoHint => 'KI zählt die Kalorien auf deinem Teller';

  @override
  String get addFoodScanTitle => 'Barcode scannen';

  @override
  String get addFoodScanHint => 'Verpackte Lebensmittel';

  @override
  String get addFoodManualTitle => 'Manuell eingeben';

  @override
  String get addFoodManualHint => 'Name und Nährwerte';

  @override
  String get addFoodLabelTitle => 'Foto vom Etikett';

  @override
  String get addFoodLabelHint => 'Nährwerttabelle der Packung';

  @override
  String get addFoodSegmentRecent => 'Zuletzt';

  @override
  String get addFoodSegmentFavourites => 'Favoriten';

  @override
  String get addFoodSegmentOwn => 'Eigene';

  @override
  String get addFoodRecentEmpty =>
      'Noch leer. Was du in dein Tagebuch einträgst, erscheint hier.';

  @override
  String get addFoodFavouritesEmpty =>
      'Noch keine Favoriten. Tippe auf einer Produktseite auf den Stern.';

  @override
  String get addFoodOwnEmpty =>
      'Noch keine eigenen Lebensmittel. Leg eins mit „Manuell eingeben“ an.';

  @override
  String get foodFormNewTitle => 'Neues Lebensmittel';

  @override
  String get foodFormEditTitle => 'Lebensmittel bearbeiten';

  @override
  String foodFormRequired(String label) {
    return '$label *';
  }

  @override
  String get foodFormRequiredHint => '* Pflichtfeld';

  @override
  String get foodFormFromLabel =>
      'Von der KI vom Etikett gelesen. Vergleich die Werte mit der Packung, bevor du speicherst.';

  @override
  String get foodFormName => 'Name';

  @override
  String get foodFormBrand => 'Marke (optional)';

  @override
  String get foodFormBarcode => 'Barcode';

  @override
  String get foodFormIsLiquid => 'Getränk (pro 100 ml)';

  @override
  String get foodFormNutrientsPer100g => 'Nährwerte pro 100 g';

  @override
  String get foodFormNutrientsPer100ml => 'Nährwerte pro 100 ml';

  @override
  String get foodFormPortionTitle => 'Portion (optional)';

  @override
  String get foodFormPortionSize => 'Menge einer Portion';

  @override
  String get foodFormPortionLabel => 'Bezeichnung der Portion';

  @override
  String get foodFormPortionLabelHint => 'z. B. 1 Scheibe';

  @override
  String get foodFormNameMissing => 'Bitte gib einen Namen ein.';

  @override
  String get foodFormKcalMissing => 'Bitte gib die Kalorien ein.';

  @override
  String get foodFormNotANumber => 'Bitte gib eine Zahl ein.';

  @override
  String foodFormOutOfRange(String max) {
    return 'Erlaubt: 0 bis $max';
  }

  @override
  String get foodFormSaturatesAboveFat => 'Kann nicht mehr sein als Fett.';

  @override
  String get foodFormSugarsAboveCarbs =>
      'Kann nicht mehr sein als Kohlenhydrate.';

  @override
  String get foodFormPortionSizeMissing =>
      'Gib dazu auch die Menge einer Portion an.';

  @override
  String foodFormDeleteTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String get foodFormDeleteText =>
      'Einträge in deinem Tagebuch bleiben erhalten.';

  @override
  String foodFormDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get linkOpenFailed => 'Der Link konnte nicht geöffnet werden.';

  @override
  String get disclaimerGoals =>
      'Die Werte sind Schätzungen für gesunde Erwachsene. Bei Krankheit, Schwangerschaft, Stillzeit oder wenn du unsicher bist, sprich mit einer Ärztin, einem Arzt oder einer Ernährungsfachkraft.';

  @override
  String get helpEdTitle => 'Hilfe bei Essstörungen';

  @override
  String get helpEdText =>
      'Wenn Essen oder Gewicht dich stark belasten: Das Info-Telefon des BIÖG zu Essstörungen hilft anonym.';

  @override
  String helpEdCall(String number) {
    return '$number anrufen';
  }

  @override
  String get helpEdHours => 'Mo–Do 10–22 Uhr, Fr–So 10–18 Uhr';

  @override
  String helpEdWebsite(String address) {
    return 'Webseite: $address';
  }

  @override
  String get goalTitle => 'Tagesziel';

  @override
  String get goalModeCalculate => 'Berechnen';

  @override
  String get goalModeManual => 'Selbst eingeben';

  @override
  String get goalSexLabel => 'Geschlecht';

  @override
  String get goalSexMale => 'männlich';

  @override
  String get goalSexFemale => 'weiblich';

  @override
  String get goalSexUnspecified => 'keine Angabe';

  @override
  String get goalAgeLabel => 'Alter';

  @override
  String get goalAgeSuffix => 'Jahre';

  @override
  String get goalHeightLabel => 'Größe';

  @override
  String get goalWeightLabel => 'Gewicht';

  @override
  String get goalAgeInvalid => 'Bitte gib ein Alter von 1 bis 120 Jahren ein.';

  @override
  String get goalHeightInvalid =>
      'Bitte gib eine Größe von 100 bis 250 cm ein.';

  @override
  String get goalWeightInvalid =>
      'Bitte gib ein Gewicht von 30 bis 300 kg ein.';

  @override
  String get goalActivityLabel => 'Wie aktiv bist du?';

  @override
  String get goalActivityLow => 'Wenig aktiv';

  @override
  String get goalActivityLowText =>
      'Meist sitzend, kaum Bewegung in der Freizeit';

  @override
  String get goalActivityLight => 'Etwas aktiv';

  @override
  String get goalActivityLightText =>
      'Sitzend, aber regelmäßig zu Fuß/Rad oder 1–2× Sport pro Woche';

  @override
  String get goalActivityActive => 'Aktiv';

  @override
  String get goalActivityActiveText =>
      'Viel Stehen/Gehen im Job oder 3–5× Sport pro Woche';

  @override
  String get goalActivityVeryActive => 'Sehr aktiv';

  @override
  String get goalActivityVeryActiveText =>
      'Körperlich harte Arbeit oder sehr viel Sport';

  @override
  String get goalTypeLabel => 'Dein Ziel';

  @override
  String get goalTypeMaintain => 'Gewicht halten';

  @override
  String get goalTypeLoseSlow => 'Langsam abnehmen\n(0,25 kg/Woche)';

  @override
  String get goalTypeLose => 'Abnehmen\n(0,5 kg/Woche)';

  @override
  String get goalTypeGainSlow => 'Langsam zunehmen\n(0,25 kg/Woche)';

  @override
  String get goalTargetWeightLabel => 'Zielgewicht (optional)';

  @override
  String goalTargetEta(String kg, int weeks, String when) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks Wochen',
      one: '1 Woche',
    );
    return 'Noch $kg – bei diesem Tempo ca. $_temp0, also bis etwa $when.';
  }

  @override
  String goalEtaEarly(String month) {
    return 'Anfang $month';
  }

  @override
  String goalEtaMid(String month) {
    return 'Mitte $month';
  }

  @override
  String goalEtaLate(String month) {
    return 'Ende $month';
  }

  @override
  String goalTargetNeedsLose(String target) {
    return 'Um $target zu erreichen, wähle oben ein Tempo zum Abnehmen.';
  }

  @override
  String goalTargetNeedsGain(String target) {
    return 'Um $target zu erreichen, wähle oben „Langsam zunehmen“.';
  }

  @override
  String get goalTargetLowTitle => 'Dieses Ziel ist sehr niedrig';

  @override
  String goalTargetLowText(
    String height,
    String target,
    String bmi,
    String min,
  ) {
    return 'Bei $height wären $target ein BMI von $bmi. Als gesund gilt ein BMI ab 18,5 – bei deiner Größe ab ca. $min.';
  }

  @override
  String get goalUnderweightTitle => 'Abnehmen ist für dich nicht empfohlen';

  @override
  String goalUnderweightText(String height, String weight, String bmi) {
    return 'Bei $height und $weight liegt dein BMI bei $bmi – schon unter 18,5, dem gesunden Bereich.';
  }

  @override
  String get goalMuscleLabelLose => 'Muskeln beim Abnehmen behalten?';

  @override
  String get goalMuscleLabelMaintain => 'Muskeln behalten?';

  @override
  String get goalMuscleLabelGain => 'Muskeln aufbauen?';

  @override
  String get goalMuscleTrain => 'Ja, mit Krafttraining';

  @override
  String get goalMuscleTrainText =>
      'Training mit Gewichten oder dem eigenen Körper, 2× pro Woche oder mehr. Dafür gibt es am meisten Eiweiß.';

  @override
  String get goalMuscleKeep => 'Ja, ohne Krafttraining';

  @override
  String get goalMuscleKeepText =>
      'Etwas mehr Eiweiß hilft deinem Körper, Muskeln zu schonen.';

  @override
  String get goalMuscleStandard => 'Nicht so wichtig';

  @override
  String get goalMuscleStandardText =>
      'Eiweiß nach dem allgemeinen Richtwert der DGE.';

  @override
  String goalProteinWhy(String perKg) {
    return '$perKg g pro kg Körpergewicht';
  }

  @override
  String goalProteinWhyCapped(String perKg, String kg) {
    return '$perKg g pro kg, gerechnet mit $kg (Normalgewicht)';
  }

  @override
  String get goalFatWhy => '30 % deiner Kalorien';

  @override
  String get goalCarbsWhy => 'Der Rest deiner Kalorien';

  @override
  String get goalMuscleTipKeep =>
      'Tipp: Mit Krafttraining (2× pro Woche) behältst du noch mehr Muskeln.';

  @override
  String get goalMuscleTipSlow =>
      'Tipp: Langsam abnehmen (0,25 kg pro Woche) schont deine Muskeln noch mehr.';

  @override
  String get goalResultTitle => 'Dein Ergebnis';

  @override
  String get goalResultMissing =>
      'Fülle Alter, Größe und Gewicht aus, dann siehst du hier dein Ergebnis.';

  @override
  String get goalResultBmr => 'Grundumsatz';

  @override
  String get goalResultTotal => 'Gesamtbedarf';

  @override
  String get goalResultGoal => 'Tagesziel';

  @override
  String goalApprox(String kcal) {
    return 'ca. $kcal kcal';
  }

  @override
  String get goalEstimateNote =>
      'Das sind Schätzungen. Dein Körper passt sich mit der Zeit an, deshalb ändert sich dein Gewicht meist langsamer als berechnet.';

  @override
  String goalFloorNote(String kcal) {
    return 'Wir schlagen nicht weniger als $kcal kcal pro Tag vor.';
  }

  @override
  String get goalMinorTitle => 'Hinweis für unter 18-Jährige';

  @override
  String get goalMinorText =>
      'Die Formel wurde für Erwachsene entwickelt. Solange du noch wächst, brauchst du oft mehr Energie. Sprich bei Fragen mit deiner Kinder- oder Hausarztpraxis.';

  @override
  String get goalApply => 'Ziel übernehmen';

  @override
  String get goalSaved => 'Dein Tagesziel ist gespeichert.';

  @override
  String get goalManualKcal => 'Kalorien pro Tag';

  @override
  String goalManualKcalInvalid(String max) {
    return 'Bitte gib einen Wert von 1 bis $max kcal ein.';
  }

  @override
  String get goalManualMacrosTitle => 'Makronährstoffe (optional)';

  @override
  String get goalManualMacrosHint =>
      'Leere Felder füllen wir mit Standardwerten: 15 % Eiweiß, 30 % Fett und der Rest Kohlenhydrate.';

  @override
  String goalMacroInvalid(String max) {
    return 'Bitte gib einen Wert von 0 bis $max g ein.';
  }

  @override
  String goalBelowFloorTitle(String kcal) {
    return 'Weniger als $kcal kcal?';
  }

  @override
  String goalBelowFloorText(String kcal) {
    return 'Dein Ziel liegt unter $kcal kcal pro Tag. So wenig solltest du länger nur mit ärztlicher Begleitung essen. Möchtest du es trotzdem speichern?';
  }

  @override
  String get goalBelowFloorChange => 'Ändern';

  @override
  String get goalBelowFloorSave => 'Trotzdem speichern';

  @override
  String get profileSettingsTitle => 'Einstellungen';

  @override
  String get profileInfoTitle => 'Hilfe & Info';

  @override
  String get profileGoalTitle => 'Dein Tagesziel';

  @override
  String get profileGoalNone => 'Noch kein Ziel';

  @override
  String get profileGoalNoneText =>
      'Mit einem Ziel zeigt dir der Ring auf „Heute“, wie viel noch übrig ist.';

  @override
  String get profileGoalSet => 'Ziel festlegen';

  @override
  String get profileGoalChange => 'Ziel ändern';

  @override
  String profileGoalKcal(String kcal) {
    return '$kcal kcal pro Tag';
  }

  @override
  String get profileTheme => 'Darstellung';

  @override
  String get profileLanguage => 'Sprache';

  @override
  String get settingSystem => 'Wie das System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get profileAbout => 'Über die App & Lizenzen';

  @override
  String get profileDeleteAll => 'Alle Daten löschen';

  @override
  String get profileDeleteAllTitle => 'Alle Daten löschen?';

  @override
  String get profileDeleteAllText =>
      'Alle lokalen Einträge und Einstellungen werden gelöscht. Dies lässt sich nicht rückgängig machen. Externe Sicherungen und dein Store-Abo bleiben bestehen.';

  @override
  String get profileDeleteAllConfirm => 'Alles löschen';

  @override
  String get profileDeleteAllDone => 'Alle Daten wurden gelöscht.';

  @override
  String get mealsTitle => 'Mahlzeiten';

  @override
  String get waterTitle => 'Wasser';

  @override
  String waterAmountOfGoal(String amount, String goal) {
    return '$amount / $goal L';
  }

  @override
  String waterSemantics(String amount, String goal) {
    return 'Wasser: $amount von $goal Litern';
  }

  @override
  String waterAdd(String ml) {
    return '$ml ml';
  }

  @override
  String waterRemove(String ml) {
    return '$ml ml weniger';
  }

  @override
  String get waterGoalReached => 'Tagesziel erreicht';

  @override
  String get waterSettingsTitle => 'Wasser einstellen';

  @override
  String get waterGoalLabel => 'Tagesziel';

  @override
  String get waterGoalHint =>
      'Als Richtwert gelten etwa 1,5 bis 2 Liter am Tag, bei Hitze und Sport mehr. Kaffee, Tee und Saftschorlen zählen mit.';

  @override
  String get waterGlassLabel => 'Ein Glas';

  @override
  String waterLitres(String amount) {
    return '$amount L';
  }

  @override
  String waterMl(String ml) {
    return '$ml ml';
  }

  @override
  String get mealsSubtitle => 'Umbenennen, ausblenden, sortieren';

  @override
  String get mealsHint =>
      'Zieh am Griff, um die Reihenfolge zu ändern. Die Uhrzeit bestimmt, welche Mahlzeit beim Hinzufügen vorgeschlagen wird.';

  @override
  String mealsStartTime(String time) {
    return 'ab $time';
  }

  @override
  String get mealsNoStartTime => 'keine Uhrzeit';

  @override
  String get mealsHidden => 'ausgeblendet';

  @override
  String mealsShow(String meal) {
    return '$meal anzeigen';
  }

  @override
  String mealsMove(String meal) {
    return '$meal verschieben';
  }

  @override
  String get mealsAdd => 'Mahlzeit hinzufügen';

  @override
  String get mealsEditTitle => 'Mahlzeit bearbeiten';

  @override
  String get mealsNewTitle => 'Neue Mahlzeit';

  @override
  String get mealsNameLabel => 'Name';

  @override
  String mealsNameDefaultHint(String name) {
    return 'Leer lassen für „$name“';
  }

  @override
  String get mealsNameMissing => 'Bitte gib einen Namen ein.';

  @override
  String get mealsStartTimeLabel => 'Vorgeschlagen ab';

  @override
  String get mealsPickTime => 'Uhrzeit wählen';

  @override
  String get mealsClearTime => 'Keine Uhrzeit';

  @override
  String get mealsLastVisible =>
      'Mindestens eine Mahlzeit muss sichtbar bleiben.';

  @override
  String mealsDeleteTitle(String meal) {
    return '„$meal“ löschen?';
  }

  @override
  String get mealsDeleteText =>
      'Diese Mahlzeit hat keine Einträge im Tagebuch und wird entfernt.';

  @override
  String mealsDeleted(String meal) {
    return '„$meal“ gelöscht';
  }

  @override
  String get mealsInUseTitle => 'Diese Mahlzeit wird verwendet';

  @override
  String mealsInUseText(String meal) {
    return 'In deinem Tagebuch gibt es Einträge bei „$meal“. Damit alte Tage vollständig bleiben, kannst du sie nicht löschen – aber ausblenden.';
  }

  @override
  String get mealsInUseHide => 'Ausblenden';

  @override
  String get myFoodsTitle => 'Eigene Lebensmittel';

  @override
  String get myFoodsEmpty => 'Noch keine eigenen Lebensmittel';

  @override
  String get myFoodsEmptyText =>
      'Lege Lebensmittel an, die Open Food Facts nicht kennt – zum Beispiel selbst Gekochtes.';

  @override
  String get myFoodsCreate => 'Eigenes Lebensmittel anlegen';

  @override
  String myFoodsMore(String name) {
    return 'Mehr zu $name';
  }

  @override
  String get aboutTitle => 'Über die App';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutLegalTitle => 'Datenschutz & Impressum';

  @override
  String get aboutPrivacyPolicy => 'Datenschutzerklärung';

  @override
  String get aboutLegalNotice => 'Impressum';

  @override
  String get aboutOpenSource => 'Open Source (MIT)';

  @override
  String get aboutOpenSourceText =>
      'Der Quellcode ist öffentlich. Du darfst ihn lesen, verbessern und weitergeben.';

  @override
  String get aboutSourceCode => 'Quellcode auf GitHub';

  @override
  String get aboutDataSourceTitle => 'Datenquellen';

  @override
  String get aboutDataSourceText =>
      'Produktdaten stammen von Open Food Facts (openfoodfacts.org) und stehen unter der Open Database License (ODbL); einzelne Inhalte unter der Database Contents License (DbCL), Produktfotos unter Creative Commons BY-SA. Die Daten werden von Freiwilligen gepflegt und können unvollständig oder fehlerhaft sein – prüf im Zweifel die Verpackung.';

  @override
  String get aboutOpenOff => 'openfoodfacts.org öffnen';

  @override
  String get aboutBlsText =>
      'Die meisten Lebensmittel mit Durchschnittswerten stammen aus dem Bundeslebensmittelschlüssel (BLS), der deutschen Nährstoffdatenbank des Max Rubner-Instituts. Quelle: Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), Version 4.0 — Deutsche Nährstoffdatenbank. Karlsruhe. DOI: 10.25826/Data20251217-134202-0. Lizenz: CC BY 4.0. Für die App wurden ausgewählte Nährwerte übernommen, gerundet und in ein anderes Dateiformat umgewandelt; häufige Lebensmittel bekamen für die Suche kurze Namen und typische Portionen. Gerichte, die der BLS nicht enthält (zum Beispiel Menemen oder Käsebrot), sind aus den BLS-Werten der Zutaten eines typischen Rezepts berechnet.';

  @override
  String get aboutBlsLicence => 'Lizenz CC BY 4.0';

  @override
  String get aboutUsdaText =>
      'Viele internationale Gerichte (zum Beispiel Ramen, Pad Thai oder Tacos) stammen aus FoodData Central des US-Landwirtschaftsministeriums (USDA, Datenbank FNDDS 2021–2023, gemeinfrei). Für die App wurden die Nährwerte pro 100 g übernommen, Kohlenhydrate wie auf EU-Etiketten ohne Ballaststoffe gerechnet und Natrium in Salz umgerechnet.';

  @override
  String get aboutOffAveragesText =>
      'Für einige einfache Lebensmittel, die der BLS nicht enthält (zum Beispiel „Skyr Vanille“), zeigt die App typische Werte: den Median vieler in Deutschland verkaufter Produkte von Open Food Facts. Diese Werte stehen ebenfalls unter der Open Database License (ODbL).';

  @override
  String get aboutNotesTitle => 'Gut zu wissen';

  @override
  String get aboutPrivacyTitle => 'Datenschutz';

  @override
  String get aboutPrivacyText =>
      'Dein Tagebuch bleibt auf deinem Gerät. Online-Suchen und Barcodes gehen an Open Food Facts. KI-Funktionen senden ausgewählte Angaben mit deiner Zustimmung an Cloudflare und Anthropic. Die App prüft Abos separat.';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get statsThisWeek => 'Diese Woche';

  @override
  String statsWeekTitle(String week, String range) {
    return 'KW $week · $range';
  }

  @override
  String statsWeekTitleWithYear(String week, String year, String range) {
    return 'KW $week/$year · $range';
  }

  @override
  String statsRangeSameMonth(String first, String last, String month) {
    return '$first.–$last. $month';
  }

  @override
  String statsRangeTwoMonths(String first, String last) {
    return '$first – $last';
  }

  @override
  String get statsChartTitle => 'Kalorien pro Tag';

  @override
  String statsGoalLine(String goal) {
    return 'Linie: dein Tagesziel ($goal kcal)';
  }

  @override
  String statsDayKcal(String day, String kcal) {
    return '$day $kcal kcal';
  }

  @override
  String statsDayNoEntries(String day) {
    return '$day keine Einträge';
  }

  @override
  String statsDayKcalUnknown(String day) {
    return '$day kcal unbekannt';
  }

  @override
  String get statsAverageKcalTitle => 'Ø kcal pro Tag';

  @override
  String statsAverageKcalSemantics(String value) {
    return 'Durchschnitt: $value kcal pro Tag';
  }

  @override
  String get statsDaysLoggedTitle => 'Tage mit Einträgen';

  @override
  String get statsAverageMacrosTitle => 'Ø pro Tag';

  @override
  String statsAverageMacroSemantics(String nutrient, String value) {
    return 'Durchschnitt $nutrient: $value pro Tag';
  }

  @override
  String get statsAverageNote =>
      'Durchschnitte zählen nur die Tage mit Einträgen.';

  @override
  String get statsRangeWeek => 'Woche';

  @override
  String get statsRangeMonth => 'Monat';

  @override
  String get statsRangeQuarter => '3 Monate';

  @override
  String get statsThisMonth => 'Dieser Monat';

  @override
  String get statsLastQuarter => 'Letzte 3 Monate';

  @override
  String get statsPreviousPeriod => 'Früher';

  @override
  String get statsNextPeriod => 'Später';

  @override
  String get statsOnTrackTitle => 'Bist du auf Kurs?';

  @override
  String statsAveragePerDay(String kcal) {
    return 'Ø $kcal kcal pro Tag';
  }

  @override
  String statsBelowGoal(String kcal) {
    return '$kcal kcal unter deinem Ziel';
  }

  @override
  String statsAboveGoal(String kcal) {
    return '$kcal kcal über deinem Ziel';
  }

  @override
  String get statsAtGoal => 'Genau in deinem Ziel';

  @override
  String statsNoGoal(String kcal) {
    return 'Richtwert $kcal kcal. Mit einem eigenen Ziel siehst du hier, ob du auf Kurs bist.';
  }

  @override
  String get statsSetGoal => 'Ziel festlegen';

  @override
  String statsWeightLess(String kg) {
    return '≈ $kg kg weniger (geschätzt)';
  }

  @override
  String statsWeightMore(String kg) {
    return '≈ $kg kg mehr (geschätzt)';
  }

  @override
  String get statsWeightSame => 'Gewicht etwa gleich (geschätzt)';

  @override
  String get statsEstimateNote =>
      'Schätzung: 7.700 kcal ≈ 1 kg Körpergewicht, nur Tage mit Einträgen.';

  @override
  String get statsHealthTitle => 'Wie gesund isst du?';

  @override
  String get statsHealthAllGood => 'Alles im grünen Bereich – weiter so!';

  @override
  String statsHealthSummary(String good, String total) {
    return '$good von $total Punkten im grünen Bereich';
  }

  @override
  String get statsHealthTopicSugars => 'Zucker';

  @override
  String get statsHealthTopicSalt => 'Salz';

  @override
  String get statsHealthTopicSaturatedFat => 'Gesättigte Fette';

  @override
  String get statsHealthTopicFibre => 'Ballaststoffe';

  @override
  String get statsHealthTopicProtein => 'Eiweiß';

  @override
  String get statsHealthTopicMeals => 'Regelmäßige Mahlzeiten';

  @override
  String get statsHealthGood => 'gut';

  @override
  String get statsHealthABitHigh => 'etwas viel';

  @override
  String get statsHealthHigh => 'viel';

  @override
  String get statsHealthABitLow => 'etwas wenig';

  @override
  String get statsHealthLow => 'wenig';

  @override
  String get statsHealthUnknown => 'unbekannt';

  @override
  String statsAverageValue(String value) {
    return 'Ø $value';
  }

  @override
  String statsMealsPerDay(String value) {
    return 'Ø $value pro Tag';
  }

  @override
  String statsMealsTarget(String count) {
    return 'Richtwert $count Mahlzeiten';
  }

  @override
  String get statsTipSugars =>
      'Tipp: Süße Getränke und Süßigkeiten sind oft die größten Zuckerquellen.';

  @override
  String get statsTipSalt =>
      'Tipp: Brot, Wurst, Käse und Fertiggerichte bringen das meiste Salz.';

  @override
  String get statsTipSaturatedFat =>
      'Tipp: Butter, Wurst, Käse und Gebäck öfter durch Pflanzenöl, Nüsse oder Fisch ersetzen.';

  @override
  String get statsTipFibre =>
      'Tipp: Vollkorn, Hülsenfrüchte, Gemüse und Obst bringen Ballaststoffe.';

  @override
  String get statsTipProtein =>
      'Tipp: Quark, Skyr, Eier, Hülsenfrüchte, Fisch oder mageres Fleisch bringen Eiweiß.';

  @override
  String get statsTipMeals =>
      'Tipp: Regelmäßige Mahlzeiten helfen gegen Heißhunger.';

  @override
  String statsTipTopSource(String nutrient, String food) {
    return 'Am meisten $nutrient: $food';
  }

  @override
  String get statsHealthNote =>
      'Grobe Orientierung für Erwachsene nach EU-Richtwerten und DGE-Empfehlungen, keine medizinische Bewertung.';

  @override
  String get statsChartTitleWeeks => 'Ø Kalorien pro Tag, je Woche';

  @override
  String get statsTapDayHint => 'Tippe auf einen Tag für alle Nährwerte.';

  @override
  String get statsTapWeekHint => 'Tippe auf eine Woche, um sie zu öffnen.';

  @override
  String statsWeekBar(String week, String kcal) {
    return 'KW $week: Ø $kcal kcal';
  }

  @override
  String statsWeekBarEmpty(String week) {
    return 'KW $week: keine Einträge';
  }

  @override
  String get statsMealsTitle => 'Wann du deine Kalorien isst';

  @override
  String statsPercent(String value) {
    return '$value %';
  }

  @override
  String get statsTopFoodsTitle => 'Deine Top 5';

  @override
  String get statsTopFrequent => 'Am häufigsten';

  @override
  String get statsTopKcal => 'Meiste Kalorien';

  @override
  String statsTimes(String count) {
    return '$count×';
  }

  @override
  String get statsStreakTitle => 'Serie';

  @override
  String statsDaysLoggedOf(String count, String total) {
    return '$count von $total';
  }

  @override
  String get weightTitle => 'Gewicht';

  @override
  String get weightAdd => 'Gewicht eintragen';

  @override
  String get weightAddTitle => 'Gewicht eintragen';

  @override
  String get weightToday => 'Dein Gewicht heute';

  @override
  String get weightUnit => 'kg';

  @override
  String weightKg(String value) {
    return '$value kg';
  }

  @override
  String get weightInvalid =>
      'Bitte ein Gewicht zwischen 20 und 400 kg eingeben.';

  @override
  String get weightSaved => 'Gewicht gespeichert';

  @override
  String get weightLatest => 'Letzte Einträge';

  @override
  String weightDelete(String day) {
    return 'Eintrag vom $day löschen';
  }

  @override
  String get weightEmpty =>
      'Trag dein Gewicht ein, dann siehst du hier deinen Verlauf.';

  @override
  String weightLatestOn(String date) {
    return 'zuletzt am $date';
  }

  @override
  String weightChangeSince(String change, String date) {
    return '$change kg seit $date';
  }

  @override
  String weightToTarget(String diff, String target) {
    return 'Noch $diff kg bis zu deinem Ziel ($target kg)';
  }

  @override
  String weightTargetReached(String kg) {
    return 'Zielgewicht $kg kg erreicht';
  }

  @override
  String get weightNoneInPeriod =>
      'In diesem Zeitraum hast du kein Gewicht eingetragen.';

  @override
  String weightChartSemantics(String values) {
    return 'Gewichtsverlauf: $values';
  }

  @override
  String get weightTargetTitle => 'Zielgewicht';

  @override
  String get weightTargetText =>
      'Optional: Dein Zielgewicht erscheint als Linie im Gewichtsverlauf auf „Statistik“.';

  @override
  String get weightTargetRemove => 'Zielgewicht entfernen';

  @override
  String get profileTargetWeightNone => 'Nicht festgelegt';

  @override
  String statsWeightReal(String change, String kg) {
    return 'Gewicht $change kg (jetzt $kg kg)';
  }

  @override
  String get streakNone => 'Trag heute etwas ein, um eine Serie zu starten.';

  @override
  String get streakNewStarted => 'Neue Serie gestartet – weiter so!';

  @override
  String get streakTodayDone => 'Heute schon eingetragen – stark!';

  @override
  String get streakKeepGoing =>
      'Trag heute etwas ein, damit die Serie weiterläuft.';

  @override
  String streakWeekSemantics(String count) {
    return 'In den letzten 7 Tagen an $count Tagen eingetragen';
  }

  @override
  String get streakNote =>
      'Die Serie zählt, an wie vielen Tagen hintereinander du etwas einträgst – nicht, wie viel oder wenig du isst.';

  @override
  String get statsEmptyTitle => 'Keine Einträge in diesem Zeitraum';

  @override
  String get statsEmptyText =>
      'Sobald du etwas einträgst, siehst du hier deine Statistik.';

  @override
  String get photoTitle => 'KI-Foto';

  @override
  String get photoChooseTitle => 'Fotografier dein Essen';

  @override
  String get photoChooseText =>
      'Die KI schlägt vor, was auf dem Teller ist und wie viel. Du prüfst alles, bevor etwas eingetragen wird.';

  @override
  String get photoSentNote =>
      'Gesendet wird nur das Foto – verkleinert und ohne Ortsdaten.';

  @override
  String get photoTakePhoto => 'Foto aufnehmen';

  @override
  String get photoPickPhoto => 'Foto auswählen';

  @override
  String photoTarget(String meal, String day) {
    return 'Für: $meal · $day';
  }

  @override
  String get photoDemoBadge => 'Test-KI';

  @override
  String get photoDemoNote =>
      'Test-KI: Es wird nichts gesendet. Sie schaut dein Foto nicht an und zeigt immer dasselbe Beispiel.';

  @override
  String get labelTitle => 'Etikett lesen';

  @override
  String get labelChooseTitle => 'Fotografier die Nährwerttabelle';

  @override
  String get labelChooseText =>
      'Die KI liest die Werte ab und füllt das Formular für dich aus. Du prüfst alles, bevor du speicherst.';

  @override
  String get labelDemoNote =>
      'Test-KI: Es wird nichts gesendet. Sie schaut dein Foto nicht an und liest immer dasselbe Beispiel-Etikett.';

  @override
  String get labelReading => 'Die KI liest das Etikett …';

  @override
  String get labelFailureNoTable =>
      'Auf diesem Foto haben wir keine Nährwerttabelle erkannt. Fotografier die Tabelle gerade, scharf und ganz.';

  @override
  String get labelEnterManually => 'Selbst eingeben';

  @override
  String get labelUnavailableTitle =>
      'Foto vom Etikett gibt es in dieser Version noch nicht.';

  @override
  String get recipesLeftTitle => 'Heute noch offen';

  @override
  String recipesLeftValues(String kcal, String protein) {
    return '$kcal kcal · $protein g Eiweiß';
  }

  @override
  String recipesLeftKcalOnly(String kcal) {
    return '$kcal kcal';
  }

  @override
  String get recipesGoalReached =>
      'Dein Kalorienziel für heute ist erreicht. Die Rezepte bleiben trotzdem richtige Mahlzeiten.';

  @override
  String get recipesReferenceNote =>
      'Gerechnet mit dem Richtwert (2.000 kcal), bis du ein eigenes Ziel hast.';

  @override
  String get recipesMealLabel => 'Für';

  @override
  String recipesTarget(String kcal, String protein) {
    return 'Ein Rezept mit etwa $kcal kcal und mindestens $protein g Eiweiß.';
  }

  @override
  String recipesTargetKcalOnly(String kcal) {
    return 'Ein Rezept mit etwa $kcal kcal.';
  }

  @override
  String get recipesWishesLabel => 'Wünsche';

  @override
  String get recipesWishVegetarian => 'Vegetarisch';

  @override
  String get recipesWishQuick => 'Schnell';

  @override
  String get recipesWishHighProtein => 'Eiweißreich';

  @override
  String get recipesNoteLabel => 'Was hast du noch da? (optional)';

  @override
  String get recipesNoteHint => 'z. B. Reis, Eier, Paprika';

  @override
  String get recipesSuggest => '3 Rezepte vorschlagen';

  @override
  String get recipesSuggestAgain => '3 neue Rezepte vorschlagen';

  @override
  String recipesRemaining(String count, String limit) {
    return 'Heute noch $count von $limit Anfragen';
  }

  @override
  String recipesPerDay(String limit) {
    return '$limit Vorschläge pro Tag';
  }

  @override
  String get recipesPrivacy =>
      'Für die Vorschläge gehen dein Ziel, die offenen Werte, die Mahlzeit und deine Wünsche an den KI-Server. Unser Server speichert nichts davon.';

  @override
  String get recipesLoading => 'Die KI denkt sich Rezepte aus …';

  @override
  String get recipesLoadingHint => 'Das dauert bis zu einer Minute.';

  @override
  String get recipesIdeasTitle => 'Vorschläge';

  @override
  String get recipesSavedTitle => 'Gespeichert';

  @override
  String get recipesSavedEmpty =>
      'Noch keine Rezepte gespeichert. Öffne einen Vorschlag und tipp auf „Speichern“.';

  @override
  String get recipesErrorOffline =>
      'Du bist offline. Prüf deine Verbindung und versuch es nochmal.';

  @override
  String get recipesErrorServer =>
      'Das hat gerade nicht geklappt. Versuch es gleich nochmal.';

  @override
  String recipesErrorDailyLimit(String limit) {
    return 'Für heute sind alle $limit Vorschläge verbraucht. Morgen geht es weiter – deine gespeicherten Rezepte kannst du immer öffnen.';
  }

  @override
  String get recipesErrorNetworkLimit =>
      'In diesem Netzwerk sind für heute alle Vorschläge verbraucht. Versuch es morgen oder in einem anderen WLAN.';

  @override
  String get recipesErrorBudget =>
      'Die KI macht gerade Pause. Versuch es später nochmal.';

  @override
  String get recipesErrorNotPossible =>
      'Dazu fallen der KI keine Rezepte ein. Ändere deine Wünsche oder den Text.';

  @override
  String get recipesUnavailableTitle =>
      'Rezepte gibt es in dieser Version noch nicht.';

  @override
  String get recipesNoMeal =>
      'Alle Mahlzeiten sind ausgeblendet. Blende unter Profil → Mahlzeiten mindestens eine ein.';

  @override
  String get recipesDemoNote =>
      'Test-KI: Die Rezepte sind feste Beispiele, nicht für deinen Tag ausgedacht.';

  @override
  String recipeMinutes(String minutes) {
    return '$minutes Min.';
  }

  @override
  String recipeProtein(String value) {
    return '$value g Eiweiß';
  }

  @override
  String recipePortion(String grams) {
    return '1 Portion · $grams g';
  }

  @override
  String get recipePortionLabel => '1 Portion';

  @override
  String get recipeEstimateNote =>
      'Die Nährwerte hat die KI aus den Zutaten geschätzt.';

  @override
  String get recipeIngredientsTitle => 'Zutaten';

  @override
  String get recipeStepsTitle => 'Zubereitung';

  @override
  String get recipeCooked => 'Gekocht – eintragen';

  @override
  String get recipeSave => 'Speichern';

  @override
  String get recipeSaved => 'Gespeichert';

  @override
  String get recipeUnsaved => 'Nicht mehr gespeichert';

  @override
  String get recipeGone => 'Dieses Rezept ist nicht mehr da.';

  @override
  String get photoThumbnail => 'Dein Foto';

  @override
  String get photoAnalysing => 'Die KI schaut sich dein Foto an …';

  @override
  String get photoScanFoods => 'Erkenne Lebensmittel …';

  @override
  String get photoScanAmounts => 'Schätze Mengen …';

  @override
  String get photoScanNutrients => 'Berechne Nährwerte …';

  @override
  String get photoUnavailableTitle =>
      'KI-Foto gibt es in dieser Version noch nicht.';

  @override
  String get photoUnavailableText =>
      'Such dein Essen einfach in der Liste oder scanne den Barcode.';

  @override
  String get photoFailureOffline =>
      'Du bist offline. Für KI-Foto brauchst du Internet.';

  @override
  String get photoFailureTimeout =>
      'Die Auswertung hat zu lange gedauert. Versuch es gleich noch mal.';

  @override
  String photoFailureDailyLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Du hast heute schon $count Fotos auswerten lassen. Morgen geht\'s weiter.',
      one:
          'Du hast heute schon 1 Foto auswerten lassen. Morgen geht\'s weiter.',
    );
    return '$_temp0';
  }

  @override
  String get photoFailureBudget =>
      'KI-Foto ist diesen Monat nicht mehr verfügbar.';

  @override
  String get photoFailureNotFood =>
      'Auf diesem Foto haben wir kein Essen erkannt. Versuch es mit einem anderen Foto.';

  @override
  String get photoFailureUnreadable =>
      'Dieses Foto können wir nicht lesen. Nimm bitte ein anderes.';

  @override
  String get photoFailureServer =>
      'Bei der Auswertung ist etwas schiefgelaufen. Versuch es später noch mal.';

  @override
  String get photoFailureCameraDenied =>
      'Die App darf die Kamera nicht benutzen. Du kannst das in den Einstellungen deines Telefons erlauben.';

  @override
  String get photoFailurePhotosDenied =>
      'Die App darf deine Fotos nicht öffnen. Du kannst das in den Einstellungen deines Telefons erlauben.';

  @override
  String get photoFailureNoCamera =>
      'Hier gibt es keine Kamera. Wähl stattdessen ein Foto aus.';

  @override
  String get photoAnotherPhoto => 'Anderes Foto';

  @override
  String get photoSearchInstead => 'Lebensmittel suchen';

  @override
  String get photoReviewTitle => 'Vorschläge prüfen';

  @override
  String get photoReviewHint =>
      'Die KI schätzt – prüf die Mengen, bevor du hinzufügst.';

  @override
  String photoRecognizedAs(String name) {
    return 'Erkannt: $name';
  }

  @override
  String photoConfidence(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'low': 'Sicherheit niedrig',
      'medium': 'Sicherheit mittel',
      'high': 'Sicherheit hoch',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get photoNoMatch => 'Kein passendes Lebensmittel gefunden';

  @override
  String get photoChooseFood => 'Lebensmittel wählen';

  @override
  String get photoChangeFood => 'Anderes Lebensmittel wählen';

  @override
  String photoEstimateRange(String range) {
    return 'KI-Schätzung: $range';
  }

  @override
  String photoRemoveRow(String name) {
    return '$name entfernen';
  }

  @override
  String get photoAddRow => 'Lebensmittel hinzufügen';

  @override
  String photoTotal(String kcal) {
    return 'Zusammen: $kcal';
  }

  @override
  String get photoFixRowsHint =>
      'Wähl für jede Zeile ein Lebensmittel und eine gültige Menge – oder entferne die Zeile.';

  @override
  String photoAddEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge hinzufügen',
      one: '1 Eintrag hinzufügen',
      zero: 'Nichts hinzuzufügen',
    );
    return '$_temp0';
  }

  @override
  String photoEntriesAdded(int count, String slot, String meal) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge',
      one: '1 Eintrag',
    );
    String _temp1 = intl.Intl.selectLogic(slot, {
      'breakfast': 'zum Frühstück',
      'lunch': 'zum Mittagessen',
      'dinner': 'zum Abendessen',
      'snacks': 'zu den Snacks',
      'other': 'zu $meal',
    });
    return '$_temp0 $_temp1 hinzugefügt';
  }

  @override
  String photoRemainingToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Heute noch $count KI-Fotos übrig',
      one: 'Heute noch 1 KI-Foto übrig',
      zero: 'Heute keine KI-Fotos mehr übrig',
    );
    return '$_temp0';
  }

  @override
  String get aiConsentHeader => 'KI-Funktionen';

  @override
  String get photoConsentTitle => 'KI-Funktionen erlauben?';

  @override
  String get photoConsentIntro =>
      'KI-Foto, Etikett lesen, „Mit KI schätzen“ und Rezepte nutzen eine KI: Sie erkennt Essen auf Fotos, schätzt Nährwerte und schlägt Rezepte vor.';

  @override
  String get photoConsentWhatTitle => 'Was gesendet wird';

  @override
  String get photoConsentWhatText =>
      'Nur, was die jeweilige Funktion braucht: das Foto (verkleinert, ohne Ortsdaten), den Suchbegriff oder deinen Rezeptwunsch (Mahlzeit, Kalorien, Eiweiß, dein Ziel und deine Notiz).';

  @override
  String get photoConsentWhoTitle => 'An wen';

  @override
  String get photoConsentWhoText =>
      'Unser Server bei Cloudflare verarbeitet die Anfrage und leitet sie zur Auswertung an Anthropic (Claude) weiter.';

  @override
  String get photoConsentNotTitle => 'Was nicht gesendet wird';

  @override
  String get photoConsentNotText =>
      'Die App sendet keine vollständigen Tagebucheinträge, kein Gewicht und kein Alter. Lass persönliche Angaben in Fotos und Freitext weg.';

  @override
  String get photoConsentEstimateTitle => 'Nur Schätzungen';

  @override
  String get photoConsentEstimateText =>
      'Die KI kann sich irren. Du prüfst jeden Vorschlag, bevor etwas eingetragen wird.';

  @override
  String get photoConsentWithdrawTitle => 'Jederzeit widerrufbar';

  @override
  String get photoConsentWithdrawText =>
      'Du kannst die Erlaubnis jederzeit im Profil unter „KI-Funktionen erlaubt“ zurücknehmen.';

  @override
  String get photoConsentAllow => 'Erlauben';

  @override
  String get photoConsentNotNow => 'Nicht jetzt';

  @override
  String get profilePhotoConsent => 'KI-Funktionen erlaubt';

  @override
  String get profilePhotoConsentOn =>
      'Fotos, Suchbegriffe und Rezeptwünsche gehen an den KI-Server.';

  @override
  String get profilePhotoConsentOff =>
      'Aus – es wird nichts an die KI gesendet.';

  @override
  String get profilePhotoConsentWithdrawn =>
      'KI-Funktionen sind aus. Es wird nichts mehr an die KI gesendet.';

  @override
  String get aboutPrivacyPhotoText =>
      'KI-Foto: Nur wenn du es erlaubst, geht das Foto deiner Mahlzeit – verkleinert und ohne Ortsdaten – an den KI-Server der App, damit das Essen erkannt wird. Tagebuch-Daten werden nie gesendet.';

  @override
  String get photoDemoReviewNote =>
      'Test-KI: Sie schaut dein Foto nicht an und zeigt immer dasselbe Beispiel.';

  @override
  String get aiEstimateLabel => 'KI-Schätzung';

  @override
  String get photoUseAiEstimate => 'KI-Schätzung verwenden';

  @override
  String get ratingAiEstimate =>
      'Für KI-Schätzungen gibt es keine Ampel-Bewertung – die Werte sind nur geschätzt.';

  @override
  String get profileReminders => 'Erinnerungen';

  @override
  String get profileRemindersOn => 'An';

  @override
  String get profileRemindersOff => 'Aus';

  @override
  String get remindersTitle => 'Erinnerungen';

  @override
  String get remindersMasterTitle => 'Erinnerungen';

  @override
  String get remindersMasterText =>
      'Kurze Hinweise der App. Sie werden nur auf deinem Handy geplant – nichts wird verschickt.';

  @override
  String get remindersMealsTitle => 'Mahlzeit vergessen?';

  @override
  String get remindersMealsText =>
      'Nur wenn für die Mahlzeit an dem Tag noch nichts eingetragen ist.';

  @override
  String remindersMealAt(String time) {
    return 'um $time';
  }

  @override
  String get remindersMealOff => 'Keine Erinnerung';

  @override
  String remindersMealSwitch(String meal) {
    return 'Erinnerung für $meal';
  }

  @override
  String get remindersEveningTitle => 'Abend-Erinnerung';

  @override
  String get remindersEveningText =>
      'Jeden Abend: deinen Tag vollständig eintragen.';

  @override
  String get remindersWeeklyTitle => 'Wochenrückblick';

  @override
  String get remindersWeeklyText => 'Sonntags: deine Woche in der Statistik.';

  @override
  String get remindersGoalTitle => 'Ziel erreicht';

  @override
  String get remindersGoalText =>
      'Wenn du dein Kalorien- oder Eiweißziel für heute erreichst.';

  @override
  String get remindersGoalNeedsGoal =>
      'Funktioniert nur mit deinem eigenen Tagesziel.';

  @override
  String get remindersTime => 'Uhrzeit';

  @override
  String get remindersDeniedTitle => 'Mitteilungen sind aus';

  @override
  String get remindersDeniedIos =>
      'Mealtrack AI darf dir gerade keine Mitteilungen schicken. Du kannst sie in den iPhone-Einstellungen erlauben: Apps → Mealtrack AI → Mitteilungen → „Mitteilungen erlauben“.';

  @override
  String get remindersDeniedAndroid =>
      'Mealtrack AI darf dir gerade keine Mitteilungen schicken. Du kannst sie in den Einstellungen deines Handys erlauben: Apps → Mealtrack AI → Benachrichtigungen.';

  @override
  String get remindersOpenSettings => 'Einstellungen öffnen';

  @override
  String get remindersEnabledSnack =>
      'Erinnerungen sind an. Im Profil kannst du sie anpassen.';

  @override
  String get todayRemindersCardTitle => 'Erinnerungen einschalten?';

  @override
  String get todayRemindersCardText =>
      'Ein kurzer Hinweis, wenn eine Mahlzeit noch fehlt – und sonntags dein Wochenrückblick.';

  @override
  String get todayRemindersCardButton => 'Einschalten';

  @override
  String notificationMealTitle(String meal) {
    return '$meal schon eingetragen?';
  }

  @override
  String notificationMealBody(String slot, String meal) {
    String _temp0 = intl.Intl.selectLogic(slot, {
      'breakfast': 'Für dein Frühstück ist heute noch nichts eingetragen – tippe hier zum Nachtragen.',
      'lunch': 'Für dein Mittagessen ist heute noch nichts eingetragen – tippe hier zum Nachtragen.',
      'dinner': 'Für dein Abendessen ist heute noch nichts eingetragen – tippe hier zum Nachtragen.',
      'snacks': 'Für deine Snacks ist heute noch nichts eingetragen – tippe hier zum Nachtragen.',
      'other':
          'Für „$meal“ ist heute noch nichts eingetragen – tippe hier zum Nachtragen.',
    });
    return '$_temp0';
  }

  @override
  String get notificationEveningTitle => 'Alles eingetragen?';

  @override
  String get notificationEveningBody =>
      'Denk dran, deinen Tag vollständig einzutragen.';

  @override
  String get notificationWeeklyTitle => 'Dein Wochenrückblick';

  @override
  String get notificationWeeklyBody =>
      'Deine Woche ist fertig – schau dir deine Statistik an.';

  @override
  String get notificationGoalKcalTitle => 'Kalorienziel erreicht';

  @override
  String get notificationGoalKcalBody =>
      'Du hast dein Kalorienziel für heute erreicht.';

  @override
  String get notificationGoalProteinTitle => 'Eiweißziel geschafft!';

  @override
  String get notificationGoalProteinBody =>
      'Super – du hast dein Eiweißziel für heute erreicht.';

  @override
  String get notificationChannelReminders => 'Erinnerungen';

  @override
  String get notificationChannelRemindersText =>
      'Mahlzeiten, Abend und Wochenrückblick';

  @override
  String get notificationChannelGoals => 'Ziel erreicht';

  @override
  String get notificationChannelGoalsText => 'Wenn du ein Tagesziel erreichst';

  @override
  String get profileLiveActivity => 'Live-Aktivität';

  @override
  String get profileLiveActivityText =>
      'Zeigt Kalorien, Makros und laufende Fastenzeiten auf dem Sperrbildschirm und in der Dynamic Island.';

  @override
  String get profileLiveActivityDisabled =>
      'In den iOS-Einstellungen ausgeschaltet: Mealtrack AI → Live-Aktivitäten';

  @override
  String liveActivityLeft(String kcal) {
    return '$kcal kcal übrig';
  }

  @override
  String liveActivityOver(String kcal) {
    return '$kcal kcal über dem Ziel';
  }

  @override
  String liveActivityEaten(String kcal) {
    return '$kcal kcal gegessen';
  }

  @override
  String liveActivityOfGoal(String eaten, String goal) {
    return '$eaten von $goal kcal';
  }

  @override
  String get liveActivityStale => 'Öffne die App für heute';

  @override
  String get searchCheckedValues => 'geprüfte Werte';

  @override
  String get estimatePromptTitle => 'Nicht das Richtige dabei?';

  @override
  String estimateChainTitle(String chain) {
    return 'Etwas von $chain?';
  }

  @override
  String get estimateChainText =>
      'Die KI kennt viele Produkte der Kette. Die Werte sind Schätzungen, prüf sie kurz.';

  @override
  String get estimateButton => 'Mit KI schätzen';

  @override
  String get estimatePrivacyNote =>
      'Dein Suchbegriff geht dafür an den KI-Server.';

  @override
  String get estimateSectionTitle => 'KI-Schätzung';

  @override
  String get estimateLoading => 'Die KI schätzt typische Varianten …';

  @override
  String get estimateResultNote =>
      'Von der KI geschätzt – die Werte können deutlich abweichen. Tippe auf eine Variante, um sie zu öffnen.';

  @override
  String get estimateFailureOffline =>
      'Du bist offline. Für die KI-Schätzung brauchst du Internet.';

  @override
  String estimateFailureDailyLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Für heute sind die KI-Schätzungen aufgebraucht ($count pro Tag). Morgen geht\'s weiter.',
      one: 'Für heute sind die KI-Schätzungen aufgebraucht (1 pro Tag). Morgen geht\'s weiter.',
    );
    return '$_temp0';
  }

  @override
  String get estimateFailureNetworkLimit =>
      'Über dieses Netzwerk kamen heute schon sehr viele KI-Schätzungen. Versuch es morgen wieder oder über ein anderes Netz, z. B. mobile Daten.';

  @override
  String get estimateFailureBudget =>
      'Die KI-Schätzung ist diesen Monat nicht mehr verfügbar.';

  @override
  String get estimateFailureNotFood =>
      'Dazu kann die KI nichts schätzen – ist das ein Lebensmittel oder Getränk?';

  @override
  String get estimateFailureServer =>
      'Bei der KI-Schätzung ist etwas schiefgelaufen. Versuch es gleich noch mal.';

  @override
  String statsVsPrevious(String difference, String kcal, String range) {
    String _temp0 = intl.Intl.selectLogic(difference, {
      'less': '$kcal kcal weniger pro Tag als ',
      'more': '$kcal kcal mehr pro Tag als ',
      'other': 'Gleich viel wie ',
    });
    String _temp1 = intl.Intl.selectLogic(range, {
      'week': 'letzte Woche',
      'month': 'letzten Monat',
      'other': 'in den 3 Monaten davor',
    });
    return '$_temp0$_temp1';
  }

  @override
  String statsStreakValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String statsDaysNearGoal(String count, String total) {
    return '$count von $total Tagen im Zielbereich (±10 %)';
  }

  @override
  String statsProteinDays(String count, String total, String grams) {
    return '$count von $total Tagen mit mind. $grams g Eiweiß';
  }

  @override
  String streakSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Serie: $count Tage am Stück',
      one: 'Serie: 1 Tag am Stück',
    );
    return '$_temp0';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage am Stück',
      one: '1 Tag am Stück',
      zero: 'Noch keine Serie',
    );
    return '$_temp0';
  }

  @override
  String streakRecord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rekord: $count Tage',
      one: 'Rekord: 1 Tag',
      zero: 'Rekord: noch keiner',
    );
    return '$_temp0';
  }

  @override
  String streakMilestoneTitle(int count) {
    return '$count Tage am Stück – stark!';
  }

  @override
  String streakMilestoneText(int count) {
    return 'Du hast $count Tage hintereinander eingetragen.';
  }

  @override
  String fastingTitle(String plan) {
    return 'Fasten · $plan';
  }

  @override
  String get fastingIdleHint => 'Starte nach der letzten Mahlzeit des Tages.';

  @override
  String get fastingStart => 'Fasten starten';

  @override
  String get fastingEnd => 'Fasten beenden';

  @override
  String fastingRemaining(String time) {
    return 'noch $time';
  }

  @override
  String fastingElapsed(String time) {
    return '$time gefastet';
  }

  @override
  String fastingGoalAt(String time) {
    return 'Ziel um $time';
  }

  @override
  String fastingGoalTomorrowAt(String time) {
    return 'Ziel morgen um $time';
  }

  @override
  String get fastingDone => 'Geschafft!';

  @override
  String fastingDoneSince(String time) {
    return 'Dein Fastenzeitraum endete um $time.';
  }

  @override
  String fastingStartedAt(String time) {
    return 'Beginn $time';
  }

  @override
  String get fastingChangeStart => 'Beginn ändern';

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
  String get fastingSettingsTitle => 'Fasten einstellen';

  @override
  String get fastingPlanLabel => 'Plan';

  @override
  String fastingPlanText(int fast, int eat) {
    return '$fast Stunden fasten, $eat Stunden essen.';
  }

  @override
  String get fastingPlanHint =>
      '16:8 ist der übliche Anfang. Beim Fasten sind Wasser, ungesüßter Tee und schwarzer Kaffee erlaubt.';

  @override
  String get fastingWhoNot => 'Für wen Fasten nicht geeignet ist';

  @override
  String get fastingHintTitle => 'Bevor du fastest';

  @override
  String get fastingHintIntro =>
      'Intervallfasten ist nicht für alle geeignet. Bitte faste nicht, wenn du …';

  @override
  String get fastingHintItems =>
      'schwanger bist oder stillst\njünger als 18 bist\neine Essstörung hast oder hattest\nUntergewicht hast\nDiabetes mit Insulin oder zuckersenkenden Tabletten behandelst';

  @override
  String get fastingHintDoctor =>
      'Wenn du krank bist oder regelmäßig Medikamente nimmst, frag vorher deine Ärztin oder deinen Arzt.';

  @override
  String get fastingHintConfirm => 'Ich bin mindestens 18 und möchte starten';

  @override
  String fastingEndedEarly(String time) {
    return 'Fasten beendet nach $time.';
  }

  @override
  String fastingEndedDone(String time) {
    return 'Stark – $time gefastet!';
  }

  @override
  String fastingPromptRunning(String time) {
    return 'Du fastest noch ($time übrig). Fasten beenden?';
  }

  @override
  String get fastingPromptDone => 'Fastenziel erreicht. Fasten jetzt beenden?';

  @override
  String get fastingPromptAction => 'Beenden';

  @override
  String get notificationFastingDoneTitle => 'Fasten geschafft';

  @override
  String notificationFastingDoneBody(int hours) {
    return 'Dein Fastenzeitraum von $hours Stunden ist beendet.';
  }

  @override
  String get notificationChannelFasting => 'Fasten';

  @override
  String get notificationChannelFastingText =>
      'Wenn deine Fastenzeit vorbei ist';

  @override
  String fastingPlannedHeadline(String time) {
    return 'beginnt um $time';
  }

  @override
  String fastingPlannedIn(String time) {
    return 'in $time';
  }

  @override
  String fastingStartToday(String time) {
    return 'Beginn heute $time';
  }

  @override
  String fastingStartYesterday(String time) {
    return 'Beginn gestern $time';
  }

  @override
  String fastingLiveActivityPlanned(String start, String end) {
    return 'Beginn $start · Ziel $end';
  }

  @override
  String get appearanceDarkStyle => 'Dunkles Design';

  @override
  String get appearanceDarkStyleHint => 'Gilt, wenn die App dunkel ist.';

  @override
  String get darkStyleGlass => 'Glas & Foto';

  @override
  String get darkStyleColorful => 'Farbige Karten';

  @override
  String get darkStyleSky => 'Abendhimmel';

  @override
  String darkStyleSelected(String name) {
    return '$name, ausgewählt';
  }

  @override
  String get onboardingSkip => 'Überspringen';

  @override
  String get onboardingNext => 'Weiter';

  @override
  String get onboardingBack => 'Zurück';

  @override
  String get onboardingStart => 'Los geht\'s';

  @override
  String get onboardingWelcomeTitle => 'Schön, dass du da bist!';

  @override
  String get onboardingWelcomeText =>
      'Ein paar kurze Fragen, dann rechnen wir dein Tagesziel aus. Das dauert etwa eine Minute.';

  @override
  String get onboardingFoodTomatoes => 'Tomaten';

  @override
  String get onboardingFoodChickpeas => 'Kichererbsen';

  @override
  String get onboardingFoodSweetPotato => 'Süßkartoffel';

  @override
  String get onboardingFoodAvocado => 'Avocado';

  @override
  String get onboardingWelcomePhotoTitle => 'Foto machen';

  @override
  String get onboardingWelcomePhotoText => 'Die KI schätzt die Kalorien';

  @override
  String get onboardingWelcomeScanTitle => 'Produkt scannen';

  @override
  String get onboardingWelcomeScanText => 'Mit Ampel auf einen Blick';

  @override
  String get onboardingWelcomeGoalTitle => 'Dein Tagesziel';

  @override
  String get onboardingWelcomeGoalText => 'In einer Minute ausgerechnet';

  @override
  String get onboardingDirectionTitle => 'Was ist dein Ziel?';

  @override
  String get onboardingLose => 'Abnehmen';

  @override
  String get onboardingMaintain => 'Gewicht halten';

  @override
  String get onboardingGain => 'Zunehmen';

  @override
  String get onboardingSexTitle => 'Dein Geschlecht';

  @override
  String get onboardingSexText =>
      'Dein Körper verbraucht je nach Geschlecht etwas mehr oder weniger Energie.';

  @override
  String get onboardingAgeTitle => 'Wie alt bist du?';

  @override
  String onboardingYears(int years) {
    return '$years Jahre';
  }

  @override
  String get onboardingHeightTitle => 'Wie groß bist du?';

  @override
  String get onboardingWeightTitle => 'Wie viel wiegst du?';

  @override
  String get onboardingTargetTitle => 'Was ist dein Wunschgewicht?';

  @override
  String get onboardingTargetUnknown => 'Weiß ich noch nicht';

  @override
  String onboardingTargetDifference(String kg) {
    return '$kg weniger als jetzt';
  }

  @override
  String onboardingTargetMore(String kg) {
    return '$kg mehr als jetzt';
  }

  @override
  String get onboardingPaceTitle => 'Wie schnell möchtest du abnehmen?';

  @override
  String get onboardingPaceSlow => 'Gemütlich';

  @override
  String get onboardingPaceSlowText =>
      '0,25 kg pro Woche – schont deine Muskeln am meisten';

  @override
  String get onboardingPaceFast => 'Zügig';

  @override
  String get onboardingPaceFastText => '0,5 kg pro Woche';

  @override
  String onboardingEta(String when) {
    return 'Dein Ziel erreichst du etwa $when.';
  }

  @override
  String get onboardingTrainingTitle => 'Machst du Krafttraining?';

  @override
  String get onboardingTrainingText =>
      'Mit Gewichten oder dem eigenen Körper. Davon hängt ab, wie viel Eiweiß du brauchst.';

  @override
  String get onboardingTrainingNone => 'Nein';

  @override
  String get onboardingTrainingSometimes => 'Ab und zu';

  @override
  String get onboardingTrainingSometimesText => 'etwa 1× pro Woche';

  @override
  String get onboardingTrainingRegularly => 'Regelmäßig';

  @override
  String get onboardingTrainingRegularlyText => '2× pro Woche oder mehr';

  @override
  String get onboardingActivityTitle => 'Wie aktiv ist dein Alltag?';

  @override
  String get onboardingDesignTitle => 'Wie soll deine App aussehen?';

  @override
  String get onboardingDesignText =>
      'Tipp ein Design an – die App zeigt es sofort.';

  @override
  String get onboardingDesignLater =>
      'Du kannst das später jederzeit in den Einstellungen ändern.';

  @override
  String get onboardingDesignLight => 'Hell';

  @override
  String get onboardingRemindersTitle => 'Sollen wir dich erinnern?';

  @override
  String get onboardingRemindersText =>
      'Ein kurzer Hinweis, wenn eine Mahlzeit noch fehlt – und sonntags dein Wochenrückblick. Du kannst es jederzeit abschalten.';

  @override
  String get onboardingRemindersYes => 'Ja, erinnere mich';

  @override
  String get onboardingRemindersLater => 'Später';

  @override
  String get onboardingBuildingTitle => 'Dein Plan wird erstellt …';

  @override
  String get onboardingBuildingBmr => 'Grundumsatz berechnet';

  @override
  String get onboardingBuildingKcal => 'Kalorienziel festgelegt';

  @override
  String get onboardingBuildingMacros =>
      'Eiweiß, Kohlenhydrate und Fett angepasst';

  @override
  String get onboardingResultTitle => 'Dein Tagesziel';

  @override
  String get onboardingResultKcal => 'kcal pro Tag';

  @override
  String get onboardingResultText =>
      'Du kannst es jederzeit im Profil anpassen.';

  @override
  String get onboardingRedo => 'Ziel neu berechnen';

  @override
  String get onboardingRedoText => 'Die Fragen vom Start noch einmal';

  @override
  String get productPhotoAdd => 'Foto hinzufügen';

  @override
  String get productPhotoTermsTitle => 'Dein Foto wird öffentlich';

  @override
  String get productPhotoTermsPublic =>
      'Das Foto kommt zu Open Food Facts, einer freien Lebensmittel-Datenbank. Dort sehen es alle, auch in anderen Apps (Lizenz CC BY-SA).';

  @override
  String get productPhotoTermsPack =>
      'Fotografiere nur die Packung – keine Personen, nichts Privates im Hintergrund.';

  @override
  String get productPhotoTermsCheck =>
      'Die KI prüft vorher, ob es genau dieses Produkt ist. Passt es nicht, wird nichts hochgeladen.';

  @override
  String get productPhotoTermsAccept => 'Verstanden';

  @override
  String get productPhotoChooseTitle => 'Vorderseite der Packung';

  @override
  String get productPhotoChooseText =>
      'Halte die Packung gerade und hell, sodass Marke und Sorte gut zu lesen sind.';

  @override
  String get productPhotoDemoNote => 'Test-KI: Es wird nichts hochgeladen.';

  @override
  String get productPhotoChecking =>
      'Die KI prüft, ob es das richtige Produkt ist …';

  @override
  String get productPhotoStepRead => 'Lese die Packung …';

  @override
  String get productPhotoStepCompare => 'Vergleiche mit dem Produkt …';

  @override
  String get productPhotoStepUpload => 'Lade zu Open Food Facts hoch …';

  @override
  String get productPhotoDoneTitle =>
      'Danke! Dein Foto ist jetzt bei Open Food Facts.';

  @override
  String get productPhotoDoneDemo =>
      'Test-KI: Das Foto wurde geprüft, aber nicht hochgeladen.';

  @override
  String get productPhotoDone => 'Fertig';

  @override
  String productPhotoWrongProduct(String seen, String product) {
    return 'Auf dem Foto ist „$seen“ zu sehen, nicht „$product“. Bitte fotografiere genau dieses Produkt.';
  }

  @override
  String productPhotoWrongProductUnknown(String product) {
    return 'Das sieht nach einem anderen Produkt aus. Bitte fotografiere genau „$product“.';
  }

  @override
  String get productPhotoNoPackage =>
      'Auf dem Foto ist keine Packung gut zu lesen. Fotografiere die Vorderseite gerade und hell.';

  @override
  String get productPhotoFace =>
      'Auf dem Foto ist eine Person zu sehen. Fotografiere bitte nur die Packung.';

  @override
  String get productPhotoAlreadyThere =>
      'Für dieses Produkt gibt es inzwischen schon ein Foto.';

  @override
  String get productPhotoUnknown =>
      'Dieses Produkt gibt es bei Open Food Facts nicht.';

  @override
  String get productPhotoBack => 'Zurück zum Produkt';

  @override
  String get productPhotoAddShort => 'Foto';

  @override
  String get aboutFoodPicturesText =>
      'Die Bilder der einfachen Lebensmittel (zum Beispiel „Brötchen“) sind mit KI erstellte Beispielbilder, keine Fotos der echten Produkte.';

  @override
  String get aiProRequired =>
      'Deine Gratis-KI-Aktionen sind aufgebraucht. Mit Mealtrack AI Pro geht\'s weiter.';

  @override
  String get proGetPro => 'Mealtrack AI Pro holen';

  @override
  String get proTitle => 'Mealtrack AI Pro';

  @override
  String get proTagline => 'Alle KI-Funktionen, jeden Tag.';

  @override
  String get proBenefitPhoto =>
      'KI-Foto: Mahlzeit fotografieren, Kalorien sehen';

  @override
  String get proBenefitLabel => 'Nährwerte vom Etikett lesen lassen';

  @override
  String get proBenefitEstimate =>
      'Mit KI schätzen, wenn die Suche nichts findet';

  @override
  String get proBenefitRecipes => 'Rezept-Ideen, die zu deinem Tag passen';

  @override
  String proFairUse(int photos, int estimates, int recipes, int devices) {
    return 'Faire Nutzung: bis zu $photos Fotos, $estimates Schätzungen und $recipes Rezept-Anfragen pro Tag, zusammen auf bis zu $devices Geräten.';
  }

  @override
  String get proPlanYearly => 'Jährlich';

  @override
  String get proPlanMonthly => 'Monatlich';

  @override
  String proPerYear(Object price) {
    return '$price / Jahr';
  }

  @override
  String proPerMonth(Object price) {
    return '$price / Monat';
  }

  @override
  String get proTrialBadge => '7 Tage gratis';

  @override
  String get proStartTrial => '7 Tage gratis testen';

  @override
  String get proBuy => 'Pro holen';

  @override
  String proTrialTerms(Object price) {
    return '7 Tage gratis, danach $price pro Jahr.';
  }

  @override
  String get proRenewal =>
      'Das Abo verlängert sich automatisch zum gleichen Preis, wenn du es nicht spätestens 24 Stunden vor Ende des Zeitraums kündigst. Kündigen kannst du jederzeit in den Einstellungen deines iPhones (dein Name → Abonnements). Bezahlt wird über deine Apple-ID.';

  @override
  String get proRestore => 'Kauf wiederherstellen';

  @override
  String get proRedeemCode => 'Code einlösen';

  @override
  String get proTermsLink => 'Nutzungsbedingungen (EULA)';

  @override
  String get proPrivacyLink => 'Datenschutzerklärung';

  @override
  String get proPending =>
      'Der Kauf wartet noch auf Bestätigung (zum Beispiel „Kaufen anfragen“). Pro wird frei, sobald er bestätigt ist.';

  @override
  String get proPurchaseFailed =>
      'Der Kauf hat nicht geklappt. Versuch es bitte noch mal.';

  @override
  String get proActivating => 'Pro wird freigeschaltet …';

  @override
  String get proOfflineAfterPurchase =>
      'Dein Kauf ist bei Apple angekommen. Pro wird frei, sobald die App den Server wieder erreicht.';

  @override
  String proTooManyDevices(Object count) {
    return 'Dein Abo wird schon auf $count anderen Geräten genutzt. Ein Gerät gibt seinen Platz frei, wenn es 30 Tage lang nicht genutzt wurde.';
  }

  @override
  String get proNothingToRestore =>
      'Wir haben kein aktives Abo zu deiner Apple-ID gefunden.';

  @override
  String get proStoreUnavailable =>
      'Der App Store ist gerade nicht erreichbar. Versuch es später noch mal.';

  @override
  String get proThanks => 'Danke! Mealtrack AI Pro ist jetzt aktiv.';

  @override
  String get proActiveTitle => 'Mealtrack AI Pro ist aktiv';

  @override
  String proActiveUntil(Object date) {
    return 'Aktueller Zeitraum bis $date';
  }

  @override
  String get proManage => 'Abo verwalten';

  @override
  String profileProFree(num count, Object total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count von $total KI-Aktionen gratis',
      one: 'Noch 1 von $total KI-Aktionen gratis',
      zero: 'Gratis-KI-Aktionen aufgebraucht',
    );
    return '$_temp0';
  }

  @override
  String profileProUntil(Object date) {
    return 'Pro bis $date';
  }

  @override
  String get profileProUnknown => 'Alle KI-Funktionen freischalten';

  @override
  String get proOffline => 'Keine Verbindung. Versuch es gleich noch mal.';

  @override
  String get remindersTipsTitle => 'Tipps zu deinem Tag';

  @override
  String get remindersTipsText =>
      'Wenn du bei Fett, Zucker, Salz oder Kalorien fast am Tageswert bist, und vor dem Mittagessen nach einem kräftigen Morgen.';

  @override
  String get notificationChannelTips => 'Tipps zu deinem Tag';

  @override
  String get notificationChannelTipsText =>
      'Hinweise zu Fett, Zucker, Salz und Kalorien';

  @override
  String get notificationLimitKcalTitle => 'Fast am Kalorienziel';

  @override
  String notificationLimitKcalBody(Object kcal) {
    return 'Noch $kcal kcal für heute übrig.';
  }

  @override
  String get notificationLimitFatTitle => 'Achte auf dein Fett';

  @override
  String notificationLimitFatLeft(String left, String goal) {
    return 'Noch $left g bis zu deinen $goal g Fett heute.';
  }

  @override
  String notificationLimitFatReached(Object goal) {
    return 'Dein Ziel von $goal g Fett ist für heute erreicht.';
  }

  @override
  String get notificationLimitSugarsTitle => 'Achte auf deinen Zucker';

  @override
  String notificationLimitSugarsLeft(String left, String goal) {
    return 'Noch $left g bis zum Richtwert von $goal g Zucker am Tag.';
  }

  @override
  String notificationLimitSugarsReached(Object goal) {
    return 'Du hast den Richtwert von $goal g Zucker für heute erreicht.';
  }

  @override
  String get notificationLimitSaltTitle => 'Achte auf dein Salz';

  @override
  String notificationLimitSaltLeft(String left, String goal) {
    return 'Noch $left g bis zum Richtwert von $goal g Salz am Tag.';
  }

  @override
  String notificationLimitSaltReached(Object goal) {
    return 'Du hast den Richtwert von $goal g Salz für heute erreicht.';
  }

  @override
  String get notificationBigMorningTitle => 'Kräftiger Start in den Tag';

  @override
  String notificationBigMorningBody(String eaten, String left) {
    return 'Bis jetzt $eaten kcal – für den Rest des Tages bleiben dir $left kcal.';
  }

  @override
  String notificationBigMorningAllEaten(Object eaten) {
    return 'Bis jetzt $eaten kcal – damit ist dein Tagesziel schon erreicht. Leichte Mahlzeiten passen heute gut.';
  }

  @override
  String notificationBigMorningWeight(Object kg) {
    return 'Du bist auf dem Weg zu $kg kg 💪';
  }

  @override
  String get notificationBigMorningKeepGoing => 'Bleib an deinem Ziel dran 💪';

  @override
  String get startWithoutGoal => 'Ohne Ziel starten';

  @override
  String get diaryOnlyTitle => 'Dein Tagebuch ist bereit';

  @override
  String get diaryOnlyBody =>
      'Ohne bestätigtes Alter, Größe und Gewicht berechnen wir kein neues Kalorienziel. Du kannst die Angaben im Profil ergänzen.';

  @override
  String get targetClamped =>
      'Die Kalorienuntergrenze begrenzt das Tempo. Ein Zieldatum lässt sich so nicht angeben.';

  @override
  String get unsafeGoal =>
      'Für dieses Gewicht berechnen wir kein neues Abnehmziel. Gehe zurück und prüfe dein Zielgewicht.';

  @override
  String get macroMismatch =>
      'Die Makronährstoffe ergeben deutlich mehr Energie als dein Kalorienziel. Trotzdem speichern?';

  @override
  String get recipeBatch => 'Eine Anfrage liefert bis zu drei Rezepte';

  @override
  String recipeRequestsLeft(Object count) {
    return 'Heute verbleibende Anfragen · $count';
  }

  @override
  String get proInactive =>
      'Der Store hat den Kauf gemeldet, aber es wurde kein aktives Abo bestätigt. Prüfe den Status erneut oder stelle den Kauf wieder her.';

  @override
  String get proCheckAgain => 'Kauf erneut prüfen';

  @override
  String get searchBrandsOnline => 'Marken online bei Open Food Facts suchen';

  @override
  String repeatMeal(Object meal) {
    return '$meal vom Vortag übernehmen';
  }

  @override
  String get backupTitle => 'Datensicherung';

  @override
  String get backupInfo =>
      'Deine verschlüsselte Datei enthält Mahlzeiten, Lebensmittel, Gewichte, Tagesziel, Rezepte, Wasser und abgeschlossene Fastenzeiten. Einstellungen und laufende Timer bleiben außen vor. Bewahre Datei und Passwort getrennt auf. Ohne Passwort ist keine Wiederherstellung möglich.';

  @override
  String get backupPassword => 'Passwort · mindestens 12 Zeichen';

  @override
  String get repeatPassword => 'Passwort wiederholen';

  @override
  String get restoreDiary => 'Wiederherstellen';

  @override
  String get exportDiary => 'Sichern';

  @override
  String get openBackup => 'Datei auswählen und prüfen';

  @override
  String backupPreview(Object entries, Object foods, Object weights) {
    return '$entries Einträge, $foods Lebensmittel und $weights Gewichtswerte. Das gesamte aktuelle Tagebuch einschließlich des Ziels und laufender Timer wird ersetzt. Das kann nicht rückgängig gemacht werden.';
  }

  @override
  String get replaceDiary => 'Tagebuch ersetzen';

  @override
  String get backupRestored => 'Tagebuch wiederhergestellt.';

  @override
  String get backupSaved => 'Verschlüsselte Sicherung gespeichert.';

  @override
  String get backupFailed =>
      'Vorgang fehlgeschlagen. Prüfe Passwort, Datei und Speicherplatz.';

  @override
  String healthExplanation(Object service) {
    return 'Beim Abruf liest Mealtrack deine heutigen Schritte, aktive Energie und Gewicht aus $service. Die Anzeige ist freiwillig und nur für diese Seite. Die Werte werden weder gespeichert noch gesendet. Du kannst den Zugriff in den Systemeinstellungen widerrufen.';
  }

  @override
  String get healthRead => 'Tageswerte abrufen';

  @override
  String get healthUnavailable =>
      'Keine Daten verfügbar. Prüfe deinen Zugriff und ob heute Werte erfasst wurden.';

  @override
  String get healthSteps => 'Schritte';

  @override
  String get healthActive => 'Aktive Energie';

  @override
  String get healthWeight => 'Letztes Gewicht heute';

  @override
  String get healthMissing => 'Keine Angabe';

  @override
  String get profileDataTitle => 'Deine Daten';

  @override
  String get backupSubtitle => 'Verschlüsselt sichern und wiederherstellen';

  @override
  String get dayRingLegend => 'Tagesverlauf · Mahlzeiten nach Uhrzeit';

  @override
  String get ageUnitShort => 'Jahre';

  @override
  String get photoCheckItem => 'Treffer prüfen';

  @override
  String get photoConfirmItem => 'Auswahl bestätigen';

  @override
  String mealHistory(Object meal) {
    return '$meal erneut eintragen';
  }

  @override
  String copyDay(Object day) {
    return 'Eintragen · $day';
  }

  @override
  String copySource(Object date) {
    return 'Mahlzeit vom $date';
  }

  @override
  String get copySourceTitle => 'Letzte 30 Tage';

  @override
  String get copyIncomplete => 'Angaben unvollständig';

  @override
  String get copyConflict =>
      'Die Mahlzeit wurde inzwischen geändert. Prüfe deine Einträge.';

  @override
  String get undoFailed =>
      'Die Einträge konnten nicht entfernt werden. Prüfe dein Tagebuch.';

  @override
  String get backupMismatch => 'Die Passwörter stimmen nicht überein.';

  @override
  String get backupTooShort => 'Bitte gib mindestens 12 Zeichen ein.';

  @override
  String get backupTooLarge => 'Die Datei ist größer als 32 MB.';

  @override
  String get backupReadFailed =>
      'Die Sicherung lässt sich nicht öffnen. Prüfe Passwort und Datei. Dein Tagebuch ist unverändert.';

  @override
  String get backupWriteFailed =>
      'Die Sicherung konnte nicht gespeichert werden. Prüfe den Speicherort und den freien Platz.';

  @override
  String get backupRollback =>
      'Der Import wurde abgebrochen. Dein bisheriges Tagebuch ist erhalten.';

  @override
  String get backupSyncFailed =>
      'Daten wiederhergestellt. Einige Einstellungen konnten nicht zurückgesetzt werden. Prüfe dein Profil.';

  @override
  String get backupNow => 'Auf diesem Gerät';

  @override
  String get backupFromFile => 'In der Sicherung';

  @override
  String get backupEntries => 'Tagebucheinträge';

  @override
  String get backupWeight => 'Gewichtsmessungen';

  @override
  String get backupFoods => 'Lebensmittel';

  @override
  String get backupWater => 'Tage mit Wasser';

  @override
  String get backupRecipes => 'Gespeicherte Rezepte';

  @override
  String get backupFasts => 'Beendete Fastenzeiten';

  @override
  String backupPeriod(Object first, Object last) {
    return 'Einträge von $first bis $last';
  }

  @override
  String get backupWarning =>
      'Die Sicherung ersetzt alle aktuellen Tagebuchdaten und das Tagesziel. Laufende Timer und dein Zielgewicht werden entfernt. Das lässt sich nicht rückgängig machen.';

  @override
  String get backupEmpty => 'Diese Sicherung enthält keine Tagebucheinträge.';

  @override
  String get backupSafety => 'Mein aktuelles Tagebuch darf ersetzt werden.';

  @override
  String get backupBefore => 'Erst aktuelles Tagebuch sichern';

  @override
  String get backupShow => 'Passwort anzeigen';

  @override
  String get backupHide => 'Passwort ausblenden';

  @override
  String get localDraft =>
      'Lokaler Entwurf · Die Betreiberanschrift fehlt noch.';

  @override
  String get legalExternal => 'Veröffentlichte Fassung öffnen';

  @override
  String get photoConsentAllowAge =>
      'Mit „Erlauben“ bestätigst du, dass du mindestens 16 bist.';

  @override
  String get photoConsentAgeBlock =>
      'Die KI-Funktionen sind ab 16 verfügbar. Du kannst dein Tagebuch ohne KI weiter nutzen.';
}
