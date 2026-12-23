import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/diary_backup.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/goals/goals_repository.dart';
import 'package:food_tracker/features/photo/photo_consent_page.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/profile/backup_page.dart';
import 'package:food_tracker/features/profile/health_page.dart';
import 'package:food_tracker/features/profile/restore_preview.dart';
import 'package:food_tracker/features/recipes/recipe_generator.dart';
import 'package:food_tracker/features/recipes/recipe_repository.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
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
  test('repeat keeps old nutrient snapshots after food deletion and undo only removes copies', () async {
    await db.delete(db.foods).go();
    final yesterday = (await diary.watchDay(old).first).single.entry;
    final ids = await diary.repeatMeal(
      [yesterday.copyWith(amount: 60)],
      day,
      slot.id,
    );
    final entry = (await diary.watchDay(day).first).single.entry;
    expect(
      [entry.name, entry.foodId, entry.kcal, entry.amount],
      ['Private breakfast', null, 100, 60],
    );
    expect(ids, [entry.id]);
    expect(ids.single, isNot(yesterday.id));
    await diary.undoEntries(ids);
    expect(await diary.watchDay(day).first, isEmpty);
    expect((await diary.watchDay(old).first).single.entry.amount, 45);
    expect(
      () => diary.repeatMeal(
        [yesterday, yesterday.copyWith(amount: 0)],
        day,
        slot.id,
      ),
      throwsArgumentError,
    );
    expect(await diary.watchDay(day).first, isEmpty);
  });
  test('encrypted diary round trip, wrong password, damaged file and repeated restore', () async {
    const pass = 'Mealtrack test 2026';
    await WeightRepository(db, clock).save(day, 74.5);
    await GoalsRepository(db, clock).saveGoal(
      kcal: 2100,
      age: 30,
      sex: Sex.female,
      goalType: GoalType.maintain,
    );
    await db
        .into(db.waterDays)
        .insert(
          WaterDaysCompanion.insert(day: day, ml: 375, updatedAt: testNow),
        );
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(startedAt: testNow, fastHours: 16),
        );
    final recipe = demoRecipes('de').first;
    await RecipeRepository(db, clock).save(recipe);
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(
            startedAt: testNow.subtract(const Duration(hours: 15)),
            endedAt: Value(testNow),
            fastHours: 14,
          ),
        );
    await (db.update(db.mealSlots)..where((m) => m.id.equals(slot.id))).write(
      const MealSlotsCompanion(customName: Value('Frühstück zu Hause')),
    );
    // An edited product must not alter an old diary snapshot.
    await db
        .update(db.foods)
        .write(
          const FoodsCompanion(
            kcal: Value(219),
            name: Value('Edited breakfast'),
          ),
        );
    await expectLater(DiaryBackup.export(db, 'short'), throwsArgumentError);
    final bytes = await DiaryBackup.export(db, pass);
    expect(latin1.decode(bytes), isNot(contains('Private breakfast')));
    await expectLater(
      DiaryBackup.decode(bytes, 'another password'),
      throwsA(anything),
    );
    final damaged = Uint8List.fromList(bytes);
    damaged[damaged.length - 1] ^= 1;
    await expectLater(DiaryBackup.decode(damaged, pass), throwsA(anything));
    expect((await db.select(db.foods).get()).single.name, 'Edited breakfast');
    final copy = await DiaryBackup.decode(bytes, pass);
    Future<List<Object?>> snapshot() async => [
      await db.select(db.mealSlots).get(),
      await db.select(db.foods).get(),
      await db.select(db.diaryEntries).get(),
      await db.select(db.weightEntries).get(),
      await db.select(db.userGoal).get(),
      await db.select(db.waterDays).get(),
      await db.select(db.savedRecipes).get(),
      await (db.select(
        db.fastingSessions,
      )..where((f) => f.endedAt.isNotNull())).get(),
    ];
    final original = await snapshot();
    await db.close();
    db = newTestDatabase();
    diary = DiaryRepository(db, clock);
    await copy.restore(db);
    expect(await snapshot(), original);
    expect(
      (await RecipeRepository(db, clock).watchSaved().first).single.recipe.name,
      recipe.name,
    );
    expect((await db.select(db.diaryEntries).getSingle()).kcal, 100);
    expect((await db.select(db.foods).getSingle()).kcal, 219);
    await db.deleteAllData();
    await copy.restore(db);
    await copy.restore(db);
    expect(await snapshot(), original);
    expect((await diary.watchDay(old).first).single.entry.foodId, food.id);
    expect((await db.select(db.foods).get()).single.isFavourite, isTrue);
    expect((await db.select(db.weightEntries).get()).single.kg, 74.5);
    expect((await db.select(db.userGoal).get()).single.sex, Sex.female);
    expect((await db.select(db.waterDays).get()).single.ml, 375);
    expect((await db.select(db.fastingSessions).get()).single.endedAt, testNow);
    copy.diaryEntries.add(copy.diaryEntries.single);
    await diary.addEntry(food: food, amount: 33, day: day, mealSlotId: slot.id);
    await expectLater(copy.restore(db), throwsA(anything));
    expect((await diary.watchDay(day).first).single.entry.amount, 33);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'the duplicate guard and the contents of the preview are atomic',
    () async {
      final source = (await diary.watchDay(old).first).single.entry;
      final result = await Future.wait([
        for (var i = 0; i < 2; i++)
          diary
              .repeatMeal([source], day, slot.id)
              .then(
                (ids) => ids.length,
                onError: (Object error) {
                  expect(error, isA<StateError>());
                  return 0;
                },
              ),
      ]);
      expect(result.toList()..sort(), [0, 1]);
      expect(await diary.watchDay(day).first, hasLength(1));
      expect(
        () => diary.repeatMeal([source, source], day, slot.id),
        throwsArgumentError,
      );
      expect(
        () => diary.repeatMeal([source], old, slot.id),
        throwsArgumentError,
      );
      expect(
        () => diary.repeatMeal([source], '2026-12-14', slot.id),
        throwsArgumentError,
      );
      await diary.deleteEntry(source.id);
      await expectLater(
        diary.repeatMeal([source], '2026-11-15', slot.id),
        throwsStateError,
      );
    },
  );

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

  test('age flags survive encrypted transfer and changes during the preview stop restore', () async {
    const password = 'Backup quality example';
    final original = await currentDiarySummary(db);
    final backup = await DiaryBackup.decode(
      await DiaryBackup.export(db, password, under16: true),
      password,
    );
    expect(backup.summary, original);
    expect(backup.under16, isTrue);
    expect(backup.under18, isTrue);
    final preview = await inspectRestoreTarget(db);
    final id = (await db.select(db.diaryEntries).getSingle()).id;
    await diary.updateEntry(id, amount: 125, mealSlotId: slot.id);
    expect(await currentDiarySummary(db), original);
    await expectLater(backup.restore(db, expected: preview), throwsStateError);
    expect((await db.select(db.diaryEntries).getSingle()).amount, 125);
    final secondPreview = await inspectRestoreTarget(db);
    await diary.addEntry(food: food, amount: 42, day: day, mealSlotId: slot.id);
    await expectLater(
      backup.restore(db, expected: secondPreview),
      throwsStateError,
    );
    expect((await currentDiarySummary(db)).entries, 2);
    await backup.restore(db, expected: await inspectRestoreTarget(db));
    expect(await currentDiarySummary(db), original);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('choose an older meal and omit individual items', (t) async {
    t.view.physicalSize = const Size(800, 3800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final n in [30.0, 70.0]) {
      await diary.addEntry(
        food: food,
        amount: n,
        day: '2026-11-10',
        mealSlotId: slot.id,
      );
    }
    await pumpFoodTrackerApp(t, db: db);
    await t.tap(find.text('Frühstück vom Vortag übernehmen'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Mahlzeit vom'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('10. Nov').last);
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Zusammen: 100 kcal'), findsOneWidget);
    await t.tap(find.byType(CheckboxListTile).first);
    await t.pumpAndSettle();
    expect(find.text('Zusammen: 70 kcal'), findsOneWidget);
    await t.tap(find.text('1 Eintrag hinzufügen'));
    await t.pumpAndSettle();
    final today = db.select(db.diaryEntries)..where((e) => e.day.equals(day));
    expect((await today.getSingle()).amount, 70);
    await t.tap(find.text('Rückgängig'));
    await t.pumpAndSettle();
    expect(await today.get(), isEmpty);
    expect(
      await (db.select(
        db.diaryEntries,
      )..where((e) => e.day.equals('2026-11-10'))).get(),
      hasLength(2),
    );
  });

  testWidgets(
    'backup passwords give separate feedback and are cleared on switching',
    (t) async {
      await pumpFoodTrackerApp(t, db: db);
      final nav = Navigator.of(
        t.element(find.byType(Scaffold).first),
        rootNavigator: true,
      );
      unawaited(
        nav.push<void>(MaterialPageRoute(builder: (_) => const BackupPage())),
      );
      await t.pumpAndSettle();
      final inputs = find.byType(TextField);
      await t.enterText(inputs.first, 'short');
      await t.pump();
      expect(find.textContaining('Bitte gib mindestens'), findsOneWidget);
      await t.enterText(inputs.first, 'Backup quality password');
      await t.enterText(inputs.last, 'Backup quality passworx');
      await t.pumpAndSettle();
      expect(find.textContaining('stimmen nicht'), findsOneWidget);
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await t.tap(find.text('Wiederherstellen'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(inputs).controller!.text, isEmpty);
      expect(t.widget<TextField>(inputs).obscureText, isTrue);
    },
  );

  testWidgets('restore comparison requires explicit consent on a small phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final incoming = await currentDiarySummary(db);
    await diary.addEntry(food: food, amount: 88, day: day, mealSlotId: slot.id);
    final current = await currentDiarySummary(db);
    await pumpFoodTrackerApp(t, db: db);
    final nav = Navigator.of(
      t.element(find.byType(Scaffold).first),
      rootNavigator: true,
    );
    final result = nav.push<RestoreAction>(
      MaterialPageRoute(
        builder: (_) => RestorePreview(current: current, incoming: incoming),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('In der Sicherung'), findsOneWidget);
    expect(find.text('Auf diesem Gerät'), findsOneWidget);
    final replace = find.descendant(
      of: find.byType(RestorePreview),
      matching: find.byType(FilledButton),
    );
    expect(t.widget<FilledButton>(replace).onPressed, isNull);
    final check = find.byType(CheckboxListTile);
    await t.ensureVisible(check);
    await t.pumpAndSettle();
    await t.tap(check.hitTestable());
    await t.pumpAndSettle();
    await t.ensureVisible(replace);
    await t.pumpAndSettle();
    await t.tap(replace.hitTestable());
    await t.pumpAndSettle();
    expect(await result, RestoreAction.replace);
    expect(await currentDiarySummary(db), current);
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
  testWidgets('previous meal can be previewed, adjusted, added and undone', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 3800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pumpFoodTrackerApp(t, db: db);
    await t.tap(find.text('Frühstück vom Vortag übernehmen'));
    await t.pumpAndSettle();
    expect(find.text('Private breakfast'), findsOneWidget);
    await t.enterText(find.byType(TextField), '81,5');
    await t.pumpAndSettle();
    await t.tap(find.text('1 Eintrag hinzufügen'));
    await t.pumpAndSettle();
    final today = db.select(db.diaryEntries)..where((e) => e.day.equals(day));
    expect((await today.getSingle()).amount, 81.5);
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
