import 'package:clock/clock.dart';

import '../../core/clock.dart';

/// The seven day keys of the week that starts on [monday].
List<String> weekDays(String monday) => [
  for (var i = 0; i < DateTime.daysPerWeek; i++) addDays(monday, i),
];

/// The Monday of the week that contains today.
String currentMonday(Clock clock) => mondayOf(todayKey(clock));

/// The year an ISO week belongs to: the year of its Thursday. The week from
/// 28 Dec 2026 to 3 Jan 2027 is week 53 of 2026, for example.
int isoWeekYear(String key) => parseDayKey(addDays(mondayOf(key), 3)).year;
