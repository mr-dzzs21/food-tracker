import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/features/photo/meal_photo.dart';
import 'package:food_tracker/features/photo/meal_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// A phone photo: 2000 × 1500 px, stored sideways with the orientation tag
/// "turn 90°" (6), with GPS position, camera model and a date in its EXIF –
/// and an extra XMP block that also names the place, like Apple writes it.
Uint8List phonePhoto() {
  final photo = img.Image(width: 2000, height: 1500);
  // Top left red, the rest grey: shows where "up" ends after turning.
  img.fill(photo, color: img.ColorRgb8(128, 128, 128));
  img.fillRect(
    photo,
    x1: 0,
    y1: 0,
    x2: 399,
    y2: 299,
    color: img.ColorRgb8(255, 0, 0),
  );
  photo.exif.imageIfd
    ..orientation = 6
    ..['Make'] = 'Apple'
    ..['Model'] = 'iPhone 15';
  photo.exif.gpsIfd
    ..gpsLatitudeRef = 'N'
    ..gpsLatitude = 50.9375
    ..gpsLongitudeRef = 'E'
    ..gpsLongitude = 6.9603;
  return _withXmp(img.encodeJpg(photo));
}

/// Inserts an XMP block (APP1 segment) right after the JPEG start marker.
Uint8List _withXmp(Uint8List jpeg) {
  final payload = utf8.encode(
    'http://ns.adobe.com/xap/1.0/\u0000'
    '<x:xmpmeta><exif:GPSLatitude>50,56.25N</exif:GPSLatitude></x:xmpmeta>',
  );
  final length = payload.length + 2;
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2), // FF D8
    0xFF, 0xE1, length >> 8, length & 0xFF, ...payload,
    ...jpeg.sublist(2),
  ]);
}

/// The marker bytes of all JPEG segments before the image data (APP0 =
/// 0xE0, APP1 = 0xE1 (EXIF, XMP), APP2 = 0xE2 (colour profile), COM = 0xFE).
List<int> segmentMarkers(Uint8List jpeg) {
  final markers = <int>[];
  var i = 2; // after FF D8
  while (i + 4 <= jpeg.length && jpeg[i] == 0xFF) {
    final marker = jpeg[i + 1];
    if (marker == 0xDA) break; // start of the image data
    markers.add(marker);
    i += 2 + (jpeg[i + 2] << 8 | jpeg[i + 3]);
  }
  return markers;
}

bool containsText(Uint8List bytes, String text) =>
    latin1.decode(bytes, allowInvalid: true).contains(text);

void main() {
  group('prepareMealPhoto', () {
    test('the test photo really carries position data (sanity check)', () {
      final source = phonePhoto();
      final decoded = img.decodeJpg(source)!;
      expect(decoded.exif.gpsIfd.gpsLatitude, closeTo(50.9375, 0.001));
      expect(segmentMarkers(source), contains(0xE1));
      expect(containsText(source, 'GPSLatitude'), isTrue);
      expect(containsText(source, 'iPhone 15'), isTrue);
    });

    test(
      'removes all metadata: no EXIF, no GPS, no XMP – only the picture',
      () {
        final prepared = prepareMealPhoto(phonePhoto())!;

        // Only the JFIF header (APP0) and the image tables are left.
        final markers = segmentMarkers(prepared);
        expect(markers.where((m) => m >= 0xE1 && m <= 0xEF), isEmpty);
        expect(markers, isNot(contains(0xFE))); // no comment
        expect(containsText(prepared, 'Exif'), isFalse);
        expect(containsText(prepared, 'GPS'), isFalse);
        expect(containsText(prepared, 'iPhone'), isFalse);
        expect(containsText(prepared, 'xmpmeta'), isFalse);

        final decoded = img.decodeJpg(prepared)!;
        expect(decoded.exif.isEmpty, isTrue);
        expect(decoded.iccProfile, isNull);
      },
    );

    test('turns the photo upright and makes the long side 1024 px', () {
      final decoded = img.decodeJpg(prepareMealPhoto(phonePhoto())!)!;

      // Stored 2000 × 1500 sideways → upright 1500 × 2000 → 768 × 1024.
      expect(decoded.width, 768);
      expect(decoded.height, 1024);
      // The red corner moved from top left to top right (turned 90°).
      final topRight = decoded.getPixel(decoded.width - 20, 20);
      final topLeft = decoded.getPixel(20, 20);
      expect(topRight.r, greaterThan(200));
      expect(topLeft.r, lessThan(160));
    });

    test('small photos keep their size; PNG becomes JPEG', () {
      final png = img.encodePng(img.Image(width: 300, height: 200));
      final prepared = prepareMealPhoto(png)!;

      expect(prepared.sublist(0, 2), [0xFF, 0xD8]); // a JPEG
      final decoded = img.decodeJpg(prepared)!;
      expect((decoded.width, decoded.height), (300, 200));
    });

    test('no image at all → null', () {
      expect(prepareMealPhoto(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });

  group('ImagePickerMealPhotoPicker', () {
    late _FakeImagePickerPlatform platform;

    setUp(() {
      platform = _FakeImagePickerPlatform();
      ImagePickerPlatform.instance = platform;
    });

    test('asks the phone for a small JPEG without full metadata, then removes '
        'the metadata itself', () async {
      platform.result = XFile.fromData(phonePhoto());

      final photo = await ImagePickerMealPhotoPicker().pick(
        MealPhotoSource.camera,
      );

      expect(platform.source, ImageSource.camera);
      expect(platform.options?.maxWidth, 1024);
      expect(platform.options?.maxHeight, 1024);
      expect(platform.options?.imageQuality, 80);
      expect(platform.options?.requestFullMetadata, isFalse);
      // Even though the "phone" sent the photo with GPS, none is left.
      expect(containsText(photo!, 'GPS'), isFalse);
      expect(img.decodeJpg(photo)!.exif.isEmpty, isTrue);
    });

    test(
      'the photo library is the gallery source; cancelling gives null',
      () async {
        platform.result = null;

        final photo = await ImagePickerMealPhotoPicker().pick(
          MealPhotoSource.gallery,
        );

        expect(platform.source, ImageSource.gallery);
        expect(photo, isNull);
      },
    );

    test('errors of the phone become friendly failures', () async {
      Future<MealPhotoFailure?> failureFor(String code) async {
        platform.error = PlatformException(code: code);
        try {
          await ImagePickerMealPhotoPicker().pick(MealPhotoSource.camera);
        } on MealPhotoFailure catch (failure) {
          return failure;
        }
        return null;
      }

      expect(
        await failureFor('camera_access_denied'),
        isA<PhotoAccessDenied>().having((f) => f.camera, 'camera', isTrue),
      );
      expect(
        await failureFor('photo_access_denied'),
        isA<PhotoAccessDenied>().having((f) => f.camera, 'camera', isFalse),
      );
      expect(await failureFor('no_available_camera'), isA<NoCameraAvailable>());
      expect(await failureFor('invalid_image'), isA<UnreadablePhoto>());
    });

    test('a file that is no image → UnreadablePhoto', () async {
      platform.result = XFile.fromData(Uint8List.fromList([0, 1, 2]));

      await expectLater(
        ImagePickerMealPhotoPicker().pick(MealPhotoSource.gallery),
        throwsA(isA<UnreadablePhoto>()),
      );
    });
  });
}

/// Stands in for the phone's camera and photo picker.
class _FakeImagePickerPlatform extends ImagePickerPlatform {
  XFile? result;
  PlatformException? error;
  ImageSource? source;
  ImagePickerOptions? options;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    this.source = source;
    this.options = options;
    final error = this.error;
    if (error != null) throw error;
    return result;
  }
}
