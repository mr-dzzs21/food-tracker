import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../data/database.dart';
import '../../data/settings_repository.dart';
import '../goals/calculator.dart';
import 'fasting.dart';

/// The fasts in the database: at most one runs at a time.
class FastingRepository {
  FastingRepository(this._db, this._clock, {this.minorCheck});
  final Future<bool> Function()? minorCheck;

  final AppDatabase _db;
  final Clock _clock;

  SimpleSelectStatement<$FastingSessionsTable, FastingSession> _active() =>
      _db.select(_db.fastingSessions)
        ..where((f) => f.endedAt.isNull())
        ..orderBy([(f) => OrderingTerm.desc(f.startedAt)])
        ..limit(1);

  /// The running fast, or null.
  Stream<FastingSession?> watchActive() =>
      _active().watchSingleOrNull().asyncMap((session) async {
        if (session == null) return null;
        // A previous app version could start a fast for a known minor.
        // Never re-arm its alert or show an active countdown on upgrade.
        if (!await _blocked()) return session;
        await (_db.delete(
          _db.fastingSessions,
        )..where((f) => f.id.equals(session.id) & f.endedAt.isNull())).go();
        return null;
      });

  Future<bool> _blocked() async {
    final age = (await _db.select(_db.userGoal).getSingleOrNull())?.age;
    return (age != null && isMinor(age)) || (await minorCheck?.call() ?? false);
  }

  /// Starts a fast with [plan] now. While one runs, nothing changes.
  Future<void> start(FastingPlan plan) => _db.transaction(() async {
    if (await _blocked()) return;
    if (await _active().getSingleOrNull() != null) return;
    await _db
        .into(_db.fastingSessions)
        .insert(
          FastingSessionsCompanion.insert(
            startedAt: _clock.now(),
            fastHours: plan.fastHours,
          ),
        );
  });

  /// Ends the running fast now (nothing happens without one).
  Future<void> end() =>
      (_db.update(_db.fastingSessions)..where((f) => f.endedAt.isNull())).write(
        FastingSessionsCompanion(endedAt: Value(_clock.now())),
      );

  /// Moves the start of the running fast to [startedAt]: earlier, or later
  /// as a planned start (at most [maxPlannedStartAhead] from now).
  Future<void> changeStart(DateTime startedAt) {
    final latest = _clock.now().add(maxPlannedStartAhead);
    return (_db.update(
      _db.fastingSessions,
    )..where((f) => f.endedAt.isNull())).write(
      FastingSessionsCompanion(
        startedAt: Value(startedAt.isAfter(latest) ? latest : startedAt),
      ),
    );
  }

  /// Removes the running (or planned) fast without keeping it.
  Future<void> cancel() =>
      (_db.delete(_db.fastingSessions)..where((f) => f.endedAt.isNull())).go();

  /// Gives the running fast another plan.
  Future<void> changePlan(FastingPlan plan) =>
      (_db.update(_db.fastingSessions)..where((f) => f.endedAt.isNull())).write(
        FastingSessionsCompanion(fastHours: Value(plan.fastHours)),
      );
}

final fastingRepositoryProvider = Provider<FastingRepository>(
  (ref) => FastingRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    minorCheck: () => ref.read(minorSettingProvider.future),
  ),
);

/// The running fast, or null.
final activeFastProvider = StreamProvider<FastingSession?>(
  (ref) => ref.watch(fastingRepositoryProvider).watchActive(),
);

/// The plan for the next fast ([defaultFastingPlan] until changed).
class FastingPlanSetting extends AsyncNotifier<FastingPlan> {
  static const key = 'fasting_plan_hours';

  @override
  Future<FastingPlan> build() async =>
      FastingPlan.ofHours(
        await ref.read(sharedPreferencesProvider).getInt(key),
      ) ??
      defaultFastingPlan;

  Future<void> set(FastingPlan plan) async {
    state = AsyncData(plan);
    await ref.read(sharedPreferencesProvider).setInt(key, plan.fastHours);
  }
}

final fastingPlanProvider =
    AsyncNotifierProvider<FastingPlanSetting, FastingPlan>(
      FastingPlanSetting.new,
    );

/// Whether the user has seen who should not fast (shown before the first
/// fast).
class FastingHintSetting extends AsyncNotifier<bool> {
  static const key = 'fasting_adult_confirmed_v2';

  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(key) ?? false;

  Future<void> markSeen() async {
    state = const AsyncData(true);
    await ref.read(sharedPreferencesProvider).setBool(key, true);
  }
}

final fastingHintSeenProvider = AsyncNotifierProvider<FastingHintSetting, bool>(
  FastingHintSetting.new,
);
