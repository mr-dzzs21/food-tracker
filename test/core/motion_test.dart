import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/motion.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/widgets/app_nav_bar.dart';
import 'package:food_tracker/core/widgets/entrance.dart';
import 'package:material_ui/material_ui.dart';

// The livelier motion of the app: a spring that overshoots a little, cards
// that glide in once per app start, the gently pulsing "+". Nothing of it
// with reduced motion.

void main() {
  test('the spring overshoots a little, then settles', () {
    final peak = [
      for (var t = 0.0; t <= 1; t += 0.01) appSpringCurve.transform(t),
    ].reduce((a, b) => a > b ? a : b);
    expect(peak, greaterThan(1.03));
    expect(peak, lessThan(1.15));
    expect(appSpringCurve.transform(1), 1);
  });

  group('Entrance', () {
    // One theme for all builds: a new (unequal) theme would animate itself.
    final theme = buildTheme(Brightness.light);
    Widget app(Widget child, {bool reduceMotion = false}) => ProviderScope(
      child: MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Scaffold(body: child),
        ),
      ),
    );

    testWidgets('cards glide in one after the other, only the first time', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const Column(
            children: [
              Entrance(index: 0, child: Text('A')),
              Entrance(index: 1, child: Text('B')),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      double opacity(String text) => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text(text),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      expect(opacity('A'), greaterThan(0));
      expect(opacity('A'), lessThan(1));
      // B starts a little later.
      expect(opacity('B'), lessThan(opacity('A')));
      await tester.pumpAndSettle();
      expect(opacity('A'), 1);

      // Built again (another day, back on the tab): no second entrance.
      await tester.pumpWidget(
        app(
          const Column(
            key: ValueKey('again'),
            children: [Entrance(index: 0, child: Text('A'))],
          ),
        ),
      );
      expect(
        find.ancestor(
          of: find.text('A'),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion: everything is there at once', (tester) async {
      await tester.pumpWidget(
        app(const Entrance(index: 3, child: Text('A')), reduceMotion: true),
      );
      expect(tester.hasRunningAnimations, isFalse);
      expect(
        find.ancestor(
          of: find.text('A'),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
    });
  });

  group('the "+" in the tab bar', () {
    Future<void> pumpBar(WidgetTester tester, {required bool ambient}) =>
        tester.pumpWidget(
          AmbientMotion(
            enabled: ambient,
            child: MaterialApp(
              theme: buildTheme(Brightness.light),
              home: Scaffold(
                bottomNavigationBar: AppNavBar(
                  destinations: const [
                    AppNavDestination(icon: Icons.home, label: 'Heute'),
                    AppNavDestination(icon: Icons.person, label: 'Profil'),
                  ],
                  selectedIndex: 0,
                  onSelected: (_) {},
                  addLabel: 'Hinzufügen',
                  onAdd: () {},
                ),
              ),
            ),
          ),
        );

    testWidgets('pulses gently', (tester) async {
      await pumpBar(tester, ambient: true);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('stands still without ambient motion', (tester) async {
      await pumpBar(tester, ambient: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
