import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../data/database.dart';

/// Lowest and highest weight the app accepts, in kg.
const minWeightKg = 20.0;
const maxWeightKg = 400.0;

/// The user's weight over time: at most one value per day.
class WeightRepository {
  WeightRepository(this._db, this._clock);

  final AppDatabase _db;
  final Clock _clock;

  /// The weights from [first] to [last] (`yyyy-MM-dd`, both included),
  /// oldest first.
  Stream<List<WeightEntry>> watchBetween(String first, String last) =>
      (_db.select(_db.weightEntries)
            ..where((w) => w.day.isBetweenValues(first, last))
            ..orderBy([(w) => OrderingTerm.asc(w.day)]))
          .watch();

  /// The [limit] latest weights, newest first.
  Stream<List<WeightEntry>> watchLatest({int limit = 5}) =>
      (_db.select(_db.weightEntries)
            ..orderBy([(w) => OrderingTerm.desc(w.day)])
            ..limit(limit))
          .watch();

  /// Saves [kg] for [day]; a weight already saved for that day is replaced.
  /// Throws an [ArgumentError] outside [minWeightKg]–[maxWeightKg].
  Future<void> save(String day, double kg) async {
    if (!isDayKey(day)) throw ArgumentError.value(day, 'day');
    if (kg.isNaN || kg < minWeightKg || kg > maxWeightKg) {
      throw ArgumentError.value(kg, 'kg');
    }
    await _db
        .into(_db.weightEntries)
        .insert(
          WeightEntriesCompanion.insert(
            day: day,
            kg: kg,
            createdAt: _clock.now(),
          ),
          onConflict: DoUpdate(
            (_) => WeightEntriesCompanion(
              kg: Value(kg),
              createdAt: Value(_clock.now()),
            ),
            target: [_db.weightEntries.day],
          ),
        );
  }

  Future<void> delete(String day) =>
      (_db.delete(_db.weightEntries)..where((w) => w.day.equals(day))).go();
}

final weightRepositoryProvider = Provider<WeightRepository>(
  (ref) =>
      WeightRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// The weights of a period (first and last day), oldest first.
final weightsBetweenProvider = StreamProvider.autoDispose
    .family<List<WeightEntry>, ({String first, String last})>(
      (ref, range) => ref
          .watch(weightRepositoryProvider)
          .watchBetween(range.first, range.last),
    );

/// The five latest weights, newest first (the sheet's list, the current
/// weight).
final latestWeightsProvider = StreamProvider.autoDispose<List<WeightEntry>>(
  (ref) => ref.watch(weightRepositoryProvider).watchLatest(),
);
