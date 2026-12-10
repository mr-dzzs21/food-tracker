import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';

// Water: how much was drunk per day ("Heute": "+ 250 ml"), the daily goal
// and the size of one glass. Kept apart from the diary: water has no
// nutrients, and a separate counter is what people expect (one tap).

/// Most water a day can hold, in ml – a typo guard, not advice.
const maxWaterMlPerDay = 10000;

/// The daily goal the app starts with: 2 litres. The DGE recommends about
/// 1.5 l from drinks for adults (more when it is hot or with sport); 2 l is
/// the round number most people know and other apps use. The user can
/// change it.
const defaultWaterGoalMl = 2000;

/// Goals the user can choose, in ml.
const waterGoalChoicesMl = [1500, 2000, 2500, 3000, 3500];

/// The glass the app starts with, and the sizes the user can choose.
const defaultWaterGlassMl = 250;
const waterGlassChoicesMl = [200, 250, 330, 500];

/// The water of each day.
class WaterRepository {
  WaterRepository(this._db, this._clock);

  final AppDatabase _db;
  final Clock _clock;

  /// The ml drunk on [day] (`yyyy-MM-dd`), 0 when nothing is saved.
  Stream<int> watchDay(String day) =>
      (_db.select(_db.waterDays)..where((w) => w.day.equals(day)))
          .watchSingleOrNull()
          .map((row) => row?.ml ?? 0);

  /// Adds [deltaMl] (negative to remove) to [day], never below 0 or above
  /// [maxWaterMlPerDay]. One statement, so two quick taps cannot lose one.
  Future<void> add(String day, int deltaMl) async {
    if (!isDayKey(day)) throw ArgumentError.value(day, 'day');
    await _db.customUpdate(
      'INSERT INTO water_days (day, ml, updated_at) '
      'VALUES (?1, MAX(0, MIN(?2, ?3)), ?4) '
      'ON CONFLICT(day) DO UPDATE SET '
      'ml = MAX(0, MIN(ml + ?2, ?3)), updated_at = ?4',
      variables: [
        Variable.withString(day),
        Variable.withInt(deltaMl),
        Variable.withInt(maxWaterMlPerDay),
        Variable.withDateTime(_clock.now()),
      ],
      updates: {_db.waterDays},
    );
    // A day back at 0 is no day with water.
    await (_db.delete(
      _db.waterDays,
    )..where((w) => w.day.equals(day) & w.ml.equals(0))).go();
  }

  /// Sets the water of [day] to [ml] (clamped to 0–[maxWaterMlPerDay]); 0
  /// removes the day.
  Future<void> set(String day, int ml) async {
    if (!isDayKey(day)) throw ArgumentError.value(day, 'day');
    final value = ml.clamp(0, maxWaterMlPerDay);
    if (value == 0) {
      await (_db.delete(_db.waterDays)..where((w) => w.day.equals(day))).go();
      return;
    }
    await _db
        .into(_db.waterDays)
        .insertOnConflictUpdate(
          WaterDaysCompanion.insert(
            day: day,
            ml: value,
            updatedAt: _clock.now(),
          ),
        );
  }
}

final waterRepositoryProvider = Provider<WaterRepository>(
  (ref) =>
      WaterRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// The ml drunk on a day.
final waterOfDayProvider = StreamProvider.autoDispose.family<int, String>(
  (ref, day) => ref.watch(waterRepositoryProvider).watchDay(day),
);

/// The daily water goal in ml ([defaultWaterGoalMl] until changed).
class WaterGoalSetting extends AsyncNotifier<int> {
  static const key = 'water_goal_ml';

  @override
  Future<int> build() async =>
      await ref.read(sharedPreferencesProvider).getInt(key) ??
      defaultWaterGoalMl;

  Future<void> set(int ml) async {
    state = AsyncData(ml);
    await ref.read(sharedPreferencesProvider).setInt(key, ml);
  }
}

final waterGoalProvider = AsyncNotifierProvider<WaterGoalSetting, int>(
  WaterGoalSetting.new,
);

/// The size of one glass in ml: what "+" adds ([defaultWaterGlassMl] until
/// changed).
class WaterGlassSetting extends AsyncNotifier<int> {
  static const key = 'water_glass_ml';

  @override
  Future<int> build() async =>
      await ref.read(sharedPreferencesProvider).getInt(key) ??
      defaultWaterGlassMl;

  Future<void> set(int ml) async {
    state = AsyncData(ml);
    await ref.read(sharedPreferencesProvider).setInt(key, ml);
  }
}

final waterGlassProvider = AsyncNotifierProvider<WaterGlassSetting, int>(
  WaterGlassSetting.new,
);
