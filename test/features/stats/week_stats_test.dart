import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/clock.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/diary_repository.dart';
import 'package:food_tracker/features/diary/streak.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/features/stats/stats_period.dart';
import 'package:food_tracker/features/stats/stats_providers.dart';
import 'package:food_tracker/features/stats/week_stats.dart';
import 'package:food_tracker/features/stats/week_title.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

/// Monday of the test week (testNow is Saturday, 14 Nov 2026, ISO week 46).
const monday = '2026-11-09';

var _nextId = 1;

/// A diary entry of [amount] g with values per 100 g.
DiaryEntry entry(
  String day, {
  double amount = 100,
  double? kcal = 500,
  double? protein = 20,
  double? carbs = 60,
  double? fat = 10,
}) => DiaryEntry(
  id: _nextId++,
  day: day,
  mealSlotId: 1,
  name: 'Test',
  amount: amount,
  isLiquid: false,
  kcal: kcal,
  protein: protein,
  carbs: carbs,
  fat: fat,
  createdAt: testNow,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('de');
    await initializeDateFormatting('en');
  });

  group('ISO week', () {
    test('the week year is the year of the Thursday', () {
      expect(isoWeekYear('2026-11-14'), 2026);
      expect(isoWeekYear('2027-01-03'), 2026); // week 53 of 2026
      expect(isoWeekYear('2025-12-29'), 2026); // week 1 of 2026
      expect(isoWeekNumber('2027-01-03'), 53);
    });

    test('currentMonday follows the clock', () {
      expect(currentMonday(Clock.fixed(testNow)), monday);
      // Sunday still belongs to the week that started on Monday.
      expect(currentMonday(Clock.fixed(DateTime(2026, 11, 15, 23))), monday);
      expect(currentMonday(Clock.fixed(DateTime(2026, 11, 16))), '2026-11-16');
    });
  });

  group('weekTitle', () {
    final de = lookupAppLocalizations(const Locale('de'));
    final en = lookupAppLocalizations(const Locale('en'));

    String title(String week, AppLocalizations l10n) =>
        weekTitle(week, current: monday, l10n: l10n);

    test('the current week is "Diese Woche"', () {
      expect(title(monday, de), 'Diese Woche');
      expect(title(monday, en), 'This week');
    });

    test('a past week inside one month', () {
      expect(title('2026-11-02', de), 'KW 45 · 2.–8. Nov.');
      expect(title('2026-11-02', en), 'Week 45 · Nov 2–8');
    });

    test('a week across two months', () {
      expect(title('2026-10-26', de), 'KW 44 · 26. Okt. – 1. Nov.');
      expect(title('2026-10-26', en), 'Week 44 · Oct 26 – Nov 1');
    });

    test('a week of another year shows the year', () {
      expect(title('2025-11-10', de), 'KW 46/2025 · 10.–16. Nov.');
      expect(title('2025-11-10', en), 'Week 46/2025 · Nov 10–16');
      // 29 Dec 2025 – 4 Jan 2026 is week 1 of 2026: no year needed.
      expect(title('2025-12-29', de), 'KW 1 · 29. Dez. – 4. Jan.');
    });
  });

  group('periodStatsProvider and selectedPeriodProvider', () {
    late AppDatabase db;

    setUp(() => db = newTestDatabase());
    tearDown(() => db.close());

    ProviderContainer container() =>
        ProviderContainer.test(overrides: testOverrides(db: db));

    test('loads the period and the one before from the database', () async {
      final repo = DiaryRepository(db, Clock.fixed(testNow));
      final food = await db
          .into(db.foods)
          .insertReturning(
            FoodsCompanion.insert(
              source: FoodSource.user,
              name: 'Brot',
              kcal: const Value(250),
              createdAt: testNow,
            ),
          );
      final slotId = (await db.select(db.mealSlots).get()).first.id;
      for (final day in ['2026-11-08', '2026-11-09', '2026-11-15']) {
        await repo.addEntry(
          food: food,
          amount: 200,
          day: day,
          mealSlotId: slotId,
        );
      }

      final c = container();
      final week = StatsPeriod.containing(StatsRange.week, monday);
      // Riverpod pauses providers without listeners; listen, then read.
      final subscription = c.listen(
        periodStatsProvider(week).future,
        (_, _) {},
      );
      final data = await subscription.read();
      expect(data.current.daysLogged, 2); // the Sunday before is not in it
      expect(data.current.average(Nutrient.kcal), 500);
      expect(data.previous.daysLogged, 1);

      final days = c.listen(loggedDaysProvider.future, (_, _) {});
      expect(await days.read(), {'2026-11-08', '2026-11-09', '2026-11-15'});
    });

    test('a new day moves the current period on, not a picked one', () {
      var now = DateTime(2026, 11, 15, 23, 50); // Sunday
      final c = ProviderContainer.test(
        overrides: testOverrides(db: db, clock: Clock(() => now)),
      );
      expect(c.read(selectedPeriodProvider).first, '2026-11-09');

      now = DateTime(2026, 11, 16, 7); // Monday
      c.read(todayProvider.notifier).refresh();
      expect(c.read(selectedPeriodProvider).first, '2026-11-16');
      expect(c.read(selectedPeriodProvider.notifier).isCurrent, isTrue);

      c.read(selectedPeriodProvider.notifier).previous();
      now = DateTime(2026, 11, 23, 7);
      c.read(todayProvider.notifier).refresh();
      expect(c.read(selectedPeriodProvider).first, '2026-11-09');
    });

    test('starts at this week, goes back, never into the future', () {
      final c = container();
      final notifier = c.read(selectedPeriodProvider.notifier);
      expect(c.read(selectedPeriodProvider).first, monday);
      expect(notifier.isCurrent, isTrue);

      notifier.next();
      expect(c.read(selectedPeriodProvider).first, monday);

      notifier
        ..previous()
        ..previous();
      expect(c.read(selectedPeriodProvider).first, '2026-10-26');
      expect(notifier.isCurrent, isFalse);

      notifier
        ..next()
        ..next()
        ..next();
      expect(c.read(selectedPeriodProvider).first, monday);
    });

    test('another range keeps the time: today, or the end of a past period; '
        'a week bar of the three months opens that week', () {
      final c = container();
      final notifier = c.read(selectedPeriodProvider.notifier)
        ..setRange(StatsRange.month);
      expect(c.read(selectedPeriodProvider).first, '2026-11-01');
      notifier
        ..previous()
        ..setRange(StatsRange.week);
      // The last week of October.
      expect(c.read(selectedPeriodProvider).first, '2026-10-26');
      notifier.setRange(StatsRange.quarter);
      expect(c.read(selectedPeriodProvider).last, '2026-11-01');
      notifier.showWeek('2026-09-07');
      expect(
        c.read(selectedPeriodProvider),
        StatsPeriod.containing(StatsRange.week, '2026-09-07'),
      );
    });
  });

  group('periodTitle', () {
    late AppLocalizations de;

    setUpAll(() async {
      de = await AppLocalizations.delegate.load(const Locale('de'));
    });

    test('month: "Dieser Monat", past months by name, other years with it', () {
      String title(String day) => periodTitle(
        StatsPeriod.containing(StatsRange.month, day),
        today: '2026-11-14',
        l10n: de,
      );
      expect(title('2026-11-03'), 'Dieser Monat');
      expect(title('2026-10-03'), 'Oktober');
      expect(title('2025-12-03'), 'Dezember 2025');
      expect(
        periodOverline(
          StatsPeriod.containing(StatsRange.month, '2026-11-03'),
          today: '2026-11-14',
          l10n: de,
        ),
        'November 2026',
      );
    });

    test('three months: "Letzte 3 Monate" with the dates above', () {
      final current = StatsPeriod.containing(StatsRange.quarter, '2026-11-14');
      expect(
        periodTitle(current, today: '2026-11-14', l10n: de),
        'Letzte 3 Monate',
      );
      expect(
        periodOverline(current, today: '2026-11-14', l10n: de),
        '17. Aug. – 15. Nov.',
      );
      expect(
        periodTitle(current.previous, today: '2026-11-14', l10n: de),
        '18. Mai – 16. Aug.',
      );
    });
  });
}
