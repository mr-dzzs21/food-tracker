import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../diary/diary_repository.dart';
import 'period_stats.dart';
import 'stats_period.dart';

/// A period and the one before it (for "120 kcal weniger als letzte Woche").
typedef PeriodComparison = ({PeriodStats current, PeriodStats previous});

/// The statistics of [StatsPeriod] and of the period before it.
///
/// Loads the entries of both with one database query and updates itself
/// when an entry is added, changed or deleted.
final periodStatsProvider = StreamProvider.autoDispose
    .family<PeriodComparison, StatsPeriod>((ref, period) {
      final previous = period.previous;
      return ref
          .watch(diaryRepositoryProvider)
          .watchEntriesBetween(previous.first, period.last)
          .map(
            (entries) => (
              current: PeriodStats.of(period, entries),
              previous: PeriodStats.of(previous, entries),
            ),
          );
    });

/// Every day with entries, for the logging streak.
final loggedDaysProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(diaryRepositoryProvider).watchLoggedDays(),
);

/// The period shown on the "Statistik" tab. Starts at the current week;
/// periods in the future cannot be chosen (they are always empty).
class SelectedPeriod extends Notifier<StatsPeriod> {
  @override
  StatsPeriod build() {
    // On a new day (the app was in the background over midnight) the tab
    // follows – but only when it showed the period of the old today.
    ref.listen(todayProvider, (previous, next) {
      if (previous != null && state.contains(previous)) {
        state = StatsPeriod.containing(state.range, next);
      }
    });
    return StatsPeriod.containing(StatsRange.week, ref.read(todayProvider));
  }

  /// Whether the shown period contains today (then there is no "next").
  bool get isCurrent => state.contains(ref.read(todayProvider));

  /// Another range around the same time: today when the current period is
  /// shown, otherwise the last day of the shown one.
  void setRange(StatsRange range) {
    if (range == state.range) return;
    final anchor = isCurrent ? ref.read(todayProvider) : state.last;
    state = StatsPeriod.containing(range, anchor);
  }

  void previous() => state = state.previous;

  /// One period later, but never past the current one.
  void next() {
    if (!isCurrent) state = state.next;
  }

  /// The week that starts on [monday] (a bar of the three months).
  void showWeek(String monday) =>
      state = StatsPeriod.containing(StatsRange.week, monday);
}

final selectedPeriodProvider = NotifierProvider<SelectedPeriod, StatsPeriod>(
  SelectedPeriod.new,
);
