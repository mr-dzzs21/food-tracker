import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/data/settings_repository.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:food_tracker/features/products/product_photo_page.dart';
import 'package:food_tracker/features/products/product_photo_upload.dart';
import 'package:food_tracker/features/products/widgets/food_picture_view.dart';
import 'package:food_tracker/router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/off_fixtures.dart';
import '../../helpers/photo_helpers.dart';
import '../../helpers/pump_app.dart';

/// A product without photo at Open Food Facts ("Naturjoghurt").
const sparse = '4260426710013';
const frontUrl =
    'https://images.openfoodfacts.org/images/products/426/042/671/0013/front_de.1.200.jpg';

/// Answers with [outcome] (or throws [failure]) and remembers what was sent.
class FakeProductPhotoUploader extends ProductPhotoUploader {
  FakeProductPhotoUploader({this.outcome, this.failure});

  ProductPhotoOutcome? outcome;
  MealPhotoFailure? failure;
  final barcodes = <String>[];

  @override
  Future<ProductPhotoOutcome> upload(
    Uint8List jpeg, {
    required String barcode,
    required String languageCode,
  }) async {
    barcodes.add(barcode);
    final failure = this.failure;
    if (failure != null) throw failure;
    return outcome ?? const ProductPhotoAdded(frontUrl);
  }
}

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  http.Client client() => MockClient(
    (request) async => jsonResponse(fixtureText('sparse_product.json')),
  );

  Future<void> open(
    WidgetTester tester, {
    required ProductPhotoUploader uploader,
    bool consent = true,
    bool terms = true,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFoodTrackerApp(
      tester,
      db: db,
      client: client(),
      intPreferences: {
        if (consent) 'meal_ai_consent_version': mealAiConsentVersion,
      },
      boolPreferences: {if (terms) 'product_photo_terms_v1': true},
      extraOverrides: [
        productPhotoUploaderProvider.overrideWithValue(uploader),
        mealPhotoPickerProvider.overrideWithValue(FakeMealPhotoPicker()),
      ],
    );
    final router = ProviderScope.containerOf(
      tester.element(find.byType(FoodTrackerApp)),
    ).read(routerProvider);
    unawaited(router.push(Routes.product(sparse)));
    await tester.pumpAndSettle();
  }

  Future<void> tapPhotoTile(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Foto hinzufügen'));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('no photo yet: "Foto hinzufügen" → public note once → photo → '
      'checked and on the product page', (tester) async {
    final uploader = FakeProductPhotoUploader();
    await open(tester, uploader: uploader, terms: false);
    // A small square with a camera where the picture would be.
    expect(find.byTooltip('Foto hinzufügen'), findsOneWidget);
    expect(find.byType(FoodPictureTile), findsNothing);

    await tapPhotoTile(tester);
    expect(find.byType(ProductPhotoPage), findsOneWidget);
    expect(find.text('Dein Foto wird öffentlich'), findsOneWidget);
    await tapText(tester, 'Verstanden');

    expect(find.text('Vorderseite der Packung'), findsOneWidget);
    expect(find.text('Naturjoghurt'), findsOneWidget);
    await tapText(tester, 'Foto aufnehmen');
    expect(uploader.barcodes, [sparse]);
    expect(
      find.text('Danke! Dein Foto ist jetzt bei Open Food Facts.'),
      findsOneWidget,
    );
    final food = (await db.select(db.foods).get()).single;
    expect(food.imageUrl, frontUrl);

    await tapText(tester, 'Fertig');
    expect(find.byType(ProductPhotoPage), findsNothing);
    expect(find.byType(FoodPictureTile), findsOneWidget);
    expect(find.byTooltip('Foto hinzufügen'), findsNothing);
  });

  testWidgets('another product: says what the AI saw; only "Anderes Foto"', (
    tester,
  ) async {
    final uploader = FakeProductPhotoUploader(
      outcome: const ProductPhotoWrongProduct('More Protein Clear Whey'),
    );
    await open(tester, uploader: uploader);
    await tapPhotoTile(tester);
    await tapText(tester, 'Foto aufnehmen');

    expect(
      find.text(
        'Auf dem Foto ist „More Protein Clear Whey“ zu sehen, nicht '
        '„Naturjoghurt“. Bitte fotografiere genau dieses Produkt.',
      ),
      findsOneWidget,
    );
    expect(find.text('Anderes Foto'), findsOneWidget);
    expect(find.text('Nochmal versuchen'), findsNothing);
    expect((await db.select(db.foods).get()).single.imageUrl, isNull);

    // Another photo: back to the camera buttons.
    uploader.outcome = const ProductPhotoFace();
    await tapText(tester, 'Anderes Foto');
    await tapText(tester, 'Foto aufnehmen');
    expect(
      find.text(
        'Auf dem Foto ist eine Person zu sehen. Fotografiere bitte nur die '
        'Packung.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('offline: "Nochmal versuchen" sends the same photo again', (
    tester,
  ) async {
    final uploader = FakeProductPhotoUploader(failure: const MealAiOffline());
    await open(tester, uploader: uploader);
    await tapPhotoTile(tester);
    await tapText(tester, 'Foto aufnehmen');
    expect(find.text('Nochmal versuchen'), findsOneWidget);

    uploader.failure = null;
    await tapText(tester, 'Nochmal versuchen');
    expect(uploader.barcodes, [sparse, sparse]);
    expect(
      find.text('Danke! Dein Foto ist jetzt bei Open Food Facts.'),
      findsOneWidget,
    );
  });

  testWidgets('without the KI permission: the consent page comes first', (
    tester,
  ) async {
    final uploader = FakeProductPhotoUploader();
    await open(tester, uploader: uploader, consent: false);
    await tapPhotoTile(tester);
    expect(find.text('KI-Funktionen erlauben?'), findsOneWidget);
    expect(uploader.barcodes, isEmpty);
  });

  testWidgets('a build without AI offers no "Foto hinzufügen"', (tester) async {
    await open(tester, uploader: const NotConfiguredProductPhotoUploader());
    expect(find.byTooltip('Foto hinzufügen'), findsNothing);
  });

  group('parseProductPhotoResponse', () {
    List<int> json(Object value) => utf8.encode(jsonEncode(value));
    List<int> error(String code, [Map<String, Object?> extra = const {}]) =>
        json({
          'error': {'code': code, 'message': 'x', ...extra},
        });

    test('the outcomes', () {
      expect(
        (parseProductPhotoResponse(
          200,
          json({'image_url': frontUrl}),
        ) as ProductPhotoAdded).imageUrl,
        frontUrl,
      );
      expect(
        (parseProductPhotoResponse(
          200,
          json({'image_url': null}),
        ) as ProductPhotoAdded).imageUrl,
        isNull,
      );
      expect(
        (parseProductPhotoResponse(
          409,
          error('has_photo', {'image_url': frontUrl}),
        ) as ProductPhotoAlreadyThere).imageUrl,
        frontUrl,
      );
      expect(
        (parseProductPhotoResponse(
          422,
          error('wrong_product', {'seen': ' ESN Clear Whey '}),
        ) as ProductPhotoWrongProduct).seen,
        'ESN Clear Whey',
      );
      expect(
        parseProductPhotoResponse(422, error('not_package')),
        isA<ProductPhotoNoPackage>(),
      );
      expect(
        parseProductPhotoResponse(422, error('face')),
        isA<ProductPhotoFace>(),
      );
      expect(
        parseProductPhotoResponse(404, error('product_not_found')),
        isA<ProductPhotoUnknownProduct>(),
      );
    });

    test('problems are thrown like for KI-Foto', () {
      expect(
        () => parseProductPhotoResponse(502, error('upload_failed')),
        throwsA(isA<MealAiServerError>()),
      );
      expect(
        () =>
            parseProductPhotoResponse(429, error('daily_limit', {'limit': 5})),
        throwsA(isA<DailyPhotoLimitReached>()),
      );
      expect(
        () => parseProductPhotoResponse(503, error('unavailable')),
        throwsA(isA<MealAiServerError>()),
      );
      expect(
        () => parseProductPhotoResponse(200, utf8.encode('<html>')),
        throwsA(isA<MealAiServerError>()),
      );
    });
  });
}
