// Not part of the normal test run (it lives in tool/, not test/).
//
// Draws "Heute" in every design with the real widgets and fonts and writes
// PNGs to tool/preview/out/ – to show designs without a phone:
//
//   flutter test tool/preview/dark_styles_preview_test.dart --update-goldens
@Tags(['preview'])
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/water/water_repository.dart';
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
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '/opt/homebrew/share/flutter';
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

  for (final style in ['light', 'glass', 'colorful', 'sky']) {
    testWidgets('Heute – $style', (tester) async {
      final db = newTestDatabase();
      addTearDown(db.close);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await GoalsRepository(db, Clock.fixed(testNow)).saveGoal(
        kcal: 2300,
        protein: 75,
        carbs: 300,
        fat: 77,
      );
      final slots = await db.select(db.mealSlots).get();
      int slot(String builtIn) =>
          slots.firstWhere((s) => s.builtIn == builtIn).id;
      for (final (name, kcal, protein, carbs, fat, meal, hour, minute) in [
        ('Haferflocken mit Banane', 380.0, 12.0, 60.0, 8.0, 'breakfast', 7, 45),
        ('Apfel und Nüsse', 210.0, 5.0, 18.0, 13.0, 'snacks', 10, 15),
        ('Burger mit Pommes', 640.0, 22.0, 70.0, 30.0, 'lunch', 11, 50),
      ]) {
        final food = await db
            .into(db.foods)
            .insertReturning(
              FoodsCompanion.insert(
                source: FoodSource.user,
                name: name,
                kcal: Value(kcal),
                protein: Value(protein),
                carbs: Value(carbs),
                fat: Value(fat),
                createdAt: testNow,
              ),
            );
        await DiaryRepository(
          db,
          Clock.fixed(DateTime(2026, 11, 14, hour, minute)),
        ).addEntry(
          food: food,
          amount: 100,
          day: '2026-11-14',
          mealSlotId: slot(meal),
        );
      }
      await WaterRepository(db, Clock.fixed(testNow)).add('2026-11-14', 750);

      await pumpFoodTrackerApp(
        tester,
        db: db,
        themeMode: style == 'light' ? ThemeMode.light : ThemeMode.dark,
        stringPreferences: {if (style != 'light') 'dark_style': style},
      );
      await tester.runAsync(() async {
        final context = tester.element(find.byType(Scaffold).first);
        await precacheImage(
          const AssetImage('assets/images/backdrop_glass.jpg'),
          context,
        );
      });
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/heute-$style-1.png'),
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -560));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/heute-$style-2.png'),
      );
      if (style != 'sky') return;
      // The choice in the profile.
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Darstellung'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/darstellung.png'),
      );
    });
  }
}
