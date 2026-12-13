import 'dart:async';

import 'package:food_tracker/features/pro/pro_store.dart';

/// A store without Apple: fixed offers, the current entitlements to hand
/// out, and events the test sends itself ([emit]).
class FakeProStore implements ProStore {
  FakeProStore({
    this.offerList = const [
      ProOffer(plan: ProPlan.yearly, price: '29,99 €', freeTrial: true),
      ProOffer(plan: ProPlan.monthly, price: '4,99 €'),
    ],
    List<String>? entitlements,
  }) : entitlements = entitlements ?? [];

  final List<ProOffer> offerList;

  /// What [currentEntitlements] returns (JWS strings).
  List<String> entitlements;

  final bought = <ProPlan>[];
  var restores = 0;
  var codeSheets = 0;

  /// Whether this store can redeem offer codes (Apple's sheet).
  bool redeemable = true;
  final _events = StreamController<ProPurchaseEvent>.broadcast();

  void emit(ProPurchaseEvent event) => _events.add(event);

  @override
  Future<List<ProOffer>> offers() async => offerList;

  @override
  Future<void> buy(ProPlan plan) async => bought.add(plan);

  @override
  Future<void> restore() async => restores++;

  @override
  bool get canRedeemCodes => redeemable;

  @override
  Future<void> redeemCode() async => codeSheets++;

  @override
  Future<List<String>> currentEntitlements() async => [...entitlements];

  @override
  Stream<ProPurchaseEvent> get events => _events.stream;
}
