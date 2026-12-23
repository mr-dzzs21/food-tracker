import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/photo/photo_consent_page.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/profile/health_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late DiaryRepository diary;
  late Food food;
  late MealSlot slot;
  final clock = Clock.fixed(testNow);
  const old = '2026-11-13';
  const day = '2026-11-14';
  setUp(() async {
    db = newTestDatabase();
    diary = DiaryRepository(db, clock);
    slot = (await db.select(db.mealSlots).get()).first;
    food = await db
        .into(db.foods)
        .insertReturning(
          FoodsCompanion.insert(
            source: FoodSource.user,
            name: 'Private breakfast',
            kcal: const Value(100),
            isFavourite: const Value(true),
            createdAt: testNow,
          ),
        );
    await diary.addEntry(food: food, amount: 45, day: old, mealSlotId: slot.id);
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 5)));
  test(
    'undo removes only the given entries and keeps the older ones',
    () async {
      final first = await diary.addEntry(
        food: food,
        amount: 60,
        day: day,
        mealSlotId: slot.id,
      );
      final second = await diary.addEntry(
        food: food,
        amount: 70,
        day: day,
        mealSlotId: slot.id,
      );
      await diary.undoEntries([first, second]);
      expect(await diary.watchDay(day).first, isEmpty);
      expect((await diary.watchDay(old).first).single.entry.amount, 45);
    },
  );

  testWidgets('empty meals offer no shortcut to earlier days', (t) async {
    t.view.physicalSize = const Size(800, 3800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pumpFoodTrackerApp(t, db: db);
    expect(find.text('Frühstück'), findsOneWidget);
    expect(find.textContaining('vom Vortag'), findsNothing);
    expect(find.textContaining('erneut eintragen'), findsNothing);
    await t.tap(find.text('Profil'));
    await t.pumpAndSettle();
    expect(find.text('Datensicherung'), findsNothing);
  });

  test('latest amount follows edits and refuses a different unit', () async {
    final original = (await diary.watchDay(old).first).single.entry;
    final seen = <double?>[];
    final sub = diary.watchLastAmount(food.id).listen(seen.add);
    await diary.watchLastAmount(food.id).first;
    await diary.updateEntry(original.id, amount: 130, mealSlotId: slot.id);
    expect(await diary.lastAmountFor(food.id), 130);
    await db
        .update(db.foods)
        .write(const FoodsCompanion(isLiquid: Value(true)));
    expect(await diary.lastAmountFor(food.id), isNull);
    await sub.cancel();
    expect(seen, containsAllInOrder([45.0, 130.0, null]));
  });

  testWidgets('under 16 withdraws previous consent and blocks new permission', (
    t,
  ) async {
    await pumpFoodTrackerApp(
      t,
      db: db,
      intPreferences: const {'meal_ai_consent_version': mealAiConsentVersion},
    );
    final container = ProviderScope.containerOf(
      t.element(find.byType(FoodTrackerApp)),
    );
    expect(await container.read(mealAiConsentProvider.future), isTrue);
    await container.read(minorSettingProvider.notifier).recordAge(15);
    await container.read(mealAiConsentProvider.notifier).allow();
    expect(await container.read(mealAiConsentProvider.future), isFalse);
    final nav = Navigator.of(
      t.element(find.byType(Scaffold).first),
      rootNavigator: true,
    );
    unawaited(
      nav.push<void>(
        MaterialPageRoute(builder: (_) => const PhotoConsentPage()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Erlauben'), findsNothing);
    expect(find.textContaining('ab 16 verfügbar'), findsOneWidget);
    await container.read(minorSettingProvider.notifier).recordAge(16);
    await t.pumpAndSettle();
    expect(find.text('Erlauben'), findsOneWidget);
    expect(await container.read(mealAiConsentProvider.future), isFalse);
    expect(await container.read(minorSettingProvider.future), isTrue);
  });

  testWidgets('landscape at double font size keeps the AI refusal reachable', (
    t,
  ) async {
    t.view.physicalSize = const Size(640, 320);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpFoodTrackerApp(t, db: db);
    final nav = Navigator.of(
      t.element(find.byType(Scaffold).first),
      rootNavigator: true,
    );
    final decision = nav.push<bool>(
      MaterialPageRoute(builder: (_) => const PhotoConsentPage()),
    );
    await t.pumpAndSettle();
    final list = find
        .descendant(
          of: find.byType(PhotoConsentPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await t.scrollUntilVisible(
      find.text('Nicht jetzt'),
      220,
      scrollable: list,
      maxScrolls: 40,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Nicht jetzt').hitTestable());
    await t.pumpAndSettle();
    expect(await decision, isFalse);
  });

  testWidgets('favourite adds the last portion once and allows undo', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 2300);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pumpFoodTrackerApp(t, db: db);
    final scope = ProviderScope.containerOf(
      t.element(find.byType(FoodTrackerApp)),
    );
    unawaited(scope.read(routerProvider).push(Routes.addFood(day, slot.id)));
    await t.pumpAndSettle();
    expect(find.text('+ 45 g'), findsOneWidget);
    await t.tap(find.text('Favoriten'));
    await t.pumpAndSettle();
    await t.tap(find.text('+ 45 g'));
    await t.tap(find.text('+ 45 g'));
    await t.pumpAndSettle();
    final today = db.select(db.diaryEntries)..where((e) => e.day.equals(day));
    expect((await today.getSingle()).amount, 45);
    await t.tap(find.text('Rückgängig'));
    await t.pumpAndSettle();
    expect(await today.get(), isEmpty);
  });
  testWidgets(
    'health summary requests data only after user action and never writes a weight',
    (t) async {
      t.view.physicalSize = const Size(800, 4100);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var requests = 0;
      await pumpFoodTrackerApp(
        t,
        db: db,
        extraOverrides: [
          healthReaderProvider.overrideWithValue((now) async {
            requests++;
            return (kg: 80.5, steps: 4321, activeKcal: null);
          }),
        ],
      );
      await t.tap(find.text('Profil'));
      await t.pumpAndSettle();
      await t.tap(find.text(healthName()));
      await t.pumpAndSettle();
      expect(requests, 0);
      await t.tap(find.text('Tageswerte abrufen'));
      await t.pumpAndSettle();
      expect(requests, 1);
      expect(find.text('4321'), findsOneWidget);
      expect(find.text('Keine Angabe'), findsOneWidget);
      expect(await db.select(db.weightEntries).get(), isEmpty);
    },
  );
}
