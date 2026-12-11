import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';

// Intermittent fasting: the plans, and where a running fast stands. Pure
// functions, so the card, the notification and the Live Activity agree.

/// The plans the user can choose: hours of fasting : hours of eating.
enum FastingPlan {
  h14(14),
  h16(16),
  h18(18),
  h20(20);

  const FastingPlan(this.fastHours);

  final int fastHours;

  int get eatHours => 24 - fastHours;

  /// "16:8".
  String get label => fastingLabel(fastHours);

  /// The plan with [hours] of fasting, or null for any other number.
  static FastingPlan? ofHours(int? hours) {
    for (final plan in values) {
      if (plan.fastHours == hours) return plan;
    }
    return null;
  }
}

/// "16:8" for [fastHours] 16.
String fastingLabel(int fastHours) => '$fastHours:${24 - fastHours}';

/// 16:8 is the plan most people start with and most studies looked at.
const defaultFastingPlan = FastingPlan.h16;

/// Where a fast stands at one moment.
@immutable
class FastingStatus {
  const FastingStatus({
    required this.startedAt,
    required this.endsAt,
    required this.elapsed,
    this.untilStart = Duration.zero,
  });

  final DateTime startedAt;

  /// When the planned fasting time is reached.
  final DateTime endsAt;

  /// Time fasted so far (keeps growing after [endsAt]).
  final Duration elapsed;

  /// Time until a planned start ("beginnt um 19:30"), zero once it began.
  final Duration untilStart;

  bool get hasStarted => untilStart == Duration.zero;

  Duration get planned => endsAt.difference(startedAt);

  /// Time left until [endsAt], zero once reached.
  Duration get remaining {
    final left = planned - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// 0…1 of the planned time.
  double get progress => planned <= Duration.zero
      ? 1
      : (elapsed.inSeconds / planned.inSeconds).clamp(0, 1).toDouble();

  bool get isDone => elapsed >= planned;
}

/// The status of a fast that starts at [startedAt] with [fastHours] hours,
/// at [now]. Real hours (also over a change to or from summer time). A start
/// after [now] is a planned start: nothing is fasted until then.
FastingStatus fastingStatus({
  required DateTime startedAt,
  required int fastHours,
  required DateTime now,
}) {
  final elapsed = now.difference(startedAt);
  return FastingStatus(
    startedAt: startedAt,
    endsAt: startedAt.add(Duration(hours: fastHours)),
    elapsed: elapsed.isNegative ? Duration.zero : elapsed,
    untilStart: elapsed.isNegative ? -elapsed : Duration.zero,
  );
}

/// How far ahead a start may be planned ("Beginn 19:30" at 18:12).
const maxPlannedStartAhead = Duration(hours: 6);

/// The start a user means with [hour]:[minute] ("Beginn ändern"):
///
/// - The next time at most [maxPlannedStartAhead] ahead: a planned start
///   ("19:30" at 18:12 is this evening).
/// - Otherwise the last time up to [now]: the start after the fact ("20:00"
///   at 9:00 is yesterday evening, "7:15" at 9:30 this morning).
DateTime startTimeFor({
  required int hour,
  required int minute,
  required DateTime now,
}) {
  var last = DateTime(now.year, now.month, now.day, hour, minute);
  if (last.isAfter(now)) {
    last = DateTime(now.year, now.month, now.day - 1, hour, minute);
  }
  final next = DateTime(last.year, last.month, last.day + 1, hour, minute);
  return next.difference(now) <= maxPlannedStartAhead ? next : last;
}

/// "5 h 12 min", "16 h", "45 min". [roundUp] for time left: "noch 1 min"
/// until the very end, never "noch 0 min".
String formatFastingDuration(
  Duration duration,
  AppLocalizations l10n, {
  bool roundUp = false,
}) {
  var minutes = duration.inMinutes;
  if (roundUp && duration > Duration(minutes: minutes)) minutes++;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return l10n.fastingMinutes(rest);
  if (rest == 0) return l10n.fastingHours(hours);
  return l10n.fastingHoursMinutes(hours, rest);
}
