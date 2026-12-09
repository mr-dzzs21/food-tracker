import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/products/food_source.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

/// The owner's iPhone test: the number pad of the amount field has no
/// "Fertig" key, and tapping elsewhere did nothing – the keyboard could not
/// be closed. Flutter leaves the field focused on a touch outside on iOS
/// and Android; the app closes it on a tap, but not on a scroll.
void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  bool fieldFocused(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

  Future<void> openFood(WidgetTester tester) async {
    final id = await db
        .into(db.foods)
        .insert(
          FoodsCompanion.insert(
            source: FoodSource.user,
            name: 'Haferflocken',
            kcal: const Value(370),
            createdAt: testNow,
          ),
        );
    await pumpFoodTrackerApp(tester, db: db);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
    unawaited(router.push(Routes.food(id)));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a tap outside the amount field closes the keyboard',
    (tester) async {
      await openFood(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(fieldFocused(tester), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.text('Haferflocken').first);
      await tester.pumpAndSettle();
      expect(fieldFocused(tester), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('scrolling the page keeps the keyboard open', (tester) async {
    await openFood(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(fieldFocused(tester), isTrue);

    await tester.drag(find.text('Haferflocken').first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(fieldFocused(tester), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
