import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../l10n/app_localizations.dart';
import 'stats_period.dart';
import 'week_stats.dart';

/// The title of the week that starts on [monday]:
///
/// - the current week: "Diese Woche" / "This week"
/// - another week of the same year: "KW 45 · 2.–8. Nov." / "Week 45 · Nov 2–8"
/// - across two months: "KW 44 · 26. Okt. – 1. Nov."
/// - a week of another year gets the year: "KW 46/2025 · 10.–16. Nov."
///
/// [current] is the Monday of the current week. "KW" (Kalenderwoche) is the
/// ISO week number Germans know from calendars.
String weekTitle(
  String monday, {
  required String current,
  required AppLocalizations l10n,
}) {
  if (monday == current) return l10n.statsThisWeek;
  return weekNumberTitle(monday, current: current, l10n: l10n);
}

/// The week number and dates of the week that starts on [monday], also for
/// the current week: "KW 46 · 9.–15. Nov." (shown below "Diese Woche").
String weekNumberTitle(
  String monday, {
  required String current,
  required AppLocalizations l10n,
}) {
  final week = '${isoWeekNumber(monday)}';
  final range = _dayRange(monday, l10n);
  final year = isoWeekYear(monday);
  return year == isoWeekYear(current)
      ? l10n.statsWeekTitle(week, range)
      : l10n.statsWeekTitleWithYear(week, '$year', range);
}

/// "10.–16. Nov." / "Nov 10–16", or "26. Okt. – 1. Nov." / "Oct 26 – Nov 1".
String _dayRange(String monday, AppLocalizations l10n) {
  final first = parseDayKey(monday);
  final last = parseDayKey(addDays(monday, 6));
  final locale = l10n.localeName;
  // German and English order day and month differently, so the ARB files
  // hold the pattern.
  if (first.month == last.month) {
    return l10n.statsRangeSameMonth(
      '${first.day}',
      '${last.day}',
      _shortMonth(first, locale),
    );
  }
  final format = DateFormat.MMMd(locale);
  return l10n.statsRangeTwoMonths(format.format(first), format.format(last));
}

/// The short month name as written inside a date: German "Nov.", English
/// "Nov". `DateFormat.MMM` would give the stand-alone form ("Nov" in German,
/// as in a calendar header), which looks wrong after "10.–16.".
String _shortMonth(DateTime date, String locale) =>
    DateFormat.MMM(locale).dateSymbols.SHORTMONTHS[date.month - 1];

/// The title of [period] ([today] decides "this …"):
///
/// - week: as [weekTitle]
/// - month: "Dieser Monat", otherwise "Oktober" (with the year when it is
///   not this year: "Dezember 2025")
/// - three months: "Letzte 3 Monate", otherwise the dates
///   ("17. Aug. – 15. Nov.")
String periodTitle(
  StatsPeriod period, {
  required String today,
  required AppLocalizations l10n,
}) {
  final current = period.contains(today);
  return switch (period.range) {
    StatsRange.week => weekTitle(
      period.first,
      current: mondayOf(today),
      l10n: l10n,
    ),
    StatsRange.month when current => l10n.statsThisMonth,
    StatsRange.month => _monthName(period, today, l10n),
    StatsRange.quarter when current => l10n.statsLastQuarter,
    StatsRange.quarter => _dates(period, today, l10n),
  };
}

/// The small line above the title of the current period: the week number
/// and dates, the month with its year, or the dates of the three months.
/// `null` for past periods (their title already says it).
String? periodOverline(
  StatsPeriod period, {
  required String today,
  required AppLocalizations l10n,
}) {
  if (!period.contains(today)) return null;
  return switch (period.range) {
    StatsRange.week => weekNumberTitle(
      period.first,
      current: mondayOf(today),
      l10n: l10n,
    ),
    StatsRange.month => DateFormat.yMMMM(
      l10n.localeName,
    ).format(parseDayKey(period.first)),
    StatsRange.quarter => _dates(period, today, l10n),
  };
}

String _monthName(StatsPeriod period, String today, AppLocalizations l10n) {
  final first = parseDayKey(period.first);
  final sameYear = first.year == parseDayKey(today).year;
  return (sameYear
          ? DateFormat.MMMM(l10n.localeName)
          : DateFormat.yMMMM(l10n.localeName))
      .format(first);
}

/// "17. Aug. – 15. Nov." (with years when the period is not this year).
String _dates(StatsPeriod period, String today, AppLocalizations l10n) {
  final first = parseDayKey(period.first);
  final last = parseDayKey(period.last);
  final year = parseDayKey(today).year;
  final format = first.year == year && last.year == year
      ? DateFormat.MMMd(l10n.localeName)
      : DateFormat.yMMMd(l10n.localeName);
  return l10n.statsRangeTwoMonths(format.format(first), format.format(last));
}
