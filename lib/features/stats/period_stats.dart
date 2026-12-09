import 'package:flutter/foundation.dart';

import '../../data/database.dart';
import '../diary/day_nutrients.dart';
import '../products/nutrients.dart';
import 'stats_period.dart';

/// One bar of the chart: a day (week, month) or a week (quarter).
typedef StatsBar = ({
  /// The day, or the Monday of the week.
  String key,

  /// kcal of the day, or the week's average per day with entries; `null`
  /// when nothing was logged.
  double? kcal,
});

/// How often a food was logged.
typedef FoodCount = ({String name, int count});

/// The numbers of one [StatsPeriod]. Pure Dart: built from a list of diary
/// entries, no database.
///
/// Averages are taken over the days **with entries** only. A day the user
/// did not log is unknown, not a day with 0 kcal – counting it would make
/// the average look much lower than what was really eaten.
@immutable
class PeriodStats {
  const PeriodStats._(this.period, this.entries, this.dayTotals, this.totals);

  /// Groups [entries] by day; entries outside [period] are ignored.
  factory PeriodStats.of(StatsPeriod period, Iterable<DiaryEntry> entries) {
    final inPeriod = [
      for (final entry in entries)
        if (period.contains(entry.day)) entry,
    ];
    final byDay = <String, List<Nutrients>>{};
    for (final entry in inPeriod) {
      byDay.putIfAbsent(entry.day, () => []).add(entry.nutrients);
    }
    return PeriodStats._(
      period,
      List.unmodifiable(inPeriod),
      Map.unmodifiable({
        for (final MapEntry(:key, :value) in byDay.entries)
          key: NutrientTotals.sum(value),
      }),
      NutrientTotals.sum(inPeriod.map((entry) => entry.nutrients)),
    );
  }

  final StatsPeriod period;

  /// The entries of the period.
  final List<DiaryEntry> entries;

  /// The sums of each day with entries.
  final Map<String, NutrientTotals> dayTotals;

  /// All entries of the period added up (also counts the missing values).
  final NutrientTotals totals;

  /// How many days of the period have at least one entry.
  int get daysLogged => dayTotals.length;

  bool get isEmpty => daysLogged == 0;

  /// Average of [nutrient] per day with entries; `null` without entries.
  ///
  /// Use [averageState] to know whether it is exact ("1.850"), only a lower
  /// bound because some entries had no value ("mind. 1.850"), or unknown.
  double? average(Nutrient nutrient) =>
      isEmpty ? null : totals[nutrient].value / daysLogged;

  /// Whether every entry of the period knew [nutrient] (see [average]).
  TotalState averageState(Nutrient nutrient) => totals.stateOf(nutrient);

  /// The bars of the chart: one per day, for a quarter one per week.
  List<StatsBar> get bars {
    if (period.range != StatsRange.quarter) {
      return [
        for (final day in period.days)
          (key: day, kcal: dayTotals[day]?[Nutrient.kcal].value),
      ];
    }
    return [
      for (final monday in period.mondays)
        (key: monday, kcal: _weekAverage(monday)),
    ];
  }

  double? _weekAverage(String monday) {
    final week = StatsPeriod.containing(StatsRange.week, monday);
    final days = [
      for (final day in week.days)
        if (dayTotals[day] case final totals?) totals[Nutrient.kcal].value,
    ];
    if (days.isEmpty) return null;
    return days.reduce((a, b) => a + b) / days.length;
  }

  /// Days with entries whose kcal are within ±10 % of [goalKcal].
  int daysNearGoal(int goalKcal) => dayTotals.values.where((day) {
    final kcal = day[Nutrient.kcal].value;
    return kcal >= goalKcal * 0.9 && kcal <= goalKcal * 1.1;
  }).length;

  /// Days with entries with at least [grams] of protein.
  int daysWithProtein(double grams) => dayTotals.values
      .where((day) => day[Nutrient.protein].value >= grams)
      .length;

  /// kcal eaten minus [goalKcal] over the days with entries: negative means
  /// less than the goal. Days without entries do not count.
  double kcalBalance(int goalKcal) =>
      totals[Nutrient.kcal].value - goalKcal * daysLogged;

  /// kcal per meal (meal slot id), all days of the period added up.
  Map<int, double> get kcalByMeal {
    final byMeal = <int, double>{};
    for (final entry in entries) {
      final kcal = entry.nutrients.kcal;
      if (kcal == null || kcal <= 0) continue;
      byMeal.update(
        entry.mealSlotId,
        (sum) => sum + kcal,
        ifAbsent: () => kcal,
      );
    }
    return byMeal;
  }

  /// How many different meals have entries on a day with entries, on
  /// average (breakfast and lunch logged = 2).
  double get mealsPerDay {
    if (isEmpty) return 0;
    final meals = <String, Set<int>>{};
    for (final entry in entries) {
      meals.putIfAbsent(entry.day, () => {}).add(entry.mealSlotId);
    }
    final sum = meals.values.fold<int>(0, (sum, day) => sum + day.length);
    return sum / daysLogged;
  }

  /// The foods logged most often, at most [limit]; ties by name.
  List<FoodCount> mostFrequent({int limit = 5}) {
    final counts = <String, int>{};
    for (final entry in entries) {
      counts.update(entry.name, (count) => count + 1, ifAbsent: () => 1);
    }
    final list =
        [
          for (final MapEntry(:key, :value) in counts.entries)
            (name: key, count: value),
        ]..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0 ? byCount : a.name.compareTo(b.name);
        });
    return list.take(limit).toList();
  }

  /// The foods that gave the most of [nutrient], at most [limit].
  List<NutrientSource> mostOf(Nutrient nutrient, {int limit = 5}) =>
      topSources(entries, nutrient, limit: limit);
}
