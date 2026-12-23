import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Saves every screenshot from integration_test/app_screenshots_test.dart as
/// `screenshots/NAME.png` in the project folder.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final folder =
        Platform.environment['MEALTRACK_SCREENSHOTS'] ?? 'screenshots';
    final file = File('$folder/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  },
);
