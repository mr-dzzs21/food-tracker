import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../core/clock.dart';
import '../features/diary/diary_repository.dart';
import '../features/fasting/fasting.dart';
import '../features/goals/calculator.dart';
import '../features/recipes/recipe.dart';
import '../features/water/water_repository.dart' show maxWaterMlPerDay;
import '../features/weight/weight_repository.dart' as weights;
import 'database.dart';
import 'settings_repository.dart' show aiMinimumAge;

class BackupTooLarge implements Exception {
  const BackupTooLarge();
}

typedef DiarySummary = ({
  int entries,
  int foods,
  int weights,
  int recipes,
  int waterDays,
  int fasts,
  int? goal,
  String? first,
  String? last,
});

/// This version is meaningful only on the current database connection.
/// A change of amount, text or recipe need not change any visible count.
typedef RestoreTarget = ({
  DiarySummary summary,
  int writes,
  int externalChanges,
});

Future<RestoreTarget> inspectRestoreTarget(AppDatabase db) =>
    db.transaction(() async {
      final row = await db
          .customSelect(
            'SELECT total_changes() AS writes, data_version FROM pragma_data_version',
          )
          .getSingle();
      return (
        summary: await currentDiarySummary(db),
        writes: row.read<int>('writes'),
        externalChanges: row.read<int>('data_version'),
      );
    });

/// Counts only. The preview does not load a second copy of the current diary.
Future<DiarySummary> currentDiarySummary(AppDatabase db) async {
  final row = await db.customSelect('''
    SELECT COUNT(*) AS entries, MIN(day) AS first_day, MAX(day) AS last_day,
           (SELECT COUNT(*) FROM foods) AS foods,
           (SELECT COUNT(*) FROM weight_entries) AS weights,
           (SELECT COUNT(*) FROM saved_recipes) AS recipes,
           (SELECT COUNT(*) FROM water_days) AS water,
           (SELECT COUNT(*) FROM fasting_sessions WHERE ended_at IS NOT NULL) AS fasts,
           (SELECT kcal FROM user_goal WHERE id = 1) AS goal
    FROM diary_entries
  ''').getSingle();
  return (
    entries: row.read<int>('entries'),
    foods: row.read<int>('foods'),
    weights: row.read<int>('weights'),
    recipes: row.read<int>('recipes'),
    waterDays: row.read<int>('water'),
    fasts: row.read<int>('fasts'),
    goal: row.readNullable<int>('goal'),
    first: row.readNullable<String>('first_day'),
    last: row.readNullable<String>('last_day'),
  );
}

const maxBackupBytes = 32 * 1024 * 1024;
final _magic = ascii.encode('MEALTRACK01');

/// Fixed derivation parameters. Never take work factors from an imported file.
Future<SecretKey> _key(String pass, List<int> salt) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: 600000,
  bits: 256,
).deriveKeyFromPassword(password: pass, nonce: salt);

// Keep the isolate closure outside export(), whose scope also holds
// the SQLite handle. Only serializable data can cross this boundary.
Future<Uint8List> _encryptSnapshot(Map<String, Object?> data, String pass) =>
    Isolate.run(() => _seal(data, pass));

Future<Uint8List> _seal(Map<String, Object?> data, String pass) async {
  // Verify export and import agree before the user relies on this file.
  DiaryBackup._(data);
  final clear = utf8.encode(jsonEncode(data));
  if (clear.length + 64 > maxBackupBytes) {
    throw const BackupTooLarge();
  }
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final box = await AesGcm.with256bits().encrypt(
    clear,
    secretKey: await _key(pass, salt),
    aad: _magic,
  );
  return Uint8List.fromList([..._magic, ...salt, ...box.concatenation()]);
}

Future<Map<String, Object?>> _open(Uint8List bytes, String pass) async {
  if (bytes.length < 56 ||
      bytes.length > maxBackupBytes ||
      ascii.decode(bytes.sublist(0, _magic.length)) != 'MEALTRACK01') {
    throw const FormatException('Not a Mealtrack backup');
  }
  final salt = bytes.sublist(_magic.length, _magic.length + 16);
  final box = SecretBox.fromConcatenation(
    bytes.sublist(_magic.length + 16),
    nonceLength: 12,
    macLength: 16,
  );
  final plain = await AesGcm.with256bits().decrypt(
    box,
    secretKey: await _key(pass, salt),
    aad: _magic,
  );
  return jsonDecode(utf8.decode(plain)) as Map<String, Object?>;
}

/// A snapshot of diary data only. No installation id, consent, store
/// credentials, notifications or pending AI requests go into the file.
class DiaryBackup {
  DiaryBackup._(Map<String, Object?> data) {
    if (data['version'] != 1) throw const FormatException('Backup version');
    // Optional since the original version-1 files did not include these.
    _minor = data['under18'] as bool? ?? false;
    _blockAi = data['under16'] as bool? ?? false;
    List<T> rows<T>(String table, T Function(Map<String, dynamic>) decode) {
      final result = <T>[];
      for (final row in data[table] as List<Object?>) {
        final map = row! as Map<String, dynamic>;
        for (final v in map.values) {
          if (v is num && !v.isFinite) {
            throw const FormatException('Invalid number');
          }
        }
        result.add(decode(map));
      }
      return result;
    }

    mealSlots = rows('mealSlots', MealSlot.fromJson);
    foods = rows('foods', Food.fromJson);
    diaryEntries = rows('diaryEntries', DiaryEntry.fromJson);
    weightEntries = rows('weightEntries', WeightEntry.fromJson);
    savedRecipes = rows('savedRecipes', SavedRecipeRow.fromJson);
    userGoal = rows('userGoal', UserGoalRow.fromJson);
    waterDays = rows('waterDays', WaterDay.fromJson);
    fastingSessions = rows('fastingSessions', FastingSession.fromJson);

    if (!mealSlots.any((s) => !s.isHidden) ||
        mealSlots.any(
          (s) =>
              s.position < 0 ||
              (s.startMinute != null &&
                  (s.startMinute! < 0 || s.startMinute! >= 1440)),
        ) ||
        userGoal.length > 1 ||
        userGoal.any((g) => g.id != 1 || g.kcal <= 0) ||
        weightEntries.any(
          (e) =>
              !isDayKey(e.day) ||
              e.kg < weights.minWeightKg ||
              e.kg > weights.maxWeightKg,
        ) ||
        waterDays.any(
          (e) => !isDayKey(e.day) || e.ml < 0 || e.ml > maxWaterMlPerDay,
        ) ||
        fastingSessions.any(
          (e) => e.endedAt == null || FastingPlan.ofHours(e.fastHours) == null,
        ) ||
        savedRecipes.any((r) => Recipe.fromJson(jsonDecode(r.json)) == null)) {
      throw const FormatException('Invalid backup rows');
    }
    bool duplicates<T>(Iterable<T> keys) => keys.toSet().length != keys.length;
    if (duplicates(diaryEntries.map((e) => e.id)) ||
        duplicates(weightEntries.map((e) => e.day)) ||
        duplicates(weightEntries.map((e) => e.id)) ||
        duplicates(waterDays.map((e) => e.day)) ||
        duplicates(fastingSessions.map((e) => e.id)) ||
        duplicates(savedRecipes.map((e) => e.id)) ||
        duplicates(foods.map((e) => e.barcode).nonNulls) ||
        duplicates(
          foods
              .where((e) => e.externalId != null)
              .map((e) => (e.source, e.externalId)),
        )) {
      throw const FormatException('Duplicate backup rows');
    }
    final slots = mealSlots.map((e) => e.id).toSet();
    final known = foods.map((e) => e.id).toSet();
    if (slots.length != mealSlots.length ||
        known.length != foods.length ||
        diaryEntries.any(
          (e) =>
              !isDayKey(e.day) ||
              e.amount <= 0 ||
              e.amount > DiaryRepository.maxAmount ||
              !slots.contains(e.mealSlotId) ||
              (e.foodId != null && !known.contains(e.foodId)),
        )) {
      throw const FormatException('Invalid diary');
    }
    for (final food in foods) {
      final url = food.imageUrl;
      if (url != null) {
        final uri = Uri.tryParse(url);
        if (uri == null ||
            uri.scheme != 'https' ||
            !uri.host.endsWith('.openfoodfacts.org')) {
          throw const FormatException('Invalid product photo');
        }
      }
    }
  }

  late final List<MealSlot> mealSlots;
  late final List<Food> foods;
  late final List<DiaryEntry> diaryEntries;
  late final List<WeightEntry> weightEntries;
  late final List<SavedRecipeRow> savedRecipes;
  late final List<UserGoalRow> userGoal;
  late final List<WaterDay> waterDays;
  late final List<FastingSession> fastingSessions;

  static Future<Uint8List> export(
    AppDatabase db,
    String pass, {
    bool under18 = false,
    bool under16 = false,
  }) async {
    if (pass.trim().length < 12) throw ArgumentError('Passphrase too short');
    final data = await db.transaction(
      () async => <String, Object?>{
        'version': 1,
        if (under18 || under16) 'under18': true,
        if (under16) 'under16': true,
        'mealSlots': [
          for (final row in await db.select(db.mealSlots).get()) row.toJson(),
        ],
        'foods': [
          for (final row in await db.select(db.foods).get()) row.toJson(),
        ],
        'diaryEntries': [
          for (final row in await db.select(db.diaryEntries).get())
            row.toJson(),
        ],
        'weightEntries': [
          for (final row in await db.select(db.weightEntries).get())
            row.toJson(),
        ],
        'savedRecipes': [
          for (final row in await db.select(db.savedRecipes).get())
            row.toJson(),
        ],
        'userGoal': [
          for (final row in await db.select(db.userGoal).get()) row.toJson(),
        ],
        'waterDays': [
          for (final row in await db.select(db.waterDays).get()) row.toJson(),
        ],
        'fastingSessions': [
          for (final row in await db.select(db.fastingSessions).get())
            if (row.endedAt != null) row.toJson(),
        ],
      },
    );
    return _encryptSnapshot(data, pass);
  }

  static Future<DiaryBackup> decode(Uint8List bytes, String pass) =>
      Isolate.run(() async => DiaryBackup._(await _open(bytes, pass)));

  /// Full replacement, so restoring the same file twice never duplicates
  /// meals. Drift rolls the entire transaction back on any constraint error.
  Future<void> restore(AppDatabase db, {RestoreTarget? expected}) async {
    await db.transaction(() async {
      if (expected != null && await inspectRestoreTarget(db) != expected) {
        throw StateError('The destination changed during restore');
      }
      db.session++;
      await db.delete(db.fastingSessions).go();
      await db.delete(db.waterDays).go();
      await db.delete(db.userGoal).go();
      await db.delete(db.savedRecipes).go();
      await db.delete(db.weightEntries).go();
      await db.delete(db.diaryEntries).go();
      await db.delete(db.foods).go();
      await db.delete(db.mealSlots).go();

      await db.batch((b) {
        b.insertAll(db.mealSlots, mealSlots);
        b.insertAll(db.foods, foods);
        b.insertAll(db.diaryEntries, diaryEntries);
        b.insertAll(db.weightEntries, weightEntries);
        b.insertAll(db.savedRecipes, savedRecipes);
        b.insertAll(db.userGoal, userGoal);
        b.insertAll(db.waterDays, waterDays);
        b.insertAll(db.fastingSessions, fastingSessions);
      });
    });
  }

  late final bool _minor;
  late final bool _blockAi;
  bool get under16 =>
      _blockAi || (userGoal.firstOrNull?.age ?? aiMinimumAge) < aiMinimumAge;
  bool get under18 =>
      _minor ||
      under16 ||
      (userGoal.isNotEmpty && isMinor(userGoal.single.age ?? adultAge));

  DiarySummary get summary {
    String? first;
    String? last;
    for (final entry in diaryEntries) {
      if (first == null || entry.day.compareTo(first) < 0) first = entry.day;
      if (last == null || entry.day.compareTo(last) > 0) last = entry.day;
    }
    return (
      entries: diaryEntries.length,
      foods: foods.length,
      weights: weightEntries.length,
      recipes: savedRecipes.length,
      waterDays: waterDays.length,
      fasts: fastingSessions.length,
      first: first,
      last: last,
      goal: userGoal.firstOrNull?.kcal,
    );
  }
}
