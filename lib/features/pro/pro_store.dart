import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

/// The two plans of Mealtrack AI Pro (App Store Connect, group „Mealtrack AI Pro“).
enum ProPlan { yearly, monthly }

/// The App Store product ids of the plans.
const proProductIds = {
  ProPlan.yearly: 'mealtrack.pro.yearly',
  ProPlan.monthly: 'mealtrack.pro.monthly',
};

/// What the server grants (server/wrangler.jsonc and server/src/limits.ts);
/// the app only names it.
const proFreeActions = 10;
const proDailyPhotos = 10;
const proDailyEstimates = 10;
const proDailyRecipes = 3;
const proDeviceLimit = 5;

/// A plan as the store sells it in the user's country.
class ProOffer {
  const ProOffer({
    required this.plan,
    required this.price,
    this.freeTrial = false,
  });

  final ProPlan plan;

  /// The price as the store formats it („29,99 €“). Never hard-coded:
  /// Apple sets it per country.
  final String price;

  /// Whether this user can still get the free trial of this plan (the
  /// yearly plan's 7 days, once per Apple ID). The plugin does not tell the
  /// trial's length; the paywall's text names the 7 days of the offer in App
  /// Store Connect.
  final bool freeTrial;
}

/// What happened to a purchase (from the store's purchase stream).
sealed class ProPurchaseEvent {
  const ProPurchaseEvent();
}

/// A plan was bought (or renewed); [jws] is Apple's signed transaction.
class ProPurchased extends ProPurchaseEvent {
  const ProPurchased(this.jws);

  final String jws;
}

/// „Kauf wiederherstellen“ found a transaction.
class ProRestored extends ProPurchaseEvent {
  const ProRestored(this.jws);

  final String jws;
}

/// Waiting for someone else (Ask to Buy) or the bank.
class ProPending extends ProPurchaseEvent {
  const ProPending();
}

/// The user closed Apple's purchase sheet.
class ProCancelled extends ProPurchaseEvent {
  const ProCancelled();
}

/// The store refused or failed.
class ProPurchaseError extends ProPurchaseEvent {
  const ProPurchaseError(this.message);

  final String message;
}

/// Buying and restoring Mealtrack AI Pro. [AppStoreProStore] on iOS; tests use
/// a fake.
abstract class ProStore {
  /// The plans for sale; empty when the store is not reachable.
  Future<List<ProOffer>> offers();

  /// Opens Apple's purchase sheet; the result comes as an [events] event.
  Future<void> buy(ProPlan plan);

  /// Asks Apple for earlier purchases; they come as [ProRestored] events.
  Future<void> restore();

  /// Apple's signed transactions of the subscriptions the user has now.
  Future<List<String>> currentEntitlements();

  /// Whether [redeemCode] can open a sheet for offer codes.
  bool get canRedeemCodes;

  /// Opens Apple's sheet for an offer code (for example a free year for
  /// friends, made in App Store Connect). A redeemed code arrives in
  /// [events] like a purchase.
  Future<void> redeemCode();

  Stream<ProPurchaseEvent> get events;
}

/// The App Store through `in_app_purchase` (StoreKit 2). Every purchased or
/// restored transaction is handed on and then finished with Apple, also when
/// our server cannot be reached: Apple's record stays, and the app sends the
/// current entitlements again at the next start.
class AppStoreProStore implements ProStore {
  AppStoreProStore(
    this._store, {
    Future<bool> Function(String productId)? introEligible,
    Future<List<String>> Function()? entitlements,
    Future<void> Function()? redeemSheet,
  }) : _introEligible = introEligible ?? SK2Product.isIntroductoryOfferEligible,
       _entitlements = entitlements ?? _storeKitEntitlements,
       _redeemSheet = redeemSheet ?? AppStore().presentOfferCodeRedeemSheet {
    _subscription = _store.purchaseStream.listen(_onPurchases);
  }

  final InAppPurchase _store;
  final Future<bool> Function(String productId) _introEligible;
  final Future<List<String>> Function() _entitlements;
  final Future<void> Function() _redeemSheet;
  final _events = StreamController<ProPurchaseEvent>.broadcast();
  late final StreamSubscription<List<PurchaseDetails>> _subscription;
  final _products = <ProPlan, ProductDetails>{};

  static Future<List<String>> _storeKitEntitlements() async => [
    for (final transaction in await SK2Transaction.currentEntitlements())
      if (transaction.receiptData case final jws? when jws.isNotEmpty) jws,
  ];

  @override
  Stream<ProPurchaseEvent> get events => _events.stream;

  @override
  Future<List<ProOffer>> offers() async {
    if (!await _store.isAvailable()) return const [];
    final response = await _store.queryProductDetails(
      proProductIds.values.toSet(),
    );
    final offers = <ProOffer>[];
    for (final plan in ProPlan.values) {
      final details = response.productDetails
          .where((product) => product.id == proProductIds[plan])
          .firstOrNull;
      if (details == null) continue;
      _products[plan] = details;
      offers.add(
        ProOffer(
          plan: plan,
          price: details.price,
          freeTrial:
              plan == ProPlan.yearly && await _eligible(proProductIds[plan]!),
        ),
      );
    }
    return offers;
  }

  Future<bool> _eligible(String productId) async {
    try {
      return await _introEligible(productId);
    } on Exception {
      return false;
    }
  }

  @override
  Future<void> buy(ProPlan plan) async {
    final details = _products[plan];
    if (details == null) {
      _events.add(const ProPurchaseError('product not loaded'));
      return;
    }
    try {
      // Subscriptions are bought like non-consumables.
      await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
    } on Exception catch (error) {
      _events.add(ProPurchaseError('$error'));
    }
  }

  @override
  Future<void> restore() => _store.restorePurchases();

  @override
  Future<List<String>> currentEntitlements() => _entitlements();

  @override
  bool get canRedeemCodes => true;

  @override
  Future<void> redeemCode() async {
    try {
      await _redeemSheet();
    } on Exception {
      // The sheet did not open (no App Store account): nothing changes.
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      final jws = purchase.verificationData.serverVerificationData;
      _events.add(switch (purchase.status) {
        PurchaseStatus.purchased => ProPurchased(jws),
        PurchaseStatus.restored => ProRestored(jws),
        PurchaseStatus.pending => const ProPending(),
        PurchaseStatus.canceled => const ProCancelled(),
        PurchaseStatus.error => ProPurchaseError(
          purchase.error?.message ?? 'error',
        ),
      });
      if (purchase.pendingCompletePurchase) {
        await _store.completePurchase(purchase);
      }
    }
  }

  void dispose() {
    unawaited(_subscription.cancel());
    unawaited(_events.close());
  }
}

/// No store (Android for now): nothing for sale, no entitlements.
class UnavailableProStore implements ProStore {
  const UnavailableProStore();

  @override
  Future<List<ProOffer>> offers() async => const [];

  @override
  Future<void> buy(ProPlan plan) async {}

  @override
  Future<void> restore() async {}

  @override
  Future<List<String>> currentEntitlements() async => const [];

  @override
  bool get canRedeemCodes => false;

  @override
  Future<void> redeemCode() async {}

  @override
  Stream<ProPurchaseEvent> get events => const Stream.empty();
}

/// The store of this platform. Tests override it with a fake.
final proStoreProvider = Provider<ProStore>((ref) {
  if (defaultTargetPlatform != TargetPlatform.iOS) {
    return const UnavailableProStore();
  }
  final store = AppStoreProStore(InAppPurchase.instance);
  ref.onDispose(store.dispose);
  return store;
});
