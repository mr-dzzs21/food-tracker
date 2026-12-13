import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_repository.dart';
import '../photo/meal_ai_server.dart';
import '../photo/meal_recognizer.dart';
import 'pro_store.dart';

/// Why the last sync with the server did not give a status.
sealed class ProSyncFailure {
  const ProSyncFailure();
}

/// The subscription is already used on five other devices.
class TooManyDevices extends ProSyncFailure {
  const TooManyDevices();
}

/// No answer or an error of the server; the next start or resume tries again.
class ProSyncOffline extends ProSyncFailure {
  const ProSyncOffline();
}

/// Mealtrack AI Pro as the server sees this device.
class ProStatus {
  const ProStatus({
    required this.pro,
    this.expiresAt,
    this.freeLeft,
    this.failure,
  });

  /// Before the server answered (or without an AI server).
  const ProStatus.unknown() : this(pro: false);

  final bool pro;

  /// When the subscription ends or renews (UTC); `null` without Pro.
  final DateTime? expiresAt;

  /// Free AI actions left; `null` while unknown.
  final int? freeLeft;

  /// Set when the last sync failed; the other fields are the last known.
  final ProSyncFailure? failure;

  ProStatus withFailure(ProSyncFailure? failure) => ProStatus(
    pro: pro,
    expiresAt: expiresAt,
    freeLeft: freeLeft,
    failure: failure,
  );
}

/// The Pro status of this device: sent to the server with Apple's current
/// entitlements on start, on resume (app.dart) and after every purchase or
/// restore. The server decides; the app only shows it.
class ProStatusNotifier extends AsyncNotifier<ProStatus> {
  /// For the small JSON request.
  static const timeout = Duration(seconds: 15);

  /// Transactions per request (the server takes at most 10).
  static const maxTransactions = 10;

  /// Transactions from purchase events that wait for the next sync.
  final _pending = <String>{};
  Future<void>? _running;
  var _again = false;

  @override
  Future<ProStatus> build() async {
    final subscription = ref.watch(proStoreProvider).events.listen(_onEvent);
    ref.onDispose(subscription.cancel);
    final reports = ref
        .watch(freeLeftReportsProvider)
        .stream
        .listen(updateFreeLeft);
    ref.onDispose(reports.cancel);
    if (ref.watch(mealAiServerProvider) == null) {
      return const ProStatus.unknown();
    }
    // Allowing the AI features later builds this again and asks the server.
    await ref.watch(mealAiConsentProvider.future);
    return _fetch(const ProStatus.unknown());
  }

  void _onEvent(ProPurchaseEvent event) {
    switch (event) {
      case ProPurchased(:final jws) || ProRestored(:final jws):
        if (jws.isNotEmpty) _pending.add(jws);
        unawaited(sync());
      case ProPending() || ProCancelled() || ProPurchaseError():
        break;
    }
  }

  /// Sends the current entitlements (and new purchases) to the server.
  /// Calls while one runs are merged into one more run after it.
  Future<void> sync() async {
    if (_running != null) {
      _again = true;
      return _running;
    }
    final run = _syncLoop();
    _running = run;
    try {
      await run;
    } finally {
      _running = null;
    }
  }

  Future<void> _syncLoop() async {
    do {
      _again = false;
      if (ref.read(mealAiServerProvider) == null) return;
      final last = state.value ?? const ProStatus.unknown();
      final next = await _fetch(last);
      if (!ref.mounted) return;
      state = AsyncData(next);
    } while (_again);
  }

  Future<ProStatus> _fetch(ProStatus last) async {
    final server = ref.read(mealAiServerProvider);
    if (server == null) return last;
    final List<String> transactions;
    try {
      transactions = {
        ..._pending,
        ...await ref.read(proStoreProvider).currentEntitlements(),
      }.take(maxTransactions).toList();
    } on Exception {
      return last.withFailure(const ProSyncOffline());
    }
    // Nothing goes to the server for someone who neither allowed the AI
    // features nor has a subscription: there is nothing to unlock or count.
    if (transactions.isEmpty &&
        !(ref.read(mealAiConsentProvider).value ?? false)) {
      return last;
    }
    try {
      final response = await server.post(
        server.config.proEndpoint,
        contentType: 'application/json',
        body: utf8.encode(jsonEncode({'transactions': transactions})),
        // The answer has no text.
        languageCode: 'en',
        timeout: timeout,
      );
      final json = decodeMealAiJson(response.bodyBytes);
      if (response.statusCode == 200 && json != null) {
        _pending.removeAll(transactions);
        return _statusOf(json) ?? last.withFailure(const ProSyncOffline());
      }
      if (readMealAiError(json).code == 'too_many_devices') {
        _pending.removeAll(transactions);
        return last.withFailure(const TooManyDevices());
      }
      return last.withFailure(const ProSyncOffline());
    } on MealAiConnectionFailure {
      return last.withFailure(const ProSyncOffline());
    }
  }

  static ProStatus? _statusOf(Map<String, Object?> json) {
    final pro = json['pro'];
    final expires = json['expires_at'];
    final freeLeft = json['free_left'];
    if (pro is! bool || freeLeft is! int) return null;
    return ProStatus(
      pro: pro,
      expiresAt: expires is String ? DateTime.tryParse(expires) : null,
      freeLeft: freeLeft,
    );
  }

  /// `free_left` of an AI answer: a number means no Pro and that many free
  /// actions left. `null` (Pro, or a product photo) changes nothing.
  void updateFreeLeft(int? freeLeft) {
    if (freeLeft == null) return;
    final last = state.value ?? const ProStatus.unknown();
    state = AsyncData(
      ProStatus(pro: false, freeLeft: freeLeft, failure: last.failure),
    );
  }
}

final proStatusProvider = AsyncNotifierProvider<ProStatusNotifier, ProStatus>(
  ProStatusNotifier.new,
);
