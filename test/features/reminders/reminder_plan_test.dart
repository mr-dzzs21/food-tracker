import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/reminders/reminder_plan.dart';
import 'package:food_tracker/features/reminders/reminder_settings.dart';
import 'package:food_tracker/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Which notifications are planned for which days and times (pure logic).

const breakfast = MealSlot(
  id: 1,
  builtIn: 'breakfast',
  position: 0,
  isHidden: false,
  startMinute: 240,
);
const lunch = MealSlot(
  id: 2,
  builtIn: 'lunch',
  position: 1,
  isHidden: false,
  startMinute: 660,
);
const dinner = MealSlot(
  id: 3,
  builtIn: 'dinner',
  position: 2,
  isHidden: false,
  startMinute: 1050,
);
const snacks = MealSlot(
  id: 4,
  builtIn: 'snacks',
  position: 3,
  isHidden: false,
  startMinute: 900,
);
const defaultSlots = [breakfast, lunch, dinner, snacks];

final de = lookupAppLocalizations(const Locale('de'));
final en = lookupAppLocalizations(const Locale('en'));

const on = ReminderSettings(enabled: true);

/// Saturday, 14 November 2026, 12:00 (UTC, no daylight saving).
final saturdayNoon = tz.TZDateTime(tz.UTC, 2026, 11, 14, 12);

List<AppNotification> plan({
  ReminderSettings settings = on,
  tz.TZDateTime? now,
  List<MealSlot> slots = defaultSlots,
  Map<String, Set<int>> logged = const {},
  AppLocalizations? l10n,
  int maxCount = maxPlannedNotifications,
}) => planReminders(
  settings: settings,
  now: now ?? saturdayNoon,
  slots: slots,
  loggedSlotsByDay: logged,
  l10n: l10n ?? de,
  maxCount: maxCount,
);

/// "2026-11-14 14:00 meal" – short, readable lines for expectations.
String line(AppNotification n) {
  final t = n.time!;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)} ${n.kind.name}';
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('switched off: nothing is planned', () {
    expect(plan(settings: const ReminderSettings()), isEmpty);
  });

  test('defaults: breakfast 10:00, lunch 14:00, dinner 20:00, evening 21:00 '
      'for today and 6 days, the weekly review on Sunday 19:00, no snacks', () {
    final result = plan();
    // Today (12:00): breakfast is over; 6 more days with 4 each; Sunday.
    expect(result, hasLength(3 + 6 * 4 + 1));
    expect(result.take(9).map(line), [
      '2026-11-14 14:00 meal',
      '2026-11-14 20:00 meal',
      '2026-11-14 21:00 evening',
      '2026-11-15 10:00 meal',
      '2026-11-15 14:00 meal',
      '2026-11-15 19:00 weekly',
      '2026-11-15 20:00 meal',
      '2026-11-15 21:00 evening',
      '2026-11-16 10:00 meal',
    ]);
    // The last day of the window is Friday, 20 November.
    expect(line(result.last), '2026-11-20 21:00 evening');
    expect(result.where((n) => n.payload == 'meal:4'), isEmpty);
    // Soonest first, every id once.
    expect(result.map((n) => n.id).toSet(), hasLength(result.length));
  });

  test('only times after now', () {
    final result = plan(now: tz.TZDateTime(tz.UTC, 2026, 11, 14, 14));
    // 14:00 itself is "now", not after it.
    expect(result.first.time, tz.TZDateTime(tz.UTC, 2026, 11, 14, 20));
  });

  test('a meal with an entry on a day gets no reminder on that day', () {
    final result = plan(
      logged: {
        '2026-11-14': {2},
        '2026-11-16': {1, 3},
      },
    );
    final lines = result.map(line).toList();
    expect(lines, isNot(contains('2026-11-14 14:00 meal')));
    expect(lines, contains('2026-11-14 20:00 meal'));
    expect(lines, contains('2026-11-15 14:00 meal'));
    expect(lines, isNot(contains('2026-11-16 10:00 meal')));
    expect(lines, isNot(contains('2026-11-16 20:00 meal')));
    expect(lines, contains('2026-11-16 14:00 meal'));
    // The evening reminder comes anyway.
    expect(lines, contains('2026-11-14 21:00 evening'));
  });

  test('hidden meals never, own meals and snacks only with a time, '
      'a meal switched off never', () {
    const brunch = MealSlot(
      id: 7,
      customName: 'Brunch',
      position: 4,
      isHidden: false,
    );
    const hiddenSupper = MealSlot(
      id: 8,
      customName: 'Spätmahl',
      position: 5,
      isHidden: true,
    );
    final settings = on.copyWith(
      evening: false,
      weekly: false,
      mealMinutes: {1: null, 4: 16 * 60, 7: 11 * 60 + 30, 8: 22 * 60},
    );
    final result = plan(
      settings: settings,
      slots: [...defaultSlots, brunch, hiddenSupper],
    );
    final today = result
        .where((n) => n.time!.day == 14)
        .map((n) => '${line(n)} ${n.payload}');
    expect(today, [
      '2026-11-14 14:00 meal meal:2',
      '2026-11-14 16:00 meal meal:4',
      '2026-11-14 20:00 meal meal:3',
    ]);
    final tomorrow = result
        .where((n) => n.time!.day == 15)
        .map((n) => '${line(n)} ${n.payload}');
    expect(tomorrow, [
      '2026-11-15 11:30 meal meal:7',
      '2026-11-15 14:00 meal meal:2',
      '2026-11-15 16:00 meal meal:4',
      '2026-11-15 20:00 meal meal:3',
    ]);
  });

  test('each kind can be switched off on its own', () {
    Set<NotificationKind> kinds(ReminderSettings s) =>
        plan(settings: s).map((n) => n.kind).toSet();
    expect(kinds(on.copyWith(meals: false)), {
      NotificationKind.evening,
      NotificationKind.weekly,
    });
    expect(kinds(on.copyWith(evening: false)), {
      NotificationKind.meal,
      NotificationKind.weekly,
    });
    expect(kinds(on.copyWith(weekly: false)), {
      NotificationKind.meal,
      NotificationKind.evening,
    });
  });

  test('own times for the evening and the weekly review', () {
    final result = plan(
      settings: on.copyWith(
        meals: false,
        eveningMinute: 22 * 60 + 15,
        weeklyMinute: 9 * 60 + 45,
      ),
    );
    expect(result.take(3).map(line), [
      '2026-11-14 22:15 evening',
      '2026-11-15 09:45 weekly',
      '2026-11-15 22:15 evening',
    ]);
  });

  group('weekly review', () {
    List<String> weekly(tz.TZDateTime now) => [
      for (final n in plan(now: now))
        if (n.kind == NotificationKind.weekly) '${line(n)} ${n.payload}',
    ];

    test('on Sunday before 19:00: today', () {
      expect(weekly(tz.TZDateTime(tz.UTC, 2026, 11, 15, 18, 59)), [
        '2026-11-15 19:00 weekly stats',
      ]);
    });

    test('on Sunday after 19:00: next Sunday (one week later)', () {
      expect(weekly(tz.TZDateTime(tz.UTC, 2026, 11, 15, 19, 30)), [
        '2026-11-22 19:00 weekly stats',
      ]);
    });

    test('on Monday: the coming Sunday', () {
      expect(weekly(tz.TZDateTime(tz.UTC, 2026, 11, 16, 8)), [
        '2026-11-22 19:00 weekly stats',
      ]);
    });
  });

  test('far below the 64 pending notifications of iOS: the soonest '
      '$maxPlannedNotifications are kept', () {
    final many = [
      for (var i = 0; i < 10; i++)
        MealSlot(
          id: 20 + i,
          customName: 'Mahlzeit $i',
          position: i,
          isHidden: false,
        ),
    ];
    final settings = on.copyWith(
      mealMinutes: {for (var i = 0; i < 10; i++) 20 + i: 13 * 60 + i},
    );
    final all = plan(settings: settings, slots: many, maxCount: 1000);
    expect(all.length, greaterThan(maxPlannedNotifications));
    final kept = plan(settings: settings, slots: many);
    expect(kept, hasLength(maxPlannedNotifications));
    expect(kept, all.take(maxPlannedNotifications).toList());
    expect(maxPlannedNotifications, lessThan(64));
  });

  group('daylight saving time in Europe/Berlin', () {
    late tz.Location berlin;
    setUp(() => berlin = tz.getLocation('Europe/Berlin'));

    test('spring (29 March 2026): 10:00 stays 10:00 wall-clock time, '
        'one hour less in UTC', () {
      // Saturday before the change.
      final result = plan(now: tz.TZDateTime(berlin, 2026, 3, 28, 12));
      final breakfasts = [
        for (final n in result)
          if (n.payload == 'meal:1') n.time!,
      ];
      expect(breakfasts.take(2).map((t) => '${t.day}. ${t.hour}:00'), [
        '29. 10:00',
        '30. 10:00',
      ]);
      // 29 March: CEST (UTC+2) → 08:00 UTC; the day before was UTC+1.
      expect(breakfasts.first.toUtc(), DateTime.utc(2026, 3, 29, 8));
      final evenings = [
        for (final n in result)
          if (n.kind == NotificationKind.evening) n.time!.toUtc(),
      ];
      expect(evenings.take(2), [
        DateTime.utc(2026, 3, 28, 20),
        DateTime.utc(2026, 3, 29, 19),
      ]);
    });

    test('autumn (25 October 2026): 21:00 stays 21:00, one hour more in '
        'UTC', () {
      final result = plan(now: tz.TZDateTime(berlin, 2026, 10, 24, 12));
      final evenings = [
        for (final n in result)
          if (n.kind == NotificationKind.evening) n.time!,
      ];
      expect(evenings.take(3).map((t) => '${t.day}. ${t.hour}:00'), [
        '24. 21:00',
        '25. 21:00',
        '26. 21:00',
      ]);
      expect(evenings.take(2).map((t) => t.toUtc()), [
        DateTime.utc(2026, 10, 24, 19),
        DateTime.utc(2026, 10, 25, 20),
      ]);
    });

    test('a time that does not exist on the spring day (02:30) is still '
        'planned once that day', () {
      final result = plan(
        now: tz.TZDateTime(berlin, 2026, 3, 28, 12),
        settings: on.copyWith(
          meals: false,
          weekly: false,
          eveningMinute: 2 * 60 + 30,
        ),
      );
      final onTheDay = [
        for (final n in result)
          if (n.time!.month == 3 && n.time!.day == 29) n.time!,
      ];
      expect(onTheDay, hasLength(1));
      expect(onTheDay.single.hour, 3);
    });
  });

  group('texts', () {
    test('German, with the right article per meal', () {
      const brotzeit = MealSlot(
        id: 9,
        customName: 'Brotzeit',
        position: 4,
        isHidden: false,
      );
      final result = plan(
        settings: on.copyWith(mealMinutes: {4: 16 * 60, 9: 17 * 60}),
        slots: [...defaultSlots, brotzeit],
        now: tz.TZDateTime(tz.UTC, 2026, 11, 14, 8),
      );
      String bodyOf(String payload) =>
          result.firstWhere((n) => n.payload == payload).body;
      final first = result.firstWhere((n) => n.payload == 'meal:1');
      expect(first.title, 'Frühstück schon eingetragen?');
      expect(
        bodyOf('meal:1'),
        'Für dein Frühstück ist heute noch nichts eingetragen – tippe hier '
        'zum Nachtragen.',
      );
      expect(bodyOf('meal:2'), startsWith('Für dein Mittagessen ist'));
      expect(bodyOf('meal:3'), startsWith('Für dein Abendessen ist'));
      expect(bodyOf('meal:4'), startsWith('Für deine Snacks ist'));
      expect(bodyOf('meal:9'), startsWith('Für „Brotzeit“ ist'));
      final evening = result.firstWhere(
        (n) => n.kind == NotificationKind.evening,
      );
      expect(evening.title, 'Alles eingetragen?');
      expect(evening.body, 'Denk dran, deinen Tag vollständig einzutragen.');
      final weekly = result.firstWhere(
        (n) => n.kind == NotificationKind.weekly,
      );
      expect(weekly.title, 'Dein Wochenrückblick');
      expect(
        weekly.body,
        'Deine Woche ist fertig – schau dir deine Statistik an.',
      );
      expect(first.channelName, 'Erinnerungen');
      expect(first.kind.channelId, 'reminders');
    });

    test('English', () {
      final result = plan(l10n: en);
      final lunchReminder = result.first;
      expect(lunchReminder.title, 'Lunch logged yet?');
      expect(
        lunchReminder.body,
        'Nothing is logged for Lunch today yet – tap here to add it.',
      );
    });

    test('goal reached: neutral for kcal, positive for protein', () {
      final kcal = goalReachedNotification(
        NotificationKind.goalKcal,
        '2026-11-14',
        de,
      );
      expect(kcal.title, 'Kalorienziel erreicht');
      expect(kcal.body, 'Du hast dein Kalorienziel für heute erreicht.');
      expect(kcal.time, isNull);
      expect(kcal.payload, 'today');
      expect(kcal.kind.channelId, 'goals');
      final protein = goalReachedNotification(
        NotificationKind.goalProtein,
        '2026-11-14',
        de,
      );
      expect(protein.title, 'Eiweißziel geschafft!');
      expect(kcal.id, isNot(protein.id));
    });
  });

  group('ids', () {
    test('the same day and kind give the same id, others another', () {
      final ids = {
        for (final kind in NotificationKind.values)
          if (kind != NotificationKind.fastingDone)
            for (final day in ['2026-11-14', '2026-11-15', '2027-01-01'])
              for (final slot in [1, 2, 3])
                (kind, day, slot): notificationId(kind, day, mealSlotId: slot),
      };
      expect(
        notificationId(NotificationKind.evening, '2026-11-14'),
        ids[(NotificationKind.evening, '2026-11-14', 1)],
      );
      final distinct = {
        for (final MapEntry(:key, :value) in ids.entries)
          if (key.$1 == NotificationKind.meal || key.$3 == 1) value,
      };
      // 3 days × (3 meals + every other kind but "Fasten geschafft").
      expect(distinct, hasLength(3 * (3 + NotificationKind.values.length - 2)));
      // Android needs 32-bit ids.
      expect(ids.values.every((id) => id > 0 && id < 0x7fffffff), isTrue);
    });

    test('"Fasten geschafft" has its own id above all others', () {
      // The highest id: day 9999 after 2000, meal code 999.
      expect(
        notificationId(NotificationKind.meal, '2027-05-18', mealSlotId: 899),
        lessThan(fastingNotificationId),
      );
      expect(fastingNotificationId, lessThan(0x7fffffff));
      expect(
        () => notificationId(NotificationKind.fastingDone, '2026-11-14'),
        throwsArgumentError,
      );
    });
  });

  group('tap targets', () {
    test('meal → add food for that meal on today', () {
      expect(
        notificationTarget(
          'meal:2',
          today: '2026-11-14',
          visibleSlotIds: {1, 2},
        ),
        '/today/add/2026-11-14/2',
      );
    });

    test('a hidden or deleted meal → Heute', () {
      expect(
        notificationTarget('meal:3', today: '2026-11-14', visibleSlotIds: {1}),
        '/today',
      );
      expect(
        notificationTarget('meal:x', today: '2026-11-14', visibleSlotIds: {1}),
        '/today',
      );
    });

    test('weekly → statistics; others and unknown → Heute', () {
      const t = '2026-11-14';
      expect(
        notificationTarget('stats', today: t, visibleSlotIds: {}),
        '/stats',
      );
      expect(
        notificationTarget('today', today: t, visibleSlotIds: {}),
        '/today',
      );
      expect(notificationTarget(null, today: t, visibleSlotIds: {}), '/today');
      expect(notificationTarget('???', today: t, visibleSlotIds: {}), '/today');
    });
  });

  group('goalJustReached', () {
    test('only when the total crosses the goal', () {
      expect(goalJustReached(before: 1900, after: 2000, goal: 2000), isTrue);
      expect(goalJustReached(before: 1900, after: 2300, goal: 2000), isTrue);
      expect(goalJustReached(before: 1900, after: 1999, goal: 2000), isFalse);
      // Already above before: no second time.
      expect(goalJustReached(before: 2000, after: 2300, goal: 2000), isFalse);
      // Going down (an entry deleted).
      expect(goalJustReached(before: 2300, after: 1900, goal: 2000), isFalse);
    });

    test('never without a goal', () {
      expect(goalJustReached(before: 0, after: 5000, goal: null), isFalse);
      expect(goalJustReached(before: 0, after: 50, goal: 0), isFalse);
    });
  });

  test('loggedSlotsByDay groups meal ids per day', () {
    DiaryEntry entry(String day, int slot) => DiaryEntry(
      id: slot,
      day: day,
      mealSlotId: slot,
      name: 'x',
      amount: 1,
      isLiquid: false,
      createdAt: DateTime(2026),
    );
    expect(
      loggedSlotsByDay([
        entry('2026-11-14', 1),
        entry('2026-11-14', 3),
        entry('2026-11-15', 1),
        entry('2026-11-14', 1),
      ]),
      {
        '2026-11-14': {1, 3},
        '2026-11-15': {1},
      },
    );
  });

  test('defaultMealReminderMinute: 10:00, 14:00, 20:00, none for snacks and '
      'own meals', () {
    expect(defaultMealReminderMinute(breakfast), 600);
    expect(defaultMealReminderMinute(lunch), 840);
    expect(defaultMealReminderMinute(dinner), 1200);
    expect(defaultMealReminderMinute(snacks), isNull);
    expect(
      defaultMealReminderMinute(
        const MealSlot(id: 5, position: 4, isHidden: false),
      ),
      isNull,
    );
  });
}
