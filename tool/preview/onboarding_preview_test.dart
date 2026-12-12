// Not part of the normal test run. Draws the onboarding screens with the
// real widgets and fonts into tool/preview/out/:
//
//   flutter test tool/preview/onboarding_preview_test.dart --update-goldens
@Tags(['preview'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/onboarding/onboarding_controller.dart';
import 'package:food_tracker/features/onboarding/onboarding_gate.dart';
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

  testWidgets('Onboarding', (tester) async {
    final db = newTestDatabase();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      themeMode: ThemeMode.dark,
      onboarding: true,
    );
    await tester.runAsync(() async {
      final context = tester.element(find.byType(Scaffold).first);
      for (final asset in [
        'assets/images/welcome_bowl.jpg',
        'assets/images/meal_photo_tile.jpg',
        'assets/images/backdrop_glass.jpg',
      ]) {
        await precacheImage(AssetImage(asset), context);
      }
    });
    await tester.pump(onboardingDelay);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    );
    final controller = container.read(onboardingControllerProvider.notifier);
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/onboarding-$name.png'),
      );
    }

    await shot('1-willkommen');
    controller
      ..next()
      ..update((a) => a.copyWith(direction: WeightDirection.lose));
    await shot('2-ziel');
    controller
      ..next()
      ..update((a) => a.copyWith(sex: Sex.male))
      ..next()
      ..next()
      ..next();
    await shot('3-gewicht');
    controller
      ..next()
      ..next();
    await shot('4-tempo');
    controller
      ..next()
      ..update((a) => a.copyWith(training: Training.regularly));
    await shot('5-krafttraining');
    controller
      ..next()
      ..next();
    await shot('6-design');
    controller.update((a) => a.copyWith(look: AppLook.light));
    await shot('6b-design-hell');
    controller.update((a) => a.copyWith(clearLook: true));
    controller
      ..next()
      ..next();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/onboarding-7-plan.png'),
    );
    await shot('8-ergebnis');
  });
}
