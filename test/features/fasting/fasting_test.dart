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

    test('a start in the future (clock changed) counts as just started', () {
      final status = fastingStatus(
        startedAt: start,
        fastHours: 16,
        now: start.subtract(const Duration(minutes: 5)),
      );
      expect(status.elapsed, Duration.zero);
      expect(status.progress, 0);
    });

    test('16 real hours, also over the change to summer time', () {
      // 29 March 2026: the clocks jump from 2:00 to 3:00 in Germany. The
      // test only checks real hours, so it holds in every time zone.
      final night = DateTime(2026, 3, 28, 20);
      final status = fastingStatus(startedAt: night, fastHours: 16, now: night);
      expect(status.endsAt.difference(night), const Duration(hours: 16));
    });
  });

  group('lastTimeAt', () {
    final now = DateTime(2026, 11, 15, 9, 30);

    test('a time before now is today', () {
      expect(
        lastTimeAt(hour: 7, minute: 15, now: now),
        DateTime(2026, 11, 15, 7, 15),
      );
      expect(lastTimeAt(hour: 9, minute: 30, now: now), now);
    });

    test('a later time is yesterday', () {
      expect(
        lastTimeAt(hour: 20, minute: 0, now: now),
        DateTime(2026, 11, 14, 20),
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

    test('a start in the future becomes now', () async {
      await fasting.start(FastingPlan.h16);
      await fasting.changeStart(testNow.add(const Duration(hours: 2)));
      expect((await fasting.watchActive().first)!.startedAt, testNow);
    });

    test('"Alle Daten löschen" removes the fasts', () async {
      await fasting.start(FastingPlan.h14);
      await db.deleteAllData();
      expect(await db.select(db.fastingSessions).get(), isEmpty);
    });
  });
}
