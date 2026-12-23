import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/core/widgets/buttons.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/pro/paywall_page.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_pro_store.dart';
import '../../helpers/pro_helpers.dart';
import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late FakeProStore store;
  late FakeProStatus status;

  setUp(() {
    db = newTestDatabase();
    store = FakeProStore();
    status = FakeProStatus();
  });
  tearDown(() => db.close());

  /// Starts the app and opens Profil → „Mealtrack AI Pro“.
  Future<void> openPaywall(
    WidgetTester tester, {
    Locale locale = const Locale('de'),
    Size size = const Size(800, 2000),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      locale: locale,
      extraOverrides: proOverrides(store: store, status: status),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AppNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mealtrack AI Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mealtrack AI Pro'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  }

  CtaButton cta(WidgetTester tester) =>
      tester.widget<CtaButton>(find.byType(CtaButton));

  testWidgets('shows both plans with store prices and the trial', (
    tester,
  ) async {
    await openPaywall(tester);
    expect(find.text('29,99 € / Jahr'), findsOneWidget);
    expect(find.text('4,99 € / Monat'), findsOneWidget);
    expect(find.text('7 Tage gratis'), findsOneWidget);
    // The yearly plan is chosen first.
    expect(cta(tester).label, '7 Tage gratis testen');
    expect(
      find.text('7 Tage gratis, danach 29,99 € pro Jahr.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Monatlich'));
    await tester.pumpAndSettle();
    expect(cta(tester).label, 'Pro holen');
    expect(find.textContaining('danach 29,99 €'), findsNothing);
  });

  testWidgets('no trial text when Apple says the trial was used', (
    tester,
  ) async {
    store = FakeProStore(
      offerList: const [
        ProOffer(plan: ProPlan.yearly, price: '29,99 €'),
        ProOffer(plan: ProPlan.monthly, price: '4,99 €'),
      ],
    );
    await openPaywall(tester);
    expect(find.text('7 Tage gratis'), findsNothing);
    expect(cta(tester).label, 'Pro holen');
  });

  testWidgets('shows renewal notice, restore and both links', (tester) async {
    await openPaywall(tester);
    expect(find.textContaining('verlängert sich automatisch'), findsOneWidget);
    expect(find.textContaining('in den Einstellungen'), findsOneWidget);
    expect(find.text('Kauf wiederherstellen'), findsOneWidget);
    expect(find.text('Nutzungsbedingungen (EULA)'), findsOneWidget);
    expect(find.text('Datenschutzerklärung'), findsOneWidget);
    // The fair daily limits are named, not hidden.
    expect(find.textContaining('bis zu 10 Fotos'), findsOneWidget);
  });

  testWidgets('buying calls the store with the chosen plan', (tester) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    expect(store.bought, [ProPlan.yearly]);
    // Waiting for Apple: no second tap.
    expect(cta(tester).onPressed, isNull);
  });

  testWidgets('cancel leaves the paywall usable', (tester) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    store.emit(const ProCancelled());
    await tester.pumpAndSettle();
    expect(cta(tester).onPressed, isNotNull);
    expect(find.textContaining('nicht geklappt'), findsNothing);
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  testWidgets('pending shows a waiting note', (tester) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    store.emit(const ProPending());
    await tester.pumpAndSettle();
    expect(find.textContaining('wartet noch auf Bestätigung'), findsOneWidget);
    expect(cta(tester).onPressed, isNotNull);
  });

  testWidgets('an error shows a message and the buttons work again', (
    tester,
  ) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    store.emit(const ProPurchaseError('refused'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nicht geklappt'), findsOneWidget);
    expect(cta(tester).onPressed, isNotNull);
  });

  testWidgets('closes and thanks after Pro turns on', (tester) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    store.emit(const ProPurchased('jws'));
    await tester.pump();
    status.set(ProStatus(pro: true, expiresAt: DateTime.utc(2027, 12, 20)));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsNothing);
    expect(
      find.text('Danke! Mealtrack AI Pro ist jetzt aktiv.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'an absent response offers retry and delayed activation still closes',
    (tester) async {
      await openPaywall(tester);
      await tester.tap(find.byType(CtaButton));
      await tester.pump();
      store.emit(const ProPurchased('delayed'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Kauf erneut prüfen'), findsOneWidget);
      expect(cta(tester).onPressed, isNotNull);
      status.set(ProStatus(pro: true, expiresAt: DateTime.utc(2028)));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
      expect(
        find.text('Danke! Mealtrack AI Pro ist jetzt aktiv.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a purchase the server could not confirm yet says so', (
    tester,
  ) async {
    await openPaywall(tester);
    await tester.tap(find.byType(CtaButton));
    await tester.pump();
    store.emit(const ProPurchased('jws'));
    await tester.pump();
    status.set(
      const ProStatus(pro: false, freeLeft: 10, failure: ProSyncOffline()),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('bei Apple angekommen'), findsOneWidget);
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  testWidgets('„Code einlösen“ opens Apple\'s sheet; a redeemed code thanks '
      'and closes', (tester) async {
    await openPaywall(tester);
    await tester.tap(find.text('Code einlösen'));
    await tester.pump();
    expect(store.codeSheets, 1);
    store.emit(const ProPurchased('jws-code'));
    await tester.pump();
    status.set(ProStatus(pro: true, expiresAt: DateTime.utc(2028)));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsNothing);
    expect(
      find.text('Danke! Mealtrack AI Pro ist jetzt aktiv.'),
      findsOneWidget,
    );
  });

  testWidgets('no „Code einlösen“ where the store has no codes', (
    tester,
  ) async {
    store = FakeProStore()..redeemable = false;
    await openPaywall(tester);
    expect(find.text('Code einlösen'), findsNothing);
  });

  testWidgets('shows too many devices', (tester) async {
    status.afterSync = const ProStatus(
      pro: false,
      freeLeft: 0,
      failure: TooManyDevices(),
    );
    await openPaywall(tester);
    await tester.tap(find.text('Kauf wiederherstellen'));
    await tester.pumpAndSettle();
    expect(store.restores, 1);
    expect(status.syncs, 1);
    expect(find.textContaining('5 anderen Geräten'), findsOneWidget);
  });

  testWidgets('restore without a subscription says so', (tester) async {
    status.afterSync = const ProStatus(pro: false, freeLeft: 4);
    await openPaywall(tester);
    await tester.tap(find.text('Kauf wiederherstellen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kein aktives Abo'), findsOneWidget);
  });

  testWidgets('restore that finds the subscription closes with thanks', (
    tester,
  ) async {
    status.afterSync = ProStatus(pro: true, expiresAt: DateTime.utc(2027));
    await openPaywall(tester);
    await tester.tap(find.text('Kauf wiederherstellen'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsNothing);
    expect(
      find.text('Danke! Mealtrack AI Pro ist jetzt aktiv.'),
      findsOneWidget,
    );
  });

  testWidgets('without offers: the store is not reachable', (tester) async {
    store = FakeProStore(offerList: const []);
    await openPaywall(tester);
    expect(
      find.textContaining('App Store ist gerade nicht erreichbar'),
      findsOneWidget,
    );
    expect(find.byType(CtaButton), findsNothing);
    expect(find.text('Kauf wiederherstellen'), findsOneWidget);
  });

  testWidgets('with Pro: until when, and „Abo verwalten“', (tester) async {
    status = FakeProStatus(
      ProStatus(pro: true, expiresAt: DateTime.utc(2027, 12, 13, 10)),
    );
    await openPaywall(tester);
    expect(find.text('Mealtrack AI Pro ist aktiv'), findsOneWidget);
    expect(find.textContaining('13.12.2027'), findsWidgets);
    expect(find.text('Abo verwalten'), findsOneWidget);
    expect(find.text('7 Tage gratis testen'), findsNothing);
  });

  testWidgets('English texts', (tester) async {
    await openPaywall(tester, locale: const Locale('en'));
    expect(find.text('29,99 € / year'), findsOneWidget);
    expect(cta(tester).label, 'Try 7 days free');
    expect(find.text('Restore purchase'), findsOneWidget);
    expect(find.text('Redeem code'), findsOneWidget);
    expect(find.text('Terms of Use (EULA)'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
  });

  testWidgets('phone size at text scale 2.0: everything fits', (tester) async {
    await openPaywall(tester, size: const Size(390, 844), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Datenschutzerklärung'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(PaywallPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}
