import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/weight/weight_repository.dart';
import 'package:food_tracker/features/weight/weight_sheet.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late WeightRepository repository;

  setUp(() {
    db = newTestDatabase();
    repository = WeightRepository(db, Clock.fixed(testNow));
  });
  tearDown(() => db.close());

  test('one weight per day: saving again replaces it', () async {
    await repository.save('2026-11-14', 78.4);
    await repository.save('2026-11-14', 78.1);
    final all = await db.select(db.weightEntries).get();
    expect(all.single.kg, 78.1);
  });

  test('between two days, oldest first; the latest newest first', () async {
    for (final (day, kg) in [
      ('2026-11-01', 80.0),
      ('2026-11-09', 79.2),
      ('2026-11-14', 78.4),
      ('2026-10-20', 81.0),
    ]) {
      await repository.save(day, kg);
    }
    final week = await repository
        .watchBetween('2026-11-09', '2026-11-15')
        .first;
    expect([for (final w in week) w.day], ['2026-11-09', '2026-11-14']);
    final latest = await repository.watchLatest(limit: 2).first;
    expect([for (final w in latest) w.day], ['2026-11-14', '2026-11-09']);

    await repository.delete('2026-11-14');
    expect(
      (await repository.watchLatest(limit: 1).first).single.day,
      '2026-11-09',
    );
  });

  test('rejects impossible weights and days', () async {
    expect(() => repository.save('2026-11-14', 5), throwsArgumentError);
    expect(() => repository.save('2026-11-14', 900), throwsArgumentError);
    expect(() => repository.save('14.11.2026', 78), throwsArgumentError);
  });

  test('parseWeight: German and English decimals, within limits', () {
    expect(parseWeight('78,4', 'de'), 78.4);
    expect(parseWeight('78.4', 'en'), 78.4);
    expect(parseWeight(' 80 ', 'de'), 80);
    expect(parseWeight('19', 'de'), isNull);
    expect(parseWeight('abc', 'de'), isNull);
  });
}
