import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../products/nutrients.dart';
import 'meal_ai_server.dart';
import 'meal_recognition.dart';
import 'meal_recognizer.dart';
import 'server_meal_recognizer.dart';

/// What the AI read from the nutrition table of a package ("Foto vom
/// Etikett"). The values are as printed, per 100 g (100 ml for drinks);
/// what was not readable is `null`, never 0.
@immutable
class LabelReading {
  const LabelReading({
    this.name = '',
    this.brand = '',
    this.isLiquid = false,
    required this.per100,
    this.portionGrams,
    this.portionName = '',
    this.remainingToday,
  });

  /// Empty when the photo shows no name.
  final String name;
  final String brand;
  final bool isLiquid;

  /// Always with kcal.
  final Nutrients per100;

  /// A portion printed on the package, or `null`.
  final double? portionGrams;
  final String portionName;

  /// Photos left today (label and meal photos count together), if known.
  final int? remainingToday;
}

/// Reads nutrition tables: the same seam as [MealRecognizer], with the same
/// server, test AI and failures ([MealPhotoFailure]).
abstract class LabelReader {
  const LabelReader();

  /// False when this build has no AI: no "Foto vom Etikett" tile.
  bool get isAvailable => true;

  /// The test AI: the screens say "Test-KI".
  bool get isDemo => false;

  /// The table on [jpeg] (prepared like a meal photo). Throws a
  /// [MealPhotoFailure]; [NoFoodOnPhoto] means "no table on the photo".
  Future<LabelReading> read(Uint8List jpeg, {required String languageCode});
}

/// A build without AI. Never sends anything.
class NotConfiguredLabelReader extends LabelReader {
  const NotConfiguredLabelReader();

  @override
  bool get isAvailable => false;

  @override
  Future<LabelReading> read(Uint8List jpeg, {required String languageCode}) =>
      Future.error(const MealAiNotConfigured());
}

/// The test AI: ignores the photo and always "reads" the same cereal bar
/// (no fibre printed, so that field stays empty).
class DemoLabelReader extends LabelReader {
  const DemoLabelReader({this.delay = const Duration(milliseconds: 1500)});

  final Duration delay;

  @override
  bool get isDemo => true;

  @override
  Future<LabelReading> read(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    await Future<void>.delayed(delay);
    final english = languageCode == 'en';
    return LabelReading(
      name: english ? 'Chocolate oat bar' : 'Schoko-Hafer-Riegel',
      brand: english ? 'Example brand' : 'Beispielmarke',
      per100: const Nutrients(
        kcal: 432,
        fat: 17,
        saturatedFat: 6.8,
        carbs: 58,
        sugars: 27,
        protein: 7.9,
        salt: 0.43,
      ),
      portionGrams: 25,
      portionName: english ? '1 bar' : '1 Riegel',
    );
  }
}

/// The real one: sends the photo to the app's server (POST
/// /v1/label-reading, docs/KI-FOTO.md "Foto vom Etikett").
class ServerLabelReader extends LabelReader {
  ServerLabelReader(this.server, {this.timeout = totalTimeout});

  /// Like KI-Foto: the whole request, from sending to the last byte.
  static const totalTimeout = ServerMealRecognizer.totalTimeout;

  final MealAiServer server;
  final Duration timeout;

  @override
  Future<LabelReading> read(
    Uint8List jpeg, {
    required String languageCode,
  }) async {
    try {
      final response = await server.post(
        server.config.labelEndpoint,
        contentType: 'image/jpeg',
        body: jpeg,
        languageCode: languageCode,
        timeout: timeout,
      );
      return parseLabelResponse(response.statusCode, response.bodyBytes);
    } on MealAiConnectionFailure catch (failure) {
      throw failure.timedOut ? const MealAiTimeout() : const MealAiOffline();
    }
  }
}

/// The reading in a server answer, or the matching [MealPhotoFailure]
/// (thrown, like for KI-Foto).
LabelReading parseLabelResponse(int status, List<int> body) {
  final json = decodeMealAiJson(body);
  if (status != 200) {
    final (:code, :limit, reason: _) = readMealAiError(json);
    throw mealPhotoFailureForError(status, code, limit: limit);
  }
  final label = json?['label'];
  if (label is! Map<String, Object?>) throw const MealAiServerError();
  final per100 = label['per_100'];
  if (per100 is! Map<String, Object?>) throw const MealAiServerError();
  double? value(String key) {
    final number = readMealAiNumber(per100[key]);
    return number == null || number < 0 ? null : number;
  }

  final kcal = value('kcal');
  // Without energy nothing can be counted: the same as "no table".
  if (kcal == null) throw const NoFoodOnPhoto();
  String text(Object? value) => value is String ? value.trim() : '';
  final portion = readMealAiNumber(label['portion_grams']);
  final hasPortion = portion != null && portion > 0;
  final remaining = json?['remaining_today'];
  return LabelReading(
    name: text(label['name']),
    brand: text(label['brand']),
    isLiquid: label['is_liquid'] == true,
    per100: Nutrients(
      kcal: kcal,
      fat: value('fat'),
      saturatedFat: value('saturated_fat'),
      carbs: value('carbs'),
      sugars: value('sugar'),
      fibre: value('fibre'),
      protein: value('protein'),
      salt: value('salt'),
    ),
    portionGrams: hasPortion ? portion : null,
    portionName: hasPortion ? text(label['portion_name']) : '',
    remainingToday: remaining is num && remaining >= 0
        ? remaining.toInt()
        : null,
  );
}

/// The reader the app uses; tests override it with a fake. Follows the
/// build's AI like [mealRecognizerProvider].
final labelReaderProvider = Provider<LabelReader>(
  (ref) => switch (ref.watch(mealAiModeProvider)) {
    MealAiMode.off => const NotConfiguredLabelReader(),
    MealAiMode.demo => const DemoLabelReader(),
    MealAiMode.server => switch (ref.watch(mealAiServerProvider)) {
      null => const NotConfiguredLabelReader(),
      final server => ServerLabelReader(server),
    },
  },
);
