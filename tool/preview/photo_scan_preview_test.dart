// Not part of the normal test run. Draws the KI-Foto scan (waiting, then
// the labels on the foods) with the real widgets into tool/preview/out/:
//
//   flutter test tool/preview/photo_scan_preview_test.dart --update-goldens
@Tags(['preview'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/core/widgets/app_backdrop.dart';
import 'package:food_tracker/core/widgets/page_header.dart';
import 'package:food_tracker/features/photo/widgets/photo_scan.dart';
import 'package:food_tracker/features/photo/widgets/photo_steps.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/helpers/pump_app.dart';

Future<void> _loadFonts() async {
  final jakarta = FontLoader('Plus Jakarta Sans');
  for (final weight in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    jakarta.addFont(
      rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'),
    );
  }
  await jakarta.load();
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  await icons.load();
}

void main() {
  setUpAll(_loadFonts);

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    bool motion = false,
  }) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(db: db),
        child: AmbientMotion(
          enabled: motion,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.dark, darkStyle: DarkStyle.sky),
            locale: const Locale('de'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: AppBackdrop(child: page),
          ),
        ),
      ),
    );
  }

  testWidgets('KI-Foto scan', (tester) async {
    final photo = (await rootBundle.load('assets/images/welcome_bowl.jpg'))
        .buffer
        .asUint8List();
    await tester.runAsync(() async {
      final image = await decodeImageFromList(photo);
      image.dispose();
    });

    await show(
      tester,
      PhotoAnalysingView(
        title: 'Foto machen',
        text: 'Die KI schaut sich dein Foto an …',
        steps: const [
          'Erkenne Lebensmittel …',
          'Schätze Mengen …',
          'Berechne Nährwerte …',
        ],
        photo: photo,
        isDemo: false,
      ),
      motion: true,
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 1500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/ki-foto-1-scan.png'),
    );

    await show(
      tester,
      Scaffold(
        appBar: const PageHeader(title: 'Vorschläge prüfen'),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            children: [
              ScanPhoto(
                photo: photo,
                labels: const [
                  PhotoLabel(
                    name: 'Tomaten',
                    detail: '22 kcal',
                    position: Offset(0.49, 0.24),
                  ),
                  PhotoLabel(
                    name: 'Kichererbsen',
                    detail: '109 kcal',
                    position: Offset(0.57, 0.5),
                  ),
                  PhotoLabel(
                    name: 'Süßkartoffel',
                    detail: '143 kcal',
                    position: Offset(0.87, 0.63),
                  ),
                  PhotoLabel(
                    name: 'Avocado',
                    detail: '106 kcal',
                    position: Offset(0.41, 0.79),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/ki-foto-2-schilder.png'),
    );
  });
}
