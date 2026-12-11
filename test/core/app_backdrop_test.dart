import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/widgets/app_backdrop.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/features/diary/today_page.dart';
import 'package:food_tracker/features/goals/goal_page.dart';
import 'package:food_tracker/router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

// Behind every page lies the backdrop of the design: the page colour, the
// blurred photo ("Glas & Foto") or the evening sky with stars. Pages are
// see-through on it, but never on each other.

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  Future<void> start(WidgetTester tester, {String? style}) =>
      pumpFoodTrackerApp(
        tester,
        db: db,
        themeMode: style == null ? ThemeMode.light : ThemeMode.dark,
        stringPreferences: {'dark_style': ?style},
      );

  Finder backdropOf(Type page) =>
      find.ancestor(of: find.byType(page), matching: find.byType(AppBackdrop));

  testWidgets('Abendhimmel: every page lies on the sky, also a pushed one', (
    tester,
  ) async {
    await start(tester, style: 'sky');
    expect(backdropOf(TodayPage), findsOneWidget);
    expect(find.byType(StarField), findsOneWidget);
    final context = tester.element(find.byType(TodayPage));
    expect(Theme.of(context).scaffoldBackgroundColor.a, 0);

    unawaited(
      ProviderScope.containerOf(tester.element(find.byType(FoodTrackerApp)))
          .read(routerProvider)
          .push(Routes.todayGoal),
    );
    await tester.pumpAndSettle();
    // The goal page has its own (opaque) backdrop on top of the tab bar's:
    // "Heute" does not shine through.
    expect(backdropOf(GoalPage), findsNWidgets(2));
  });

  group('the tab bar is frosted glass on a photo or sky only', () {
    Finder frosted() => find.descendant(
      of: find.byType(AppNavBar),
      matching: find.byType(BackdropFilter),
    );
    for (final (style, count) in [
      ('sky', 1),
      ('glass', 1),
      ('colorful', 0),
      (null, 0),
    ]) {
      testWidgets(style ?? 'light', (tester) async {
        await start(tester, style: style);
        expect(frosted(), findsNWidgets(count));
      });
    }
  });

  testWidgets('Glas & Foto: the blurred photo', (tester) async {
    await start(tester, style: 'glass');
    final photo = find.descendant(
      of: find.byType(AppBackdrop).first,
      matching: find.byType(Image),
    );
    expect(photo, findsOneWidget);
    expect(
      (tester.widget<Image>(photo).image as AssetImage).assetName,
      backdropPhotoAsset,
    );
    expect(find.byType(StarField), findsNothing);
  });

  testWidgets('light: the plain page colour, no photo, no stars', (
    tester,
  ) async {
    await start(tester);
    expect(backdropOf(TodayPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBackdrop),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(find.byType(StarField), findsNothing);
    final context = tester.element(find.byType(TodayPage));
    expect(
      Theme.of(context).scaffoldBackgroundColor,
      AppColors.light.background,
    );
  });

  group('StarField', () {
    Future<StarFieldState> pumpStars(
      WidgetTester tester, {
      required bool ambient,
      bool reduceMotion = false,
    }) async {
      await tester.pumpWidget(
        AmbientMotion(
          enabled: ambient,
          // Light: no sky (and no second star field) behind the page.
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduceMotion),
              child: const SizedBox.expand(child: StarField()),
            ),
          ),
        ),
      );
      return tester.state<StarFieldState>(find.byType(StarField));
    }

    testWidgets('twinkles', (tester) async {
      expect((await pumpStars(tester, ambient: true)).twinkling, isTrue);
      // Ends the endless animation before the test ends.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('still with reduced motion or without ambient motion', (
      tester,
    ) async {
      expect(
        (await pumpStars(tester, ambient: true, reduceMotion: true)).twinkling,
        isFalse,
      );
      expect((await pumpStars(tester, ambient: false)).twinkling, isFalse);
    });
  });
}
