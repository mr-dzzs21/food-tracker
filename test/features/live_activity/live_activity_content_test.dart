import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/live_activity/live_activity_content.dart';
import 'package:food_tracker/features/products/nutrients.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;

// What the Live Activity shows: built from the day's totals and the goal,
// formatted and translated by the app (the iOS widget only draws it).

void main() {
  final de = lookupAppLocalizations(const Locale('de'));
  final en = lookupAppLocalizations(const Locale('en'));

  // In the app MaterialApp loads the date formats of its language.
  setUpAll(() async {
    await initializeDateFormatting('de');
    await initializeDateFormatting('en');
  });

  UserGoalRow goal({
    int kcal = 2000,
    double? protein = 100,
    double? carbs = 250,
    double? fat = 70,
  }) => UserGoalRow(
    id: 1,
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    updatedAt: DateTime(2026, 11),
  );

  NutrientTotals eaten({
    double? kcal = 1150,
    double? protein = 62,
    double? carbs = 140,
    double? fat = 40,
  }) => NutrientTotals.sum([
    Nutrients(kcal: kcal, protein: protein, carbs: carbs, fat: fat),
  ]);

  LiveActivityContent build({
    NutrientTotals? totals,
    UserGoalRow? goalRow,
    AppLocalizations? l10n,
    String day = '2026-11-14',
    FastingSession? fast,
    DateTime? now,
  }) => buildLiveActivityContent(
    day: day,
    totals: totals ?? eaten(),
    goal: goalRow,
    l10n: l10n ?? de,
    fast: fast,
    now: now ?? DateTime(2026, 11, 14, 21),
  );

  final fast = FastingSession(
    id: 1,
    startedAt: DateTime(2026, 11, 14, 20),
    fastHours: 16,
  );

  group('design', () {
    test('the app\'s design goes along: Abendhimmel, like the system', () {
      final json = jsonDecode(
        build(goalRow: goal()).encodeState(),
      ) as Map<String, Object?>;
      expect(json['design'], 'sky');
      expect(json['appearance'], 'system');
    });

    test('another design or appearance is another state', () {
      final glass = buildLiveActivityContent(
        day: '2026-11-14',
        totals: eaten(),
        goal: goal(),
        l10n: de,
        darkStyle: DarkStyle.glass,
        themeMode: ThemeMode.dark,
      );
      expect(glass.design, 'glass');
      expect(glass.appearance, 'dark');
      expect(glass, isNot(build(goalRow: goal())));
    });
  });

  group('fasting', () {
    test('a running fast: plan, goal time and both ends for the timer', () {
      final fasting = build(goalRow: goal(), fast: fast).fasting!;
      expect(fasting.title, 'Fasten · 16:8');
      expect(fasting.goal, 'Ziel um 12:00');
      expect(fasting.done, 'Fasten geschafft');
      expect(fasting.startedAt, DateTime(2026, 11, 14, 20));
      expect(fasting.endsAt, DateTime(2026, 11, 15, 12));

      final json = jsonDecode(
        build(goalRow: goal(), fast: fast).encodeState(),
      ) as Map<String, Object?>;
      // Seconds since 1970, as Swift's Date(timeIntervalSince1970:) takes them.
      expect(json['fasting'], {
        'startedAt': DateTime(2026, 11, 14, 20).millisecondsSinceEpoch / 1000,
        'endsAt': DateTime(2026, 11, 15, 12).millisecondsSinceEpoch / 1000,
        'title': 'Fasten · 16:8',
        'goal': 'Ziel um 12:00',
        'done': 'Fasten geschafft',
      });
    });

    test('English', () {
      final fasting = build(goalRow: goal(), fast: fast, l10n: en).fasting!;
      expect(fasting.title, 'Fasting · 16:8');
      expect(fasting.goal, 'Goal at 12:00 PM');
      expect(fasting.done, 'Fast complete');
    });

    test('a planned start: start and goal', () {
      final planned = build(fast: fast, now: DateTime(2026, 11, 14, 18, 12));
      expect(planned.fasting!.goal, 'Beginn 20:00 · Ziel 12:00');
      final english = build(
        fast: fast,
        now: DateTime(2026, 11, 14, 18, 12),
        l10n: en,
      );
      expect(english.fasting!.goal, 'Start 8:00 PM · goal 12:00 PM');
    });

    test('no fast: no fasting in the state', () {
      final content = build(goalRow: goal());
      expect(content.fasting, isNull);
      expect(jsonDecode(content.encodeState()), isNot(contains('fasting')));
    });

    test('another start is another state', () {
      expect(build(fast: fast), build(fast: fast));
      expect(
        build(fast: fast),
        isNot(
          build(fast: fast.copyWith(startedAt: DateTime(2026, 11, 14, 21))),
        ),
      );
      expect(build(fast: fast), isNot(build()));
    });
  });

  group('with a goal', () {
    test('kcal left, "x von y kcal" and the macro bars', () {
      final content = build(goalRow: goal());
      expect(content.headline, '850 kcal übrig');
      expect(content.short, '850');
      expect(content.detail, '1.150 von 2.000 kcal');
      expect(content.progress, closeTo(0.575, 1e-9));
      expect(content.macros.map((m) => m.kind), ['protein', 'carbs', 'fat']);
      expect(content.macros.map((m) => m.name), [
        'Eiweiß',
        'Kohlenhydrate',
        'Fett',
      ]);
      expect(content.macros.map((m) => m.value), [
        '62/100 g',
        '140/250 g',
        '40/70 g',
      ]);
      expect(content.macros.first.progress, closeTo(0.62, 1e-9));
      expect(content.staleText, 'Öffne die App für heute');
      expect(
        content.accessibilityLabel,
        '850 kcal übrig von 2.000 kcal. Gegessen: 1.150 kcal. '
        'Eiweiß: 62 von 100 g, Kohlenhydrate: 140 von 250 g, '
        'Fett: 40 von 70 g.',
      );
    });

    test('above the goal: neutral words, the ring is simply full', () {
      final content = build(
        goalRow: goal(),
        totals: eaten(kcal: 2120, protein: 130),
      );
      expect(content.headline, '120 kcal über dem Ziel');
      expect(content.short, '+120');
      expect(content.detail, '2.120 von 2.000 kcal');
      expect(content.progress, 1);
      expect(content.macros.first.value, '130/100 g');
      expect(content.macros.first.progress, 1);
      expect(
        content.accessibilityLabel,
        startsWith('120 kcal über deinem Ziel'),
      );
    });

    test('exactly at the goal: 0 kcal left', () {
      final content = build(goalRow: goal(), totals: eaten(kcal: 2000));
      expect(content.headline, '0 kcal übrig');
      expect(content.progress, 1);
    });

    test('a goal without macros: the bars use the EU references', () {
      final content = build(goalRow: goal(protein: null, carbs: 0, fat: null));
      expect(content.headline, '850 kcal übrig');
      expect(content.macros.map((m) => m.value), [
        '62/50 g',
        '140/260 g',
        '40/70 g',
      ]);
      expect(
        content.accessibilityLabel,
        contains('Eiweiß: 62 von 50 g (Richtwert)'),
      );
    });

    test('entries without kcal make the numbers a bound', () {
      final totals = NutrientTotals.sum(const [
        Nutrients(kcal: 1150, protein: 62),
        Nutrients(protein: 10),
      ]);
      final content = build(goalRow: goal(), totals: totals);
      expect(content.headline, 'höchstens 850 kcal übrig');
      expect(content.short, '≤850');
      expect(content.detail, 'mind. 1.150 von 2.000 kcal');
      expect(content.macros.first.value, '72/100 g');
      // Nobody knew carbs: "–".
      expect(content.macros[1].value, '–/250 g');
      expect(content.macros[1].progress, 0);
    });
  });

  group('without a goal (EU reference intake)', () {
    test('kcal eaten "von 2.000 kcal (Richtwert)"', () {
      final content = build();
      expect(content.headline, '1.150 kcal gegessen');
      expect(content.short, '1.150');
      expect(content.detail, 'von 2.000 kcal (Richtwert)');
      expect(content.progress, closeTo(0.575, 1e-9));
      expect(content.macros.map((m) => m.value), [
        '62/50 g',
        '140/260 g',
        '40/70 g',
      ]);
      expect(content.macros.first.progress, 1);
      expect(
        content.accessibilityLabel,
        startsWith(
          '1.150 kcal gegessen von 2.000 kcal Richtwert. '
          'Kein Tagesziel festgelegt.',
        ),
      );
    });

    test('an empty day', () {
      final content = build(totals: NutrientTotals.sum(const []));
      expect(content.headline, '0 kcal gegessen');
      expect(content.progress, 0);
      expect(content.macros.map((m) => m.value), [
        '0/50 g',
        '0/260 g',
        '0/70 g',
      ]);
    });
  });

  test('English texts and number format', () {
    final left = build(goalRow: goal(), l10n: en);
    expect(left.headline, '850 kcal left');
    expect(left.detail, '1,150 of 2,000 kcal');
    expect(left.macros.map((m) => m.name), ['Protein', 'Carbohydrate', 'Fat']);
    expect(left.staleText, 'Open the app for today');
    final over = build(goalRow: goal(), totals: eaten(kcal: 3250), l10n: en);
    expect(over.headline, '1,250 kcal over your goal');
    expect(over.short, '+1,250');
    final noGoal = build(l10n: en);
    expect(noGoal.headline, '1,150 kcal eaten');
    expect(noGoal.detail, 'of 2,000 kcal (reference)');
  });

  group('stale at the next local midnight', () {
    test('the start of the next day', () {
      expect(build().staleAt, DateTime(2026, 11, 15));
      expect(nextLocalMidnight('2026-12-31'), DateTime(2027));
      expect(nextLocalMidnight('2028-02-28'), DateTime(2028, 2, 29));
    });

    test('also on the days the clocks change (23 and 25 hours)', () {
      expect(nextLocalMidnight('2026-03-29'), DateTime(2026, 3, 30));
      expect(nextLocalMidnight('2026-10-25'), DateTime(2026, 10, 26));
    });
  });

  group('the state for iOS', () {
    test('has exactly the fields of the Swift ContentState', () {
      final json = jsonDecode(
        build(goalRow: goal()).encodeState(),
      ) as Map<String, Object?>;
      expect(json.keys.toSet(), {
        'progress',
        'headline',
        'short',
        'detail',
        'macros',
        'staleText',
        'accessibilityLabel',
        'design',
        'appearance',
      });
      final macros = json['macros']! as List<Object?>;
      expect(macros, hasLength(3));
      expect(macros.first, {
        'name': 'Eiweiß',
        'value': '62/100 g',
        'progress': 0.62,
        'kind': 'protein',
      });
      expect(json['progress'], isA<double>());
    });

    test('stays far below the 4 KB limit of ActivityKit', () {
      final totals = NutrientTotals.sum(const [
        Nutrients(kcal: 123456, protein: 12345),
        Nutrients(),
      ]);
      for (final l10n in [de, en]) {
        for (final goalRow in [null, goal(kcal: 1000)]) {
          final state = build(
            totals: totals,
            goalRow: goalRow,
            l10n: l10n,
            fast: fast,
          );
          expect(utf8.encode(state.encodeState()).length, lessThan(1024));
        }
      }
    });

    test('equal numbers give an equal state (no needless update)', () {
      expect(build(goalRow: goal()), build(goalRow: goal()));
      expect(
        build(goalRow: goal()),
        isNot(build(goalRow: goal(), totals: eaten(kcal: 1151))),
      );
    });
  });

  group('start, update or end', () {
    LiveActivityAction decide({
      bool enabled = true,
      bool available = true,
      String? running,
      bool wantStart = false,
    }) => decideLiveActivity(
      enabled: enabled,
      available: available,
      runningDay: running,
      today: '2026-11-14',
      wantStart: wantStart,
    );

    test('nothing where Live Activities are not available', () {
      expect(
        decide(available: false, wantStart: true),
        LiveActivityAction.none,
      );
      expect(
        decide(available: false, running: '2026-11-14'),
        LiveActivityAction.none,
      );
    });

    test('switched off: a running one ends', () {
      expect(
        decide(enabled: false, running: '2026-11-14'),
        LiveActivityAction.end,
      );
      expect(decide(enabled: false, wantStart: true), LiveActivityAction.none);
    });

    test('none running: only an app start (or first entry) starts one', () {
      expect(decide(wantStart: true), LiveActivityAction.start);
      expect(decide(), LiveActivityAction.none);
    });

    test('running for today: update', () {
      expect(decide(running: '2026-11-14'), LiveActivityAction.update);
      expect(
        decide(running: '2026-11-14', wantStart: true),
        LiveActivityAction.update,
      );
    });

    test('running from yesterday (after midnight): replaced', () {
      expect(decide(running: '2026-11-13'), LiveActivityAction.restart);
      expect(
        decide(running: '2026-11-13', wantStart: true),
        LiveActivityAction.restart,
      );
    });
  });
}
