import 'dart:io';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/goals/goal_enums.dart';
import 'package:food_tracker/features/products/basic_foods.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/products/off_client.dart';
import 'package:food_tracker/features/products/product_repository.dart';

import '../helpers/pump_app.dart';

// The app is already installed with schema version 1. These tests create
// such an old database (from the real version 1 schema) and check that
// opening it with the current app upgrades it without losing data.

/// An in-memory database as a phone with schema version 1 has it: the four
/// tables, one meal, one cached product (a favourite), one diary entry and
/// a calculated goal.
AppDatabase _openVersion1Database() => AppDatabase(
  NativeDatabase.memory(
    // Runs before drift looks at the version, like an old file on a phone.
    setup: (raw) {
      raw
        ..execute(File('test/fixtures/db/schema_v1.sql').readAsStringSync())
        ..execute(
          'INSERT INTO meal_slots (id, built_in, position, is_hidden, '
          "start_minute) VALUES (1, 'breakfast', 0, 0, 240)",
        )
        ..execute(
          'INSERT INTO foods (id, source, barcode, name, is_liquid, kcal, '
          "is_favourite, created_at) VALUES (1, 0, '4003586100313', "
          "'chipsfrisch ungarisch', 0, 533, 1, 1763118000)",
        )
        ..execute(
          'INSERT INTO diary_entries (day, meal_slot_id, food_id, name, '
          "amount, is_liquid, kcal, created_at) VALUES ('2026-11-14', 1, 1, "
          "'chipsfrisch ungarisch', 30, 0, 533, 1763118000)",
        )
        ..execute(
          'INSERT INTO user_goal (id, kcal, protein, carbs, fat, sex, age, '
          'height_cm, weight_kg, activity, goal_type, updated_at) VALUES '
          '(1, 2298, 64, 338, 76.6, 0, 30, 180, 80, 1, 2, 1763118000)',
        )
        ..execute('PRAGMA user_version = 1');
    },
  ),
);

const _flatbread = BasicFood(
  code: 'B782100',
  nameDe: 'Weizenfladenbrot',
  nameEn: 'Wheat flatbread',
  nutrients: Nutrients(kcal: 248),
);

void main() {
  late AppDatabase db;

  setUp(() => db = _openVersion1Database());
  tearDown(() => db.close());

  Future<int> userVersion(AppDatabase db) async =>
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      );

  test('version 1 → 8 keeps every row and adds Foods.externalId', () async {
    final food = (await db.select(db.foods).get()).single;
    expect(food.name, 'chipsfrisch ungarisch');
    expect(food.source, FoodSource.openFoodFacts);
    expect(food.barcode, '4003586100313');
    expect(food.isFavourite, isTrue);
    expect(food.externalId, isNull);

    final entry = (await db.select(db.diaryEntries).get()).single;
    expect(entry.foodId, food.id);
    expect(entry.amount, 30);
    // No second set of default meals: onCreate did not run.
    expect(await db.select(db.mealSlots).get(), hasLength(1));
    expect(await userVersion(db), 8);
  });

  test('upgrading indexes diary history and last portions', () async {
    final indexes = await db
        .customSelect("PRAGMA index_list('diary_entries')")
        .get();
    expect(
      indexes.map((row) => row.read<String>('name')),
      containsAll(['diary_by_day', 'diary_by_food']),
    );
    for (final (name, query) in [
      (
        'diary_by_day',
        "SELECT * FROM diary_entries WHERE day BETWEEN '2026-11-01' AND '2026-11-30'",
      ),
      (
        'diary_by_food',
        'SELECT amount FROM diary_entries WHERE food_id = 1 ORDER BY created_at DESC, id DESC LIMIT 1',
      ),
    ]) {
      final plan = await db.customSelect('EXPLAIN QUERY PLAN $query').get();
      expect(
        plan.map((r) => r.read<String>('detail')).join(' '),
        contains(name),
      );
    }
  });

  test(
    'large upgraded diary keeps ranges, units and food IDs intact',
    () async {
      await db.customStatement("""
      WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<49999)
      INSERT INTO diary_entries
        (day, meal_slot_id, food_id, name, amount, is_liquid, kcal, created_at)
      SELECT date('2001-01-01', '+' || (i/10) || ' days'),1,1,'Sample',i%150+1,i%2,100,1000000000+i
      FROM n
    """);
      final range = await db.customSelect("""
      SELECT count(*) AS entries, sum(is_liquid) AS drinks,
        count(distinct food_id) AS foods
      FROM diary_entries WHERE day BETWEEN '2010-01-01' AND '2010-01-30'
    """).getSingle();
      expect(range.read<int>('entries'), 300);
      expect(range.read<int>('drinks'), 150);
      expect(range.read<int>('foods'), 1);
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      expect(
        (await db.customSelect('PRAGMA integrity_check').getSingle())
            .data
            .values
            .single,
        'ok',
      );
    },
  );

  test('version 4 adds the empty weight table, one weight per day', () async {
    expect(await db.select(db.weightEntries).get(), isEmpty);
    await db
        .into(db.weightEntries)
        .insert(
          WeightEntriesCompanion.insert(
            day: '2026-11-14',
            kg: 78.4,
            createdAt: testNow,
          ),
        );
    await expectLater(
      db
          .into(db.weightEntries)
          .insert(
            WeightEntriesCompanion.insert(
              day: '2026-11-14',
              kg: 78,
              createdAt: testNow,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('version 5 keeps the goal and adds an empty muscle goal', () async {
    final goal = (await db.select(db.userGoal).get()).single;
    expect(goal.kcal, 2298);
    expect(goal.protein, 64);
    expect(goal.weightKg, 80);
    expect(goal.goalType, GoalType.lose);
    expect(goal.muscleGoal, isNull);

    await (db.update(db.userGoal)..where((g) => g.id.equals(1))).write(
      const UserGoalCompanion(muscleGoal: Value(MuscleGoal.train)),
    );
    expect(
      (await db.select(db.userGoal).getSingle()).muscleGoal,
      MuscleGoal.train,
    );
  });

  test('version 6 adds the empty water table, one row per day', () async {
    expect(await db.select(db.waterDays).get(), isEmpty);
    await db
        .into(db.waterDays)
        .insert(
          WaterDaysCompanion.insert(
            day: '2026-11-14',
            ml: 750,
            updatedAt: testNow,
          ),
        );
    await expectLater(
      db
          .into(db.waterDays)
          .insert(
            WaterDaysCompanion.insert(
              day: '2026-11-14',
              ml: 250,
              updatedAt: testNow,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
    // The diary of version 1 is still there.
    expect(await db.select(db.diaryEntries).get(), hasLength(1));
  });

  test('version 7 adds the empty table of fasts', () async {
    expect(await db.select(db.fastingSessions).get(), isEmpty);
    await db
        .into(db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(startedAt: testNow, fastHours: 16),
        );
    final fast = (await db.select(db.fastingSessions).getSingle());
    expect(fast.endedAt, isNull);
    // The diary of version 1 is still there.
    expect(await db.select(db.diaryEntries).get(), hasLength(1));
  });

  test('version 3 adds the empty table of saved recipes', () async {
    expect(await db.select(db.savedRecipes).get(), isEmpty);
    await db
        .into(db.savedRecipes)
        .insert(
          SavedRecipesCompanion.insert(
            name: 'Linsen-Bowl',
            json: '{}',
            createdAt: testNow,
          ),
        );
    expect(await db.select(db.savedRecipes).get(), hasLength(1));
  });

  test('the upgraded schema is the same as a new installation', () async {
    // Column order may differ (ALTER TABLE adds at the end), so compare
    // each table's columns by name.
    Future<Map<String, String>> columns(AppDatabase db, String table) async {
      final rows = await db.customSelect('PRAGMA table_info($table)').get();
      return {
        for (final row in rows)
          row.read<String>('name'): [
            row.read<String>('type'),
            row.read<int>('notnull'),
            row.readNullable<String>('dflt_value'),
            row.read<int>('pk'),
          ].join(' '),
      };
    }

    Future<Map<String, String?>> indexes(AppDatabase db) async {
      final rows = await db
          .customSelect(
            "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
            'ORDER BY name',
          )
          .get();
      return {
        for (final row in rows)
          row.read<String>('name'): row.readNullable<String>('sql'),
      };
    }

    final upgraded = {
      for (final table in db.allTables)
        table.actualTableName: await columns(db, table.actualTableName),
    };
    final upgradedIndexes = await indexes(db);
    await db.close();
    db = AppDatabase(NativeDatabase.memory());
    for (final table in upgraded.keys) {
      expect(upgraded[table], await columns(db, table), reason: table);
    }
    expect(upgradedIndexes, await indexes(db));
    expect(upgradedIndexes['foods_source_external_id'], contains('UNIQUE'));
    expect(await userVersion(db), 8);
  });

  test('after the upgrade a basic food can be stored once', () async {
    final repository = ProductRepository(
      db,
      OpenFoodFactsClient(offlineClient(), userAgent: 'test'),
      Clock.fixed(testNow),
    );
    final id = await repository.saveBasicFood(_flatbread, languageCode: 'de');
    expect(await repository.saveBasicFood(_flatbread, languageCode: 'de'), id);
    expect(await db.select(db.foods).get(), hasLength(2));

    // The unique index forbids a second row for the same BLS food …
    await expectLater(
      db
          .into(db.foods)
          .insert(
            FoodsCompanion.insert(
              source: FoodSource.bls,
              externalId: const Value('B782100'),
              name: 'Doppelt',
              createdAt: testNow,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
    // … but not several rows without an externalId (own foods).
    for (final name in ['Eigenes A', 'Eigenes B']) {
      await db
          .into(db.foods)
          .insert(
            FoodsCompanion.insert(
              source: FoodSource.user,
              name: name,
              createdAt: testNow,
            ),
          );
    }
    expect(await db.select(db.foods).get(), hasLength(4));
  });

  test('"Alle Daten löschen" still works on an upgraded database', () async {
    await db
        .into(db.savedRecipes)
        .insert(
          SavedRecipesCompanion.insert(
            name: 'Linsen-Bowl',
            json: '{}',
            createdAt: testNow,
          ),
        );
    await db
        .into(db.weightEntries)
        .insert(
          WeightEntriesCompanion.insert(
            day: '2026-11-14',
            kg: 78.4,
            createdAt: testNow,
          ),
        );
    await db.deleteAllData();
    expect(await db.select(db.savedRecipes).get(), isEmpty);
    expect(await db.select(db.weightEntries).get(), isEmpty);
    expect(await db.select(db.foods).get(), isEmpty);
    expect(await db.select(db.diaryEntries).get(), isEmpty);
    expect(await db.select(db.mealSlots).get(), hasLength(4));
  });
}
