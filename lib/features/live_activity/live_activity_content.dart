import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../core/theme/dark_style.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../diary/total_text.dart';
import '../fasting/fasting.dart';
import '../goals/reference_intake.dart';
import '../products/nutrient_format.dart';
import '../products/nutrients.dart';

/// One macro bar of the Live Activity: "Eiweiß", "62/100 g", 0.62.
@immutable
class LiveActivityMacro {
  const LiveActivityMacro({
    required this.kind,
    required this.name,
    required this.value,
    required this.progress,
  });

  /// `protein`, `carbs` or `fat` – the widget picks the bar colour by it.
  final String kind;
  final String name;
  final String value;

  /// 0…1 of the goal (or the EU reference without one).
  final double progress;

  Map<String, Object> toJson() => {
    'name': name,
    'value': value,
    'progress': progress,
    'kind': kind,
  };

  @override
  bool operator ==(Object other) =>
      other is LiveActivityMacro &&
      other.kind == kind &&
      other.name == name &&
      other.value == value &&
      other.progress == progress;

  @override
  int get hashCode => Object.hash(kind, name, value, progress);
}

/// The running fast on the Live Activity: the widget counts down from
/// [startedAt] to [endsAt] by itself (no update needed every minute).
@immutable
class LiveActivityFasting {
  const LiveActivityFasting({
    required this.startedAt,
    required this.endsAt,
    required this.title,
    required this.goal,
    required this.done,
  });

  final DateTime startedAt;
  final DateTime endsAt;

  /// "Fasten · 16:8".
  final String title;

  /// "Ziel um 12:00".
  final String goal;

  /// "Fasten geschafft" – shown once [endsAt] has passed.
  final String done;

  /// Times as seconds since 1970 (Swift: `Date(timeIntervalSince1970:)`).
  Map<String, Object> toJson() => {
    'startedAt': startedAt.millisecondsSinceEpoch / 1000,
    'endsAt': endsAt.millisecondsSinceEpoch / 1000,
    'title': title,
    'goal': goal,
    'done': done,
  };

  @override
  bool operator ==(Object other) =>
      other is LiveActivityFasting &&
      other.startedAt == startedAt &&
      other.endsAt == endsAt &&
      other.title == title &&
      other.goal == goal &&
      other.done == done;

  @override
  int get hashCode => Object.hash(startedAt, endsAt, title, goal, done);
}

/// Everything the Live Activity "Heute" shows, already formatted and
/// translated: the iOS widget only draws it (see
/// ios/Shared/FoodActivityAttributes.swift, `ContentState`).
@immutable
class LiveActivityContent {
  const LiveActivityContent({
    required this.day,
    required this.staleAt,
    required this.progress,
    required this.headline,
    required this.short,
    required this.detail,
    required this.macros,
    required this.staleText,
    required this.accessibilityLabel,
    this.fasting,
    this.design = 'sky',
    this.appearance = 'system',
  });

  /// The diary day (yyyy-MM-dd) the numbers belong to.
  final String day;

  /// The next local midnight: from then on the widget shows [staleText]
  /// instead of yesterday's numbers.
  final DateTime staleAt;

  /// 0…1: how full the ring is. Full above the goal (no red).
  final double progress;

  /// "850 kcal übrig" / "120 kcal über dem Ziel" / "1.150 kcal gegessen".
  final String headline;

  /// Only the number: "850" / "+120" / "≤850". Shown next to the camera in
  /// the small Dynamic Island, so the island stays about as wide as when
  /// the app is not running.
  final String short;

  /// "1.150 von 2.000 kcal" / "von 2.000 kcal (Richtwert)".
  final String detail;
  final List<LiveActivityMacro> macros;

  /// "Öffne die App für heute".
  final String staleText;

  /// One sentence for VoiceOver (the same as the ring on "Heute").
  final String accessibilityLabel;

  /// The running fast, or null. Not tied to [day]: it stays after midnight.
  final LiveActivityFasting? fasting;

  /// The app's dark design ([DarkStyle.name]): the activity takes its
  /// colours in the dark.
  final String design;

  /// The app's appearance ([ThemeMode.name]): `light` and `dark` are fixed,
  /// `system` follows the phone.
  final String appearance;

  /// The `ContentState` of the Swift side, field by field (`fasting` only
  /// while a fast runs: Swift reads a missing key as nil).
  Map<String, Object> stateJson() => {
    'progress': progress,
    'headline': headline,
    'short': short,
    'detail': detail,
    'macros': [for (final macro in macros) macro.toJson()],
    'staleText': staleText,
    'accessibilityLabel': accessibilityLabel,
    if (fasting case final fasting?) 'fasting': fasting.toJson(),
    'design': design,
    'appearance': appearance,
  };

  /// [stateJson] as JSON text (ActivityKit allows at most 4 KB).
  String encodeState() => jsonEncode(stateJson());

  @override
  bool operator ==(Object other) =>
      other is LiveActivityContent &&
      other.day == day &&
      other.staleAt == staleAt &&
      other.progress == progress &&
      other.headline == headline &&
      other.short == short &&
      other.detail == detail &&
      listEquals(other.macros, macros) &&
      other.staleText == staleText &&
      other.accessibilityLabel == accessibilityLabel &&
      other.fasting == fasting &&
      other.design == design &&
      other.appearance == appearance;

  @override
  int get hashCode => Object.hash(
    day,
    staleAt,
    progress,
    headline,
    short,
    detail,
    Object.hashAll(macros),
    staleText,
    accessibilityLabel,
    fasting,
    design,
    appearance,
  );
}

/// The Live Activity for [day] with the diary [totals] of that day, like the
/// summary card on "Heute":
///
/// - With a goal: "850 kcal übrig" and "1.150 von 2.000 kcal"; above the
///   goal "120 kcal über dem Ziel" – neutral, and the ring is simply full.
/// - Without a goal: "1.150 kcal gegessen" and "von 2.000 kcal (Richtwert)",
///   the ring fills relative to the EU reference intake.
/// - Macro bars against the macro goals, otherwise the EU references.
/// - Entries without a value make the numbers a bound ("höchstens 850").
/// - A running [fast] adds its countdown ([LiveActivityFasting]).
LiveActivityContent buildLiveActivityContent({
  required String day,
  required NutrientTotals totals,
  required UserGoalRow? goal,
  required AppLocalizations l10n,
  FastingSession? fast,
  DateTime? now,
  DarkStyle darkStyle = defaultDarkStyle,
  ThemeMode themeMode = ThemeMode.system,
}) {
  final locale = l10n.localeName;
  final eaten = totals[Nutrient.kcal].value;
  final eatenText = totalText(totals, Nutrient.kcal, l10n);
  final complete = totals.stateOf(Nutrient.kcal) == TotalState.complete;
  final goalKcal = (goal != null && goal.kcal > 0) ? goal.kcal : null;

  final String headline;
  final String short;
  final String detail;
  final String ringSentence;
  final double target;
  if (goalKcal == null) {
    final reference = formatKcal(ReferenceIntake.kcal.toDouble(), locale);
    headline = l10n.liveActivityEaten(eatenText);
    short = switch (totals.stateOf(Nutrient.kcal)) {
      TotalState.complete => formatKcal(eaten, locale),
      TotalState.partial => '≥${formatKcal(eaten, locale)}',
      TotalState.unknown => '–',
    };
    detail = l10n.todayRingOfReference(reference);
    ringSentence = l10n.todayRingSemanticsEaten(eatenText, reference);
    target = ReferenceIntake.kcal.toDouble();
  } else {
    final goalText = formatKcal(goalKcal.toDouble(), locale);
    detail = l10n.liveActivityOfGoal(eatenText, goalText);
    target = goalKcal.toDouble();
    if (eaten <= goalKcal) {
      final number = formatKcal(goalKcal - eaten, locale);
      // Unknown values can only make the real "left" smaller.
      final left = complete ? number : l10n.totalAtMost(number);
      headline = l10n.liveActivityLeft(left);
      short = complete ? number : '≤$number';
      ringSentence = l10n.todayRingSemanticsLeft(left, goalText, eatenText);
    } else {
      final number = formatKcal(eaten - goalKcal, locale);
      final over = complete ? number : l10n.totalAtLeast(number);
      headline = l10n.liveActivityOver(over);
      short = complete ? '+$number' : '≥+$number';
      ringSentence = l10n.todayRingSemanticsOver(over, goalText, eatenText);
    }
  }

  final macros = <LiveActivityMacro>[];
  final macroSentences = <String>[];
  for (final (nutrient, goalGrams, reference, kind) in [
    (Nutrient.protein, goal?.protein, ReferenceIntake.protein, 'protein'),
    (Nutrient.carbs, goal?.carbs, ReferenceIntake.carbs, 'carbs'),
    (Nutrient.fat, goal?.fat, ReferenceIntake.fat, 'fat'),
  ]) {
    final ownGoal = (goalGrams != null && goalGrams > 0) ? goalGrams : null;
    final macroTarget = ownGoal ?? reference;
    final valueText = totalText(totals, nutrient, l10n);
    final targetText = formatGrams(macroTarget, locale);
    final name = nutrientName(nutrient, l10n);
    macros.add(
      LiveActivityMacro(
        kind: kind,
        name: name,
        value: l10n.todayMacroCompact(valueText, targetText),
        progress: _fraction(totals[nutrient].value, macroTarget),
      ),
    );
    macroSentences.add(
      l10n.nutrientWithValue(
        name,
        ownGoal != null
            ? l10n.todayMacroOfGoal(valueText, targetText)
            : l10n.todayMacroOfReference(valueText, targetText),
      ),
    );
  }

  return LiveActivityContent(
    day: day,
    staleAt: nextLocalMidnight(day),
    progress: _fraction(eaten, target),
    headline: headline,
    short: short,
    detail: detail,
    macros: macros,
    staleText: l10n.liveActivityStale,
    accessibilityLabel: '$ringSentence ${macroSentences.join(', ')}.',
    fasting: fast == null ? null : _fasting(fast, l10n, now),
    design: darkStyle.name,
    appearance: themeMode.name,
  );
}

/// The fast on the Live Activity. A start after [now] (planned) names the
/// start too: the text stays true when the fast begins without an update.
LiveActivityFasting _fasting(
  FastingSession fast,
  AppLocalizations l10n,
  DateTime? now,
) {
  final status = fastingStatus(
    startedAt: fast.startedAt,
    fastHours: fast.fastHours,
    now: now ?? fast.startedAt,
  );
  // "12:00" / "12:00 PM" (with a normal space: newer CLDR data puts a narrow
  // one before "PM").
  String time(DateTime time) =>
      DateFormat.jm(l10n.localeName).format(time).replaceAll('\u202f', ' ');
  return LiveActivityFasting(
    startedAt: fast.startedAt,
    endsAt: status.endsAt,
    title: l10n.fastingTitle(fastingLabel(fast.fastHours)),
    goal: status.hasStarted
        ? l10n.fastingGoalAt(time(status.endsAt))
        : l10n.fastingLiveActivityPlanned(
            time(fast.startedAt),
            time(status.endsAt),
          ),
    done: l10n.notificationFastingDoneTitle,
  );
}

/// The start of the day after [day] in local time – the moment the numbers
/// of [day] are out of date. Calendar arithmetic, so daylight-saving days
/// (23 or 25 hours) end at the right time.
DateTime nextLocalMidnight(String day) {
  final date = parseDayKey(day);
  return DateTime(date.year, date.month, date.day + 1);
}

/// [value] of [target], between 0 and 1.
double _fraction(double value, double target) =>
    target <= 0 ? 1 : (value / target).clamp(0, 1).toDouble();

/// What to do with the Live Activity now (see [decideLiveActivity]).
enum LiveActivityAction {
  /// Leave everything as it is.
  none,

  /// Start a new one (none is running).
  start,

  /// New numbers for the running one.
  update,

  /// End the one of another day and start one for today.
  restart,

  /// End the running one.
  end,
}

/// The rules of the Live Activity:
///
/// - Only where the phone supports it and the user allows it ([available]).
/// - Switched off in the profile ([enabled] false): end a running one.
/// - None running: start one only when [wantStart] – the app was opened or
///   came back (Apple ends an activity after 8 hours at the latest, so this
///   brings it back), the switch was turned on, or the first entry of the
///   day was added. A diary change alone does not bring back an activity
///   the user swiped away.
/// - One from another day ([runningDay] is not [today], after midnight):
///   replace it with today's.
/// - Otherwise update it.
LiveActivityAction decideLiveActivity({
  required bool enabled,
  required bool available,
  required String? runningDay,
  required String today,
  required bool wantStart,
}) {
  if (!available) return LiveActivityAction.none;
  if (!enabled) {
    return runningDay == null
        ? LiveActivityAction.none
        : LiveActivityAction.end;
  }
  if (runningDay == null) {
    return wantStart ? LiveActivityAction.start : LiveActivityAction.none;
  }
  if (runningDay != today) return LiveActivityAction.restart;
  return LiveActivityAction.update;
}
