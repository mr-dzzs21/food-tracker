import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/theme/app_theme.dart';
import 'package:food_tracker/core/theme/dark_style.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/diary/today_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_app.dart';

// The dark style ("Glas & Foto", "Farbige Karten", "Abendhimmel") is stored
// in the settings and picks the dark colours of the app.

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  test('stored as its name; Abendhimmel until chosen', () async {
    useInMemoryPreferences();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(SharedPreferencesAsync()),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(darkStyleProvider.future), DarkStyle.sky);

    await container.read(darkStyleProvider.notifier).set(DarkStyle.glass);
    expect(container.read(darkStyleProvider).value, DarkStyle.glass);
    expect(await SharedPreferencesAsync().getString('dark_style'), 'glass');
  });

  testWidgets('the app uses the chosen style in the dark', (tester) async {
    await pumpFoodTrackerApp(
      tester,
      db: db,
      themeMode: ThemeMode.dark,
      stringPreferences: {'dark_style': 'colorful'},
    );
    final context = tester.element(find.byType(TodayPage));
    expect(context.appColors, AppColors.darkColorful);
  });
}
