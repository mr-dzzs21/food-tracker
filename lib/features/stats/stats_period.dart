import 'package:flutter/foundation.dart';

import '../../core/clock.dart';

/// How long a period on the "Statistik" tab is.
enum StatsRange {
  /// Monday to Sunday; one bar per day.
  week,

  /// A calendar month; one bar per day.
  month,

  /// The 13 weeks (about three months) up to a week; one bar per week.
  quarter,
}

/// One period of the "Statistik" tab: [first] to [last] (`yyyy-MM-dd`,
/// both included).
@immutable
class StatsPeriod {
  const StatsPeriod._(this.range, this.first, this.last);

  /// The period of [range] that contains [day]. For [StatsRange.quarter]
  /// these are the 13 weeks that end with the week of [day].
  factory StatsPeriod.containing(StatsRange range, String day) {
    switch (range) {
      case StatsRange.week:
        final monday = mondayOf(day);
        return StatsPeriod._(range, monday, addDays(monday, 6));
      case StatsRange.month:
        final date = parseDayKey(day);
        final first = DateTime(date.year, date.month);
        // Day 0 of the next month is the last day of this one.
        final last = DateTime(date.year, date.month + 1, 0);
        return StatsPeriod._(range, dayKeyOf(first), dayKeyOf(last));
      case StatsRange.quarter:
        final lastMonday = mondayOf(day);
        return StatsPeriod._(
          range,
          addDays(lastMonday, -(quarterWeeks - 1) * DateTime.daysPerWeek),
          addDays(lastMonday, 6),
        );
    }
  }

  /// Weeks in a [StatsRange.quarter].
  static const quarterWeeks = 13;

  final StatsRange range;
  final String first;
  final String last;

  /// The period right before this one (same range).
  StatsPeriod get previous => StatsPeriod.containing(range, addDays(first, -1));

  /// The period right after this one (same range).
  StatsPeriod get next => StatsPeriod.containing(range, addDays(last, 1));

  bool contains(String day) =>
      day.compareTo(first) >= 0 && day.compareTo(last) <= 0;

  /// Every day of the period, oldest first.
  List<String> get days => [
    for (var day = first; day.compareTo(last) <= 0; day = addDays(day, 1)) day,
  ];

  /// The days up to [today]: what could have been logged so far.
  int daysUntil(String today) =>
      days.where((day) => day.compareTo(today) <= 0).length;

  /// The Mondays of the weeks of a [StatsRange.quarter].
  List<String> get mondays => [
    for (var i = 0; i < quarterWeeks; i++)
      addDays(first, i * DateTime.daysPerWeek),
  ];

  @override
  bool operator ==(Object other) =>
      other is StatsPeriod &&
      other.range == range &&
      other.first == first &&
      other.last == last;

  @override
  int get hashCode => Object.hash(range, first, last);

  @override
  String toString() => 'StatsPeriod($range, $first – $last)';
}

/// How many days in a row up to [today] have entries: from today back, or
/// from yesterday when nothing is logged today yet (the day is not over).
int loggingStreak(Set<String> loggedDays, String today) {
  var day = loggedDays.contains(today) ? today : addDays(today, -1);
  var streak = 0;
  while (loggedDays.contains(day)) {
    streak++;
    day = addDays(day, -1);
  }
  return streak;
}
