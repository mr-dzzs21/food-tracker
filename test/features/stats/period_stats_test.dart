import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/stats/health_check.dart';
import 'package:food_tracker/features/stats/period_stats.dart';
import 'package:food_tracker/features/stats/stats_period.dart';

import '../../helpers/pump_app.dart';

var _id = 0;

/// 100 g of a food with these values per 100 g (so the values are the
/// entry's values).
DiaryEntry entry(
  String day, {
  String name = 'Essen',
  int meal = 1,
  double? kcal = 500,
  double? protein = 20,
  double? sugars = 10,
  double? salt = 1,
  double? saturatedFat = 5,
  double? fibre = 8,
}) => DiaryEntry(
  id: ++_id,
  day: day,
  mealSlotId: meal,
  name: name,
  amount: 100,
  isLiquid: false,
  kcal: kcal,
  protein: protein,
  sugars: sugars,
  salt: salt,
  saturatedFat: saturatedFat,
  fibre: fibre,
  createdAt: testNow,
);

void main() {
  group('StatsPeriod', () {
    test('week: Monday to Sunday', () {
      final week = StatsPeriod.containing(StatsRange.week, '2026-11-14');
      expect((week.first, week.last), ('2026-11-09', '2026-11-15'));
      expect(week.days, hasLength(7));
      expect(week.previous.first, '2026-11-02');
      expect(week.next.first, '2026-11-16');
    });

    test('month: the calendar month, also February and December', () {
      final nov = StatsPeriod.containing(StatsRange.month, '2026-11-14');
      expect((nov.first, nov.last), ('2026-11-01', '2026-11-30'));
      expect(nov.days, hasLength(30));
      final feb = StatsPeriod.containing(StatsRange.month, '2028-02-10');
      expect(feb.last, '2028-02-29');
      final dec = StatsPeriod.containing(StatsRange.month, '2026-12-31');
      expect((dec.first, dec.last), ('2026-12-01', '2026-12-31'));
      expect(dec.next.first, '2027-01-01');
      expect(nov.previous.first, '2026-10-01');
    });

    test('quarter: 13 whole weeks ending with the week of the day', () {
      final quarter = StatsPeriod.containing(StatsRange.quarter, '2026-11-14');
      expect(quarter.last, '2026-11-15');
      expect(quarter.first, '2026-08-17');
      expect(quarter.days, hasLength(91));
      expect(quarter.mondays, hasLength(13));
      expect(quarter.mondays.last, '2026-11-09');
      // The previous block ends the day before.
      expect(quarter.previous.last, '2026-08-16');
    });

    test('days so far and equality', () {
      final week = StatsPeriod.containing(StatsRange.week, '2026-11-14');
      expect(week.daysUntil('2026-11-14'), 6);
      expect(week.daysUntil('2026-12-01'), 7);
      expect(week, StatsPeriod.containing(StatsRange.week, '2026-11-10'));
      expect(
        week,
        isNot(StatsPeriod.containing(StatsRange.month, '2026-11-10')),
      );
    });
  });

  test(
    'loggingStreak: today counts once logged, otherwise up to yesterday',
    () {
      final days = {'2026-11-11', '2026-11-12', '2026-11-13'};
      expect(loggingStreak(days, '2026-11-13'), 3);
      // Nothing logged today yet: the streak is not broken.
      expect(loggingStreak(days, '2026-11-14'), 3);
      // A day missed.
      expect(loggingStreak(days, '2026-11-15'), 0);
      expect(loggingStreak({...days, '2026-11-14'}, '2026-11-14'), 4);
    },
  );

  group('PeriodStats', () {
    final week = StatsPeriod.containing(StatsRange.week, '2026-11-14');

    test('averages over the days with entries; ignores other days', () {
      final stats = PeriodStats.of(week, [
        entry('2026-11-09', kcal: 1800),
        entry('2026-11-10', kcal: 1000),
        entry('2026-11-10', kcal: 400),
        entry('2026-11-20', kcal: 9999),
      ]);
      expect(stats.daysLogged, 2);
      expect(stats.average(Nutrient.kcal), 1600);
      expect(stats.bars.map((bar) => bar.kcal), [
        1800,
        1400,
        null,
        null,
        null,
        null,
        null,
      ]);
    });

    test('quarter bars: the average per logged day of each week', () {
      final quarter = StatsPeriod.containing(StatsRange.quarter, '2026-11-14');
      final stats = PeriodStats.of(quarter, [
        entry('2026-11-09', kcal: 2000),
        entry('2026-11-11', kcal: 1000),
        entry('2026-08-17', kcal: 1700),
      ]);
      final bars = stats.bars;
      expect(bars, hasLength(13));
      expect(bars.first, (key: '2026-08-17', kcal: 1700.0));
      expect(bars.last, (key: '2026-11-09', kcal: 1500.0));
      expect(bars[5].kcal, isNull);
    });

    test('goal: days near it, protein days and the kcal balance', () {
      final stats = PeriodStats.of(week, [
        entry('2026-11-09', kcal: 1900, protein: 130),
        entry('2026-11-10', kcal: 2400, protein: 60),
        entry('2026-11-11', kcal: 1500, protein: 125),
      ]);
      // Goal 2,000: 1,900 is within 10 %, 2,400 and 1,500 are not.
      expect(stats.daysNearGoal(2000), 1);
      expect(stats.daysWithProtein(120), 2);
      // 5,800 eaten, 6,000 planned.
      expect(stats.kcalBalance(2000), -200);
    });

    test(
      'meals: kcal per meal, meals per day, most frequent and most kcal',
      () {
        final stats = PeriodStats.of(week, [
          entry('2026-11-09', meal: 1, name: 'Müsli', kcal: 400),
          entry('2026-11-09', meal: 2, name: 'Nudeln', kcal: 700),
          entry('2026-11-09', meal: 4, name: 'Apfel', kcal: 80),
          entry('2026-11-10', meal: 1, name: 'Müsli', kcal: 400),
          entry('2026-11-10', meal: 1, name: 'Kaffee', kcal: 0),
        ]);
        expect(stats.kcalByMeal, {1: 800, 2: 700, 4: 80});
        // 3 meals, then 1.
        expect(stats.mealsPerDay, 2);
        expect(stats.mostFrequent(limit: 2), [
          (name: 'Müsli', count: 2),
          (name: 'Apfel', count: 1),
        ]);
        expect(stats.mostOf(Nutrient.kcal, limit: 2).map((s) => s.name), [
          'Müsli',
          'Nudeln',
        ]);
      },
    );
  });

  group('healthChecks', () {
    final week = StatsPeriod.containing(StatsRange.week, '2026-11-14');
    HealthLevel levelOf(List<HealthCheck> checks, HealthTopic topic) =>
        checks.firstWhere((check) => check.topic == topic).level;

    test('limits and minimums with a margin of 25 %', () {
      final checks = healthChecks(
        PeriodStats.of(week, [
          // One day: sugars 100 (a bit high), salt 9 (high), saturates 15
          // (good), fibre 25 (a bit low), protein 30 (low), 1 meal (low).
          entry(
            '2026-11-09',
            sugars: 100,
            salt: 9,
            saturatedFat: 15,
            fibre: 25,
            protein: 30,
          ),
        ]),
      );
      expect(levelOf(checks, HealthTopic.sugars), HealthLevel.aBitHigh);
      expect(levelOf(checks, HealthTopic.salt), HealthLevel.high);
      expect(levelOf(checks, HealthTopic.saturatedFat), HealthLevel.good);
      expect(levelOf(checks, HealthTopic.fibre), HealthLevel.aBitLow);
      expect(levelOf(checks, HealthTopic.protein), HealthLevel.low);
      expect(levelOf(checks, HealthTopic.meals), HealthLevel.low);
      // The tip goes to the first clear one: salt.
      expect(healthTipFor(checks)?.topic, HealthTopic.salt);
    });

    test('the protein goal replaces the reference; unknown stays unknown', () {
      final stats = PeriodStats.of(week, [
        for (final meal in [1, 2, 3])
          entry('2026-11-09', meal: meal, protein: 40, sugars: null),
      ]);
      // 120 g protein: fine for the reference 50 g, a bit low for 150 g.
      expect(
        levelOf(healthChecks(stats), HealthTopic.protein),
        HealthLevel.good,
      );
      expect(
        levelOf(healthChecks(stats, proteinGoal: 150), HealthTopic.protein),
        HealthLevel.aBitLow,
      );
      expect(
        levelOf(healthChecks(stats), HealthTopic.sugars),
        HealthLevel.unknown,
      );
      expect(levelOf(healthChecks(stats), HealthTopic.meals), HealthLevel.good);
    });

    test('all fine: no tip', () {
      final checks = healthChecks(
        PeriodStats.of(week, [
          for (final meal in [1, 2, 3])
            entry('2026-11-09', meal: meal, protein: 30, fibre: 12),
        ]),
      );
      expect(checks.every((check) => check.level.isGood), isTrue);
      expect(healthTipFor(checks), isNull);
    });
  });
}
