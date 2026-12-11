import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/fasting/fasting.dart';
import 'package:food_tracker/features/fasting/fasting_repository.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('FastingPlan', () {
    test('four plans, 16:8 is the default', () {
      expect(FastingPlan.values.map((p) => p.label), [
        '14:10',
        '16:8',
        '18:6',
        '20:4',
      ]);
      expect(defaultFastingPlan, FastingPlan.h16);
      expect(FastingPlan.h18.fastHours, 18);
      expect(FastingPlan.h18.eatHours, 6);
    });

    test('a stored number of hours gives its plan, anything else none', () {
      expect(FastingPlan.ofHours(20), FastingPlan.h20);
      expect(FastingPlan.ofHours(15), isNull);
      expect(FastingPlan.ofHours(null), isNull);
    });
  });

  group('fastingStatus', () {
    final start = DateTime(2026, 11, 14, 20);

    test('counts down to the end of the fast', () {
      final status = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: DateTime(2026, 11, 15, 6, 48),
      );
      expect(status.endsAt, DateTime(2026, 11, 15, 12));
      expect(status.elapsed, const Duration(hours: 10, minutes: 48));
      expect(status.remaining, const Duration(hours: 5, minutes: 12));
      expect(status.progress, closeTo(10.8 / 16, 1e-9));
      expect(status.isDone, isFalse);
    });

    test('done at the end; then the time keeps counting up', () {
      final done = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: DateTime(2026, 11, 15, 12),
      );
      expect(done.isDone, isTrue);
      expect(done.remaining, Duration.zero);
      expect(done.progress, 1);

      final later = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: DateTime(2026, 11, 15, 13, 30),
      );
      expect(later.elapsed, const Duration(hours: 17, minutes: 30));
      expect(later.remaining, Duration.zero);
      expect(later.progress, 1);
    });

    test('before a planned start: waiting, nothing fasted yet', () {
      final status = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: DateTime(2026, 11, 14, 18, 42),
      );
      expect(status.hasStarted, isFalse);
      expect(status.untilStart, const Duration(hours: 1, minutes: 18));
      expect(status.elapsed, Duration.zero);
      expect(status.progress, 0);
      expect(status.isDone, isFalse);
      expect(status.endsAt, DateTime(2026, 11, 15, 12));

      final started = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: start,
      );
      expect(started.hasStarted, isTrue);
      expect(started.untilStart, Duration.zero);
    });

    test('16 real hours, also over the change to summer time', () {
      // 29 March 2026: the clocks jump from 2:00 to 3:00 in Germany. The
      // test only checks real hours, so it holds in every time zone.
      final night = DateTime(2026, 3, 28, 20);
      final status = fastingStatus(startedAt: night, fastHours: 16, now: night);
      expect(status.endsAt.difference(night), const Duration(hours: 16));
    });
  });

  group('startTimeFor', () {
    DateTime at(int hour, int minute, DateTime now) =>
        startTimeFor(hour: hour, minute: minute, now: now);

    test('a time before now is today', () {
      final now = DateTime(2026, 11, 15, 9, 30);
      expect(at(7, 15, now), DateTime(2026, 11, 15, 7, 15));
      expect(at(9, 30, now), now);
    });

    test('up to 6 hours ahead is a planned start later today', () {
      // At 18:12 "19:30" means this evening, not yesterday evening.
      final now = DateTime(2026, 11, 15, 18, 12);
      expect(at(19, 30, now), DateTime(2026, 11, 15, 19, 30));
      // Midnight is tonight's, 5 h 48 min ahead.
      expect(at(0, 0, now), DateTime(2026, 11, 16));
      expect(at(0, 12, now), DateTime(2026, 11, 16, 0, 12));
    });

    test('more than 6 hours ahead is yesterday', () {
      // At 9:00 "20:00" is yesterday evening.
      expect(at(20, 0, DateTime(2026, 11, 15, 9)), DateTime(2026, 11, 14, 20));
      // Just past midnight "22:00" is three hours ago.
      expect(at(22, 0, DateTime(2026, 11, 15, 1)), DateTime(2026, 11, 14, 22));
      expect(
        at(0, 13, DateTime(2026, 11, 15, 18, 12)),
        DateTime(2026, 11, 15, 0, 13),
      );
    });
  });

  group('FastingRepository', () {
    late AppDatabase db;
    late DateTime now;
    late FastingRepository fasting;

    setUp(() {
      db = newTestDatabase();
      now = testNow;
      fasting = FastingRepository(db, Clock(() => now));
    });
    tearDown(() => db.close());

    test('start, then end: one finished fast is kept', () async {
      expect(await fasting.watchActive().first, isNull);

      await fasting.start(FastingPlan.h16);
      final active = await fasting.watchActive().first;
      expect(active!.startedAt, testNow);
      expect(active.fastHours, 16);
      expect(active.endedAt, isNull);

      now = testNow.add(const Duration(hours: 17));
      await fasting.end();
      expect(await fasting.watchActive().first, isNull);
      final row = (await db.select(db.fastingSessions).get()).single;
      expect(row.endedAt, now);
    });

    test('starting again while fasting changes nothing', () async {
      await fasting.start(FastingPlan.h16);
      now = testNow.add(const Duration(hours: 1));
      await fasting.start(FastingPlan.h20);
      final rows = await db.select(db.fastingSessions).get();
      expect(rows, hasLength(1));
      expect(rows.single.startedAt, testNow);
      expect(rows.single.fastHours, 16);
    });

    test('ending without a fast changes nothing', () async {
      await fasting.end();
      expect(await db.select(db.fastingSessions).get(), isEmpty);
    });

    test('the running fast can get another start and plan', () async {
      await fasting.start(FastingPlan.h16);
      final earlier = testNow.subtract(const Duration(hours: 3));
      await fasting.changeStart(earlier);
      await fasting.changePlan(FastingPlan.h18);
      final active = await fasting.watchActive().first;
      expect(active!.startedAt, earlier);
      expect(active.fastHours, 18);
    });

    test('a start at most 6 hours ahead: a planned fast', () async {
      await fasting.start(FastingPlan.h16);
      final later = testNow.add(const Duration(hours: 2));
      await fasting.changeStart(later);
      expect((await fasting.watchActive().first)!.startedAt, later);

      await fasting.changeStart(testNow.add(const Duration(hours: 9)));
      expect(
        (await fasting.watchActive().first)!.startedAt,
        testNow.add(maxPlannedStartAhead),
      );
    });

    test('cancel removes the fast without a trace', () async {
      await fasting.start(FastingPlan.h16);
      await fasting.cancel();
      expect(await db.select(db.fastingSessions).get(), isEmpty);
    });

    test('"Alle Daten löschen" removes the fasts', () async {
      await fasting.start(FastingPlan.h14);
      await db.deleteAllData();
      expect(await db.select(db.fastingSessions).get(), isEmpty);
    });
  });
}
