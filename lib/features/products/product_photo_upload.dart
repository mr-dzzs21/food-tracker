import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_repository.dart';
import '../photo/meal_ai_server.dart';
import '../photo/meal_recognition.dart';
import '../photo/meal_recognizer.dart';
import '../photo/server_meal_recognizer.dart';

/// What came of a photo for "Foto hinzufügen" (a product without photo):
/// the server lets the AI check that it shows exactly this product and only
/// then puts it on Open Food Facts (docs/KI-FOTO.md, "Foto hinzufügen").
/// Problems on the way (offline, daily limit, …) are thrown as
/// [MealPhotoFailure]s instead, like for KI-Foto.
@immutable
sealed class ProductPhotoOutcome {
  const ProductPhotoOutcome();
}

/// The photo is on Open Food Facts. [imageUrl]: the small front photo, or
/// `null` when Open Food Facts does not deliver it yet.
class ProductPhotoAdded extends ProductPhotoOutcome {
  const ProductPhotoAdded(this.imageUrl);

  final String? imageUrl;
}

/// Someone was quicker: the product has a front photo by now.
class ProductPhotoAlreadyThere extends ProductPhotoOutcome {
  const ProductPhotoAlreadyThere(this.imageUrl);

  final String? imageUrl;
}

/// The photo shows another product; [seen] is what the AI read on it
/// (empty when it said nothing).
class ProductPhotoWrongProduct extends ProductPhotoOutcome {
  const ProductPhotoWrongProduct(this.seen);

  final String seen;
}

/// No readable front of a package on the photo.
class ProductPhotoNoPackage extends ProductPhotoOutcome {
  const ProductPhotoNoPackage();
}

/// A face is visible: never uploaded.
class ProductPhotoFace extends ProductPhotoOutcome {
  const ProductPhotoFace();
}

/// Open Food Facts does not know the barcode.
class ProductPhotoUnknownProduct extends ProductPhotoOutcome {
  const ProductPhotoUnknownProduct();
}

/// Sends product photos: the same seam as the label reader, with the same
/// server, test AI and failures.
abstract class ProductPhotoUploader {
  const ProductPhotoUploader();

  /// False when this build has no AI: no "Foto hinzufügen".
  bool get isAvailable => true;

  /// The test AI: nothing is uploaded; the screens say so.
  bool get isDemo => false;

  /// Checks and uploads [jpeg] (prepared like a meal photo) for the product
  /// with [barcode]. Throws a [MealPhotoFailure].
  Future<ProductPhotoOutcome> upload(
    Uint8List jpeg, {
    required String barcode,
    required String languageCode,
  });
}

/// A build without AI. Never sends anything.
class NotConfiguredProductPhotoUploader extends ProductPhotoUploader {
  const NotConfiguredProductPhotoUploader();

  @override
  bool get isAvailable => false;

  @override
  Future<ProductPhotoOutcome> upload(
    Uint8List jpeg, {
    required String barcode,
    required String languageCode,
  }) => Future.error(const MealAiNotConfigured());
}

/// The test AI: ignores the photo, uploads nothing and says "accepted".
class DemoProductPhotoUploader extends ProductPhotoUploader {
  const DemoProductPhotoUploader({
    this.delay = const Duration(milliseconds: 1500),
  });

  final Duration delay;

  @override
  bool get isDemo => true;

  @override
  Future<ProductPhotoOutcome> upload(
    Uint8List jpeg, {
    required String barcode,
    required String languageCode,
  }) async {
    await Future<void>.delayed(delay);
    return const ProductPhotoAdded(null);
  }
}

/// The real one: POST /v1/product-photo on the app's server.
class ServerProductPhotoUploader extends ProductPhotoUploader {
  ServerProductPhotoUploader(this.server, {this.timeout = totalTimeout});

  /// The AI's check plus the upload to Open Food Facts (each up to 15 s on
  /// the server): more than a meal photo.
  static const totalTimeout = Duration(seconds: 60);

  final MealAiServer server;
  final Duration timeout;

  @override
  Future<ProductPhotoOutcome> upload(
    Uint8List jpeg, {
    required String barcode,
    required String languageCode,
  }) async {
    try {
      final response = await server.post(
        server.config.productPhotoEndpoint,
        contentType: 'image/jpeg',
        body: jpeg,
        languageCode: languageCode,
        timeout: timeout,
        headers: {'X-Barcode': barcode},
      );
      return parseProductPhotoResponse(response.statusCode, response.bodyBytes);
    } on MealAiConnectionFailure catch (failure) {
      throw failure.timedOut ? const MealAiTimeout() : const MealAiOffline();
    }
  }
}

/// The outcome of a server answer, or the matching [MealPhotoFailure]
/// (thrown).
ProductPhotoOutcome parseProductPhotoResponse(int status, List<int> body) {
  final json = decodeMealAiJson(body);
  String? url(Object? value) =>
      value is String && value.startsWith('https://') ? value : null;
  if (status == 200) {
    if (json == null) throw const MealAiServerError();
    return ProductPhotoAdded(url(json['image_url']));
  }
  final (:code, :limit, reason: _) = readMealAiError(json);
  final error = json?['error'];
  final details = error is Map<String, Object?>
      ? error
      : const <String, Object?>{};
  return switch (code) {
    'has_photo' => ProductPhotoAlreadyThere(url(details['image_url'])),
    'wrong_product' => ProductPhotoWrongProduct(
      details['seen'] is String ? (details['seen'] as String).trim() : '',
    ),
    'not_package' || 'refused' => const ProductPhotoNoPackage(),
    'face' => const ProductPhotoFace(),
    'product_not_found' => const ProductPhotoUnknownProduct(),
    'upload_failed' => throw const MealAiServerError(),
    _ => throw mealPhotoFailureForError(status, code, limit: limit),
  };
}

/// The uploader the app uses; tests override it with a fake. Follows the
/// build's AI like the label reader.
final productPhotoUploaderProvider = Provider<ProductPhotoUploader>(
  (ref) => switch (ref.watch(mealAiModeProvider)) {
    MealAiMode.off => const NotConfiguredProductPhotoUploader(),
    MealAiMode.demo => const DemoProductPhotoUploader(),
    MealAiMode.server => switch (ref.watch(mealAiServerProvider)) {
      null => const NotConfiguredProductPhotoUploader(),
      final server => ServerProductPhotoUploader(server),
    },
  },
);

/// Whether the user read that a product photo becomes public at Open Food
/// Facts (shown before the first one). Stored on the device.
class ProductPhotoTerms extends AsyncNotifier<bool> {
  static const _key = 'product_photo_terms_v1';

  @override
  Future<bool> build() async =>
      await ref.read(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> accept() async {
    state = const AsyncData(true);
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}

final productPhotoTermsProvider =
    AsyncNotifierProvider<ProductPhotoTerms, bool>(ProductPhotoTerms.new);
