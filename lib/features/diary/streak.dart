import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import 'diary_repository.dart';

/// Every day with entries, for the logging streak.
final loggedDaysProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(diaryRepositoryProvider).watchLoggedDays(),
);

/// The streaks the app congratulates on, in days.
const streakMilestones = [3, 7, 14, 30, 50, 100, 200, 365];

/// How many days in a row up to [today] have entries: from today back, or
/// from yesterday when nothing is logged today yet (the day is not over).
///
/// The streak counts logging only – never how little someone ate.
int loggingStreak(Set<String> loggedDays, String today) {
  var day = loggedDays.contains(today) ? today : addDays(today, -1);
  var streak = 0;
  while (loggedDays.contains(day)) {
    streak++;
    day = addDays(day, -1);
  }
  return streak;
}

/// The first day of the current streak, `null` without one.
String? streakStart(Set<String> loggedDays, String today) {
  final streak = loggingStreak(loggedDays, today);
  if (streak == 0) return null;
  final last = loggedDays.contains(today) ? today : addDays(today, -1);
  return addDays(last, -(streak - 1));
}

/// The longest run of days in a row with entries (the record).
int longestStreak(Set<String> loggedDays) {
  var best = 0;
  for (final day in loggedDays) {
    // Only count from the first day of a run.
    if (loggedDays.contains(addDays(day, -1))) continue;
    var length = 1;
    var next = addDays(day, 1);
    while (loggedDays.contains(next)) {
      length++;
      next = addDays(next, 1);
    }
    if (length > best) best = length;
  }
  return best;
}

/// The milestone to congratulate on today, as its key
/// `<first day of the streak>:<days>` (see `StreakCelebrated`), or `null`.
///
/// Only on the day the streak reaches it, once today is logged – a late
/// "3 Tage" next to a flame showing 6 would only confuse.
String? streakMilestoneKey(Set<String> loggedDays, String today) {
  if (!loggedDays.contains(today)) return null;
  final streak = loggingStreak(loggedDays, today);
  if (!streakMilestones.contains(streak)) return null;
  return '${streakStart(loggedDays, today)}:$streak';
}

/// The days of a milestone key ("2026-11-08:7" → 7).
int milestoneDays(String key) => int.parse(key.split(':').last);
