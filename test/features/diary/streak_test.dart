import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/diary/streak.dart';

void main() {
  final days = {
    '2026-11-01',
    '2026-11-02',
    '2026-11-03',
    '2026-11-04',
    '2026-11-11',
    '2026-11-12',
    '2026-11-13',
  };

  test(
    'loggingStreak: today counts once logged, otherwise up to yesterday',
    () {
      expect(loggingStreak(days, '2026-11-13'), 3);
      // Nothing logged today yet: the streak is not broken.
      expect(loggingStreak(days, '2026-11-14'), 3);
      // A day missed.
      expect(loggingStreak(days, '2026-11-15'), 0);
      expect(loggingStreak({...days, '2026-11-14'}, '2026-11-14'), 4);
    },
  );

  test('streakStart and the record', () {
    expect(streakStart(days, '2026-11-14'), '2026-11-11');
    expect(streakStart(days, '2026-11-20'), isNull);
    expect(longestStreak(days), 4);
    expect(longestStreak({}), 0);
  });

  test('milestones: once today is logged, the highest reached; a new streak '
      'has a new key', () {
    // 3 days, but today not logged yet.
    expect(streakMilestoneKey(days, '2026-11-14'), isNull);
    expect(streakMilestoneKey(days, '2026-11-13'), '2026-11-11:3');
    expect(streakMilestoneKey({'2026-11-13'}, '2026-11-13'), isNull);
    final week = {
      for (var d = 7; d <= 13; d++) '2026-11-${'$d'.padLeft(2, '0')}',
    };
    expect(streakMilestoneKey(week, '2026-11-13'), '2026-11-07:7');
    expect(milestoneDays('2026-11-07:7'), 7);
  });
}
