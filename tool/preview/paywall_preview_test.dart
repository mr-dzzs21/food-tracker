// Not part of the normal test run. Draws the Mealtrack AI Pro page (dark
// "Abendhimmel" and light) with the real widgets into tool/preview/out/:
//
//   flutter test tool/preview/paywall_preview_test.dart --update-goldens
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
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/helpers/fake_pro_store.dart';
import '../../test/helpers/pro_helpers.dart';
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
    WidgetTester tester, {
    required Brightness brightness,
    ProStatus status = const ProStatus(pro: false, freeLeft: 0),
    double height = 844,
  }) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    tester.view.physicalSize = Size(390 * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testOverrides(db: db),
          proStoreProvider.overrideWithValue(FakeProStore()),
          proStatusProvider.overrideWith(() => FakeProStatus(status)),
        ],
        child: AmbientMotion(
          enabled: false,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(brightness, darkStyle: DarkStyle.sky),
            locale: const Locale('de'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const AppBackdrop(child: PaywallPage()),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final name in ['app_icon_dark', 'app_icon_light']) {
        final bytes = await rootBundle.load('assets/images/$name.png');
        (await decodeImageFromList(bytes.buffer.asUint8List())).dispose();
      }
      final element = tester.element(find.byType(PaywallPage));
      for (final name in ['app_icon_dark', 'app_icon_light']) {
        await precacheImage(AssetImage('assets/images/$name.png'), element);
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('Mealtrack AI Pro, dark', (tester) async {
    await show(tester, brightness: Brightness.dark);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/pro-1-dunkel.png'),
    );
    await show(tester, brightness: Brightness.dark, height: 1400);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/pro-2-dunkel-ganz.png'),
    );
  });

  testWidgets('Mealtrack AI Pro, monthly chosen', (tester) async {
    await show(tester, brightness: Brightness.dark);
    await tester.tap(find.text('Monatlich'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/pro-5-monatlich.png'),
    );
  });

  testWidgets('Mealtrack AI Pro, light', (tester) async {
    await show(tester, brightness: Brightness.light);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/pro-3-hell.png'),
    );
  });

  testWidgets('Mealtrack AI Pro, active', (tester) async {
    await show(
      tester,
      brightness: Brightness.dark,
      status: ProStatus(pro: true, expiresAt: DateTime.utc(2027, 12, 13, 10)),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/pro-4-aktiv.png'),
    );
  });
}
