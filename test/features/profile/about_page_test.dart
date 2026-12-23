import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/app_info.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  /// Opens the about page on a tall screen, so the whole list is built.
  Future<void> openAbout(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      extraOverrides: overrides,
    );
    ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)))
        .read(routerProvider)
        .go(Routes.about);
    await tester.pumpAndSettle();
  }

  testWidgets('version, licence, data source, privacy and help', (
    tester,
  ) async {
    await openAbout(tester);
    expect(find.text('Mealtrack AI'), findsOneWidget);
    expect(find.text('Version 0.1.0-test'), findsOneWidget);
    expect(find.text('Open Source (MIT)'), findsOneWidget);
    expect(find.text('Quellcode auf GitHub'), findsOneWidget);
    // The full attribution text of the brief (off-api.md R13).
    expect(
      find.text(
        'Produktdaten stammen von Open Food Facts (openfoodfacts.org) und '
        'stehen unter der Open Database License (ODbL); einzelne Inhalte '
        'unter der Database Contents License (DbCL), Produktfotos unter '
        'Creative Commons BY-SA. Die Daten werden von Freiwilligen gepflegt '
        'und können unvollständig oder fehlerhaft sein – prüf im Zweifel die '
        'Verpackung.',
      ),
      findsOneWidget,
    );
    // BLS (CC BY 4.0): citation with DOI, licence and what was changed.
    expect(find.text('Datenquellen'), findsOneWidget);
    expect(
      find.textContaining(
        'Max Rubner-Institut (2025): Bundeslebensmittelschlüssel (BLS), '
        'Version 4.0 — Deutsche Nährstoffdatenbank. Karlsruhe. DOI: '
        '10.25826/Data20251217-134202-0. Lizenz: CC BY 4.0.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('gerundet'), findsOneWidget);
    expect(find.text('blsdb.de öffnen'), findsOneWidget);
    expect(find.text('Lizenz CC BY 4.0'), findsOneWidget);
    expect(find.textContaining('keine medizinische Beratung'), findsOneWidget);
    expect(find.textContaining('Schätzungen für gesunde Erwachsene'), findsOne);
    expect(
      find.textContaining(
        'Online-Suchen und Barcodes gehen an Open Food Facts',
      ),
      findsOneWidget,
    );
    expect(find.text('0221 892031 anrufen'), findsOneWidget);
    expect(find.text('Webseite: essstoerungen.bioeg.de'), findsOneWidget);
    // A build without AI sends no photos, so it does not mention them.
    expect(find.textContaining('KI-Foto'), findsNothing);
  });

  testWidgets('a build with KI-Foto says where the photos go', (tester) async {
    await openAbout(
      tester,
      overrides: [mealAiModeProvider.overrideWithValue(MealAiMode.demo)],
    );
    expect(
      find.text(
        'KI-Foto: Nur wenn du es erlaubst, geht das Foto deiner Mahlzeit – '
        'verkleinert und ohne Ortsdaten – an den KI-Server der App, damit das '
        'Essen erkannt wird. Tagebuch-Daten werden nie gesendet.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('links to the privacy policy and the contact page', (
    tester,
  ) async {
    await openAbout(tester);
    expect(find.text('Datenschutz & Kontakt'), findsOneWidget);
    expect(find.text('Datenschutzerklärung'), findsOneWidget);
    expect(find.text('Kontakt'), findsOneWidget);
    expect(find.textContaining('Impressum'), findsNothing);
  });

  testWidgets('opens the actual offline draft and displays its sections', (
    tester,
  ) async {
    await openAbout(tester);
    await tester.tap(find.text('Datenschutzerklärung'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Lokaler Entwurf').evaluate().length +
          find.text('Veröffentlichte Fassung öffnen').evaluate().length,
      1,
    );
    await tester.tap(find.text('1. Verantwortlicher'));
    await tester.pumpAndSettle();
    expect(find.textContaining('E-Mail:'), findsOneWidget);
    expect(find.textContaining('PLZ Ort'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kontakt'));
    await tester.pumpAndSettle();
    expect(find.text('mealtrackai0@gmail.com'), findsOneWidget);
  });

  test('the privacy policy in the language of the app', () {
    expect(
      privacyPolicyUri('de').toString(),
      'https://mr-dzzs21.github.io/food-tracker/datenschutz.html',
    );
    expect(
      privacyPolicyUri('en').toString(),
      'https://mr-dzzs21.github.io/food-tracker/privacy.html',
    );
    expect(
      contactUri.toString(),
      'https://mr-dzzs21.github.io/food-tracker/kontakt.html',
    );
  });

  testWidgets('"Open-Source-Lizenzen" opens the licence page', (tester) async {
    await openAbout(tester);
    await tester.tap(find.text('Open-Source-Lizenzen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('English: attribution and the German helpline', (tester) async {
    await openAbout(tester, locale: const Locale('en'));
    expect(find.text('About the app'), findsOneWidget);
    expect(
      find.textContaining('Product data comes from Open Food Facts'),
      findsOneWidget,
    );
    expect(find.text('Data sources'), findsOneWidget);
    expect(
      find.textContaining('Most foods with average values come from'),
      findsOneWidget,
    );
    // Typical values made from Open Food Facts products are ODbL, too.
    expect(
      find.textContaining('the median of many products sold in Germany'),
      findsOneWidget,
    );
    expect(find.textContaining('talk to someone you trust'), findsOneWidget);
    expect(find.text('Call 0221 892031'), findsOneWidget);
  });
}
