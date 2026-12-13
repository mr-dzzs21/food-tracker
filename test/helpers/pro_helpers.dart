// `Override` (the type of provider overrides) lives in misc.dart in Riverpod 3.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:food_tracker/features/photo/meal_ai_server.dart';
import 'package:food_tracker/features/photo/meal_recognizer.dart';
import 'package:food_tracker/features/pro/pro_status.dart';
import 'package:food_tracker/features/pro/pro_store.dart';

import 'fake_pro_store.dart';

/// A Pro status the test sets itself: [initial] at the start, [afterSync]
/// after every `sync()` (when given), or anything via [set].
class FakeProStatus extends ProStatusNotifier {
  FakeProStatus([this.initial = const ProStatus(pro: false, freeLeft: 10)]);

  final ProStatus initial;
  ProStatus? afterSync;
  var syncs = 0;

  @override
  Future<ProStatus> build() async => initial;

  @override
  Future<void> sync() async {
    syncs++;
    final next = afterSync;
    if (next != null) state = AsyncData(next);
  }

  void set(ProStatus status) => state = AsyncData(status);
}

/// A build with the AI server (offline in tests), [store] and [status].
List<Override> proOverrides({
  required FakeProStore store,
  required FakeProStatus status,
}) => [
  mealAiModeProvider.overrideWithValue(MealAiMode.server),
  mealAiServerConfigProvider.overrideWithValue(
    MealAiServerConfig.from(url: 'https://meal-ai.example'),
  ),
  proStoreProvider.overrideWithValue(store),
  proStatusProvider.overrideWith(() => status),
];
