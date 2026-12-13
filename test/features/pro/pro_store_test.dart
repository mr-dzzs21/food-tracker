import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/pro/pro_store.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// The parts of `InAppPurchase` the store uses.
class FakeInAppPurchase extends Fake implements InAppPurchase {
  final purchases = StreamController<List<PurchaseDetails>>.broadcast();
  final completed = <PurchaseDetails>[];
  final bought = <String>[];
  var available = true;
  var restores = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => purchases.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final (id, price) in [
            ('mealtrack.pro.monthly', '4,99 €'),
            ('mealtrack.pro.yearly', '29,99 €'),
            ('other', '1 €'),
          ])
            if (ids.contains(id))
              ProductDetails(
                id: id,
                title: id,
                description: '',
                price: price,
                rawPrice: 0,
                currencyCode: 'EUR',
              ),
        ],
        notFoundIDs: const [],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought.add(purchaseParam.productDetails.id);
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) async =>
      restores++;
}

PurchaseDetails purchase(PurchaseStatus status, {bool complete = true}) =>
    PurchaseDetails(
        productID: 'mealtrack.pro.yearly',
        verificationData: PurchaseVerificationData(
          localVerificationData: '{}',
          serverVerificationData: 'jws-${status.name}',
          source: 'app_store',
        ),
        transactionDate: '0',
        status: status,
      )
      ..pendingCompletePurchase = complete
      ..error = status == PurchaseStatus.error
          ? IAPError(source: 'app_store', code: 'x', message: 'refused')
          : null;

void main() {
  late FakeInAppPurchase iap;
  late AppStoreProStore store;

  setUp(() {
    iap = FakeInAppPurchase();
    store = AppStoreProStore(
      iap,
      introEligible: (id) async => true,
      entitlements: () async => ['jws-now'],
    );
    addTearDown(store.dispose);
  });

  test('offers both plans with store prices, the trial only yearly', () async {
    final offers = await store.offers();
    expect(offers.map((o) => (o.plan, o.price, o.freeTrial)), [
      (ProPlan.yearly, '29,99 €', true),
      (ProPlan.monthly, '4,99 €', false),
    ]);
  });

  test('no trial when Apple says the user had it', () async {
    final used = AppStoreProStore(iap, introEligible: (id) async => false);
    addTearDown(used.dispose);
    expect((await used.offers()).first.freeTrial, isFalse);
  });

  test('nothing for sale when the store is not available', () async {
    iap.available = false;
    expect(await store.offers(), isEmpty);
  });

  test('buys the loaded product of a plan', () async {
    await store.offers();
    await store.buy(ProPlan.monthly);
    expect(iap.bought, ['mealtrack.pro.monthly']);
  });

  test('buying before the products are loaded is an error event', () async {
    final events = <ProPurchaseEvent>[];
    store.events.listen(events.add);
    await store.buy(ProPlan.yearly);
    await pumpEventQueue();
    expect(events.single, isA<ProPurchaseError>());
    expect(iap.bought, isEmpty);
  });

  test('turns purchases into events and finishes them with Apple', () async {
    final events = <ProPurchaseEvent>[];
    store.events.listen(events.add);
    final bought = purchase(PurchaseStatus.purchased);
    final restored = purchase(PurchaseStatus.restored);
    final pending = purchase(PurchaseStatus.pending, complete: false);
    final cancelled = purchase(PurchaseStatus.canceled);
    final failed = purchase(PurchaseStatus.error);
    iap.purchases.add([bought, restored, pending, cancelled, failed]);
    await pumpEventQueue();

    expect(events[0], isA<ProPurchased>());
    expect((events[0] as ProPurchased).jws, 'jws-purchased');
    expect((events[1] as ProRestored).jws, 'jws-restored');
    expect(events[2], isA<ProPending>());
    expect(events[3], isA<ProCancelled>());
    expect((events[4] as ProPurchaseError).message, 'refused');
    // A pending purchase is not finished yet; all others are.
    expect(iap.completed, [bought, restored, cancelled, failed]);
  });

  test('„Code einlösen“ opens Apple\'s sheet for offer codes', () async {
    var sheets = 0;
    final withSheet = AppStoreProStore(
      iap,
      introEligible: (id) async => true,
      redeemSheet: () async => sheets++,
    );
    addTearDown(withSheet.dispose);
    expect(withSheet.canRedeemCodes, isTrue);
    await withSheet.redeemCode();
    expect(sheets, 1);
    // A redeemed code arrives like a purchase.
    final events = <ProPurchaseEvent>[];
    withSheet.events.listen(events.add);
    iap.purchases.add([purchase(PurchaseStatus.purchased)]);
    await pumpEventQueue();
    expect(events.single, isA<ProPurchased>());
  });

  test('without a store there are no codes to redeem', () {
    expect(const UnavailableProStore().canRedeemCodes, isFalse);
  });

  test('restore asks Apple; entitlements come from StoreKit', () async {
    await store.restore();
    expect(iap.restores, 1);
    expect(await store.currentEntitlements(), ['jws-now']);
  });
}
