import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/fasting/fasting_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_notifications.dart';
import '../../helpers/pump_app.dart';

// The card "Fasten" on "Heute": start (with the hint who should not fast,
// once), the running fast, done, end, another start time and another plan.

void main() {
  late AppDatabase db;
  late FakeNotificationService notifications;

  setUp(() {
    db = newTestDatabase();
    notifications = FakeNotificationService();
  });
  tearDown(() => db.close());

  Future<void> pumpCard(WidgetTester tester, {Locale? locale}) =>
      pumpWidgetInApp(
        tester,
        const Scaffold(body: SingleChildScrollView(child: FastingCard())),
        db: db,
        notifications: notifications,
        locale: locale ?? const Locale('de'),
      );

  /// A fast that started [ago] before "now" (testNow, 12:00).
  Future<void> fastingSince(Duration ago, {int hours = 16}) => db
      .into(db.fastingSessions)
      .insert(
        FastingSessionsCompanion.insert(
          startedAt: testNow.subtract(ago),
          fastHours: hours,
        ),
      );

  /// Taps the start button [label] and types [hour]:[minute] in the time
  /// picker.
  Future<void> pickStart(
    WidgetTester tester,
    String label, {
    required int hour,
    required int minute,
  }) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '$hour');
    await tester.enterText(fields.at(1), '$minute');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<FastingSession?> active() => (db.select(
    db.fastingSessions,
  )..where((f) => f.endedAt.isNull())).getSingleOrNull();

  testWidgets('the first start shows who should not fast, then it runs', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('Fasten · 16:8'), findsOneWidget);
    expect(
      find.text('Starte nach der letzten Mahlzeit des Tages.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Fasten starten'));
    await tester.pumpAndSettle();
    expect(find.text('Bevor du fastest'), findsOneWidget);
    expect(find.textContaining('schwanger'), findsOneWidget);

    await tester.tap(find.text('Ich bin mindestens 18 und möchte starten'));
    await tester.pumpAndSettle();
    final fast = await active();
    expect(fast!.startedAt, testNow);
    expect(fast.fastHours, 16);
    // The notification "Fasten geschafft" needs the permission.
    expect(notifications.permissionRequests, 1);
    expect(find.text('noch 16 h'), findsOneWidget);
    expect(find.text('Ziel morgen um 04:00'), findsOneWidget);

    // The second time there is no hint.
    await tester.tap(find.text('Fasten beenden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fasten starten'));
    await tester.pumpAndSettle();
    expect(find.text('Bevor du fastest'), findsNothing);
    expect(await active(), isNotNull);
  });

  testWidgets('"Abbrechen" in the hint starts nothing', (tester) async {
    await pumpCard(tester);
    await tester.tap(find.text('Fasten starten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(await active(), isNull);
    expect(find.text('Fasten starten'), findsOneWidget);
    // Not seen as read: it comes again next time.
    expect(
      await SharedPreferencesAsync().getBool('fasting_hint_seen'),
      isNot(true),
    );
  });

  testWidgets('a running fast: time left, time fasted, end early', (
    tester,
  ) async {
    await fastingSince(const Duration(hours: 10, minutes: 48));
    await pumpCard(tester);
    expect(find.text('noch 5 h 12 min'), findsOneWidget);
    expect(find.text('10 h 48 min gefastet'), findsOneWidget);
    expect(find.text('Ziel um 17:12'), findsOneWidget);
    expect(find.text('Beginn heute 01:12'), findsOneWidget);

    await tester.tap(find.text('Fasten beenden'));
    await tester.pumpAndSettle();
    expect(await active(), isNull);
    expect(find.text('Fasten beendet nach 10 h 48 min.'), findsOneWidget);
    expect(find.text('Fasten starten'), findsOneWidget);
  });

  testWidgets('done: "Geschafft!" until the user ends it', (tester) async {
    await fastingSince(const Duration(hours: 17));
    await pumpCard(tester);
    expect(find.text('Geschafft!'), findsOneWidget);
    expect(find.text('17 h gefastet'), findsOneWidget);
    expect(find.text('Dein Fastenzeitraum endete um 11:00.'), findsOneWidget);

    await tester.tap(find.text('Fasten beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Stark – 17 h gefastet!'), findsOneWidget);
  });

  testWidgets('"Beginn" opens a time picker and moves the start', (
    tester,
  ) async {
    await fastingSince(const Duration(hours: 2));
    await pumpCard(tester);
    await pickStart(tester, 'Beginn heute 10:00', hour: 20, minute: 30);
    // 20:30 is more than 6 hours ahead (it is 12:00): yesterday evening.
    expect((await active())!.startedAt, DateTime(2026, 11, 13, 20, 30));
    expect(find.text('Beginn gestern 20:30'), findsOneWidget);
    expect(find.text('Geschafft!'), findsNothing);
    expect(find.text('noch 30 min'), findsOneWidget);
  });

  testWidgets('a start later today waits for its time; "Abbrechen" removes '
      'it', (tester) async {
    await fastingSince(Duration.zero);
    await pumpCard(tester);
    // 13:30 is 1 h 30 min ahead: this afternoon, not yesterday.
    await pickStart(tester, 'Beginn heute 12:00', hour: 13, minute: 30);
    expect((await active())!.startedAt, DateTime(2026, 11, 14, 13, 30));
    expect(find.text('beginnt um 13:30'), findsOneWidget);
    expect(find.text('in 1 h 30 min'), findsOneWidget);
    expect(find.text('Ziel morgen um 05:30'), findsOneWidget);
    expect(find.text('Beginn heute 13:30'), findsOneWidget);
    expect(find.text('Geschafft!'), findsNothing);
    expect(find.text('Fasten beenden'), findsNothing);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(await db.select(db.fastingSessions).get(), isEmpty);
    expect(find.text('Fasten starten'), findsOneWidget);
  });

  testWidgets('another plan: for the next fast and the running one', (
    tester,
  ) async {
    await fastingSince(const Duration(hours: 1));
    await pumpCard(tester);
    await tester.tap(find.byTooltip('Fasten einstellen'));
    await tester.pumpAndSettle();
    expect(find.text('16 Stunden fasten, 8 Stunden essen.'), findsOneWidget);

    await tester.tap(find.text('18:6'));
    await tester.pumpAndSettle();
    expect(find.text('18 Stunden fasten, 6 Stunden essen.'), findsOneWidget);
    expect((await active())!.fastHours, 18);
    expect(await SharedPreferencesAsync().getInt('fasting_plan_hours'), 18);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Fasten · 18:6'), findsOneWidget);
    expect(find.text('noch 17 h'), findsOneWidget);
  });

  testWidgets('English', (tester) async {
    await fastingSince(const Duration(hours: 10, minutes: 48));
    await pumpCard(tester, locale: const Locale('en'));
    expect(find.text('Fasting · 16:8'), findsOneWidget);
    expect(find.text('5 h 12 min to go'), findsOneWidget);
    expect(find.text('10 h 48 min fasted'), findsOneWidget);
    expect(find.text('End fast'), findsOneWidget);
  });
}
