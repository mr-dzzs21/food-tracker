import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'meal_recognition.dart';

// Taking or choosing the meal photo and making it ready to send.
//
// Privacy: photos carry metadata (EXIF), often with the place where they were
// taken (GPS). image_picker copies that metadata into its smaller copy – on
// iOS all of it, on Android a list that includes the GPS tags (checked in
// its source, see docs/KI-FOTO.md). So every photo is decoded and encoded
// again here, from the pixels only: nothing but the picture leaves the app.

/// Longest side of the photo that is sent, in pixels. Enough to recognise
/// food; small, so it is quick to upload and cheap for the AI.
const mealPhotoMaxEdge = 1024;

/// JPEG quality of the photo that is sent (0–100).
const mealPhotoQuality = 80;

/// Makes a picked photo ready to send: upright, at most [mealPhotoMaxEdge]
/// pixels on the long side, JPEG with quality [mealPhotoQuality] – and
/// without any metadata (no EXIF, no GPS, no XMP, no colour profile).
///
/// Returns `null` when [bytes] is no image this package can read. Runs for a
/// moment, so call it in a background isolate (`compute`).
Uint8List? prepareMealPhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  // The rotation of a phone photo is often only a tag in the metadata. That
  // tag goes, so turn the pixels themselves upright first.
  var photo = img.bakeOrientation(decoded);
  final longEdge = math.max(photo.width, photo.height);
  if (longEdge > mealPhotoMaxEdge) {
    final landscape = photo.width >= photo.height;
    photo = img.copyResize(
      photo,
      width: landscape ? mealPhotoMaxEdge : null,
      height: landscape ? null : mealPhotoMaxEdge,
      interpolation: img.Interpolation.average,
    );
  }

  // Only the pixels: the encoder writes nothing else when these are empty.
  photo
    ..exif = img.ExifData()
    ..iccProfile = null
    ..textData = null;
  return img.encodeJpg(photo, quality: mealPhotoQuality);
}

/// Where the photo comes from.
enum MealPhotoSource { camera, gallery }

/// Takes or chooses a meal photo. Behind a provider, so tests do not need
/// the phone's camera or photo library.
abstract class MealPhotoPicker {
  const MealPhotoPicker();

  /// The photo, already prepared with [prepareMealPhoto] – or `null` when
  /// the user cancelled.
  ///
  /// Throws [PhotoAccessDenied], [NoCameraAvailable] or [UnreadablePhoto].
  Future<Uint8List?> pick(MealPhotoSource source);
}

/// The real picker: the system camera or photo picker via image_picker.
class ImagePickerMealPhotoPicker extends MealPhotoPicker {
  ImagePickerMealPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pick(MealPhotoSource source) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: switch (source) {
          MealPhotoSource.camera => ImageSource.camera,
          MealPhotoSource.gallery => ImageSource.gallery,
        },
        // The phone makes the photo small and compresses it (fast, and it
        // turns HEIC into JPEG). prepareMealPhoto checks it again anyway.
        maxWidth: mealPhotoMaxEdge.toDouble(),
        maxHeight: mealPhotoMaxEdge.toDouble(),
        imageQuality: mealPhotoQuality,
        // No access to the whole photo library is needed (iOS asks for no
        // permission then): the app only gets the one chosen photo.
        requestFullMetadata: false,
      );
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'camera_access_denied' ||
        'camera_access_restricted' => const PhotoAccessDenied(camera: true),
        'photo_access_denied' ||
        'photo_access_restricted' => const PhotoAccessDenied(camera: false),
        'no_available_camera' => const NoCameraAvailable(),
        _ => const UnreadablePhoto(),
      };
    }
    if (file == null) return null; // cancelled

    final bytes = await file.readAsBytes();
    // image_picker leaves a copy in the app's temporary folder; the
    // prepared photo is all the app needs.
    await _deleteQuietly(file.path);
    final prepared = await compute(prepareMealPhoto, bytes);
    if (prepared == null) throw const UnreadablePhoto();
    return prepared;
  }

  static Future<void> _deleteQuietly(String path) async {
    if (path.isEmpty) return;
    try {
      await File(path).delete();
    } on FileSystemException {
      // Already gone or not ours to delete – the system cleans up later.
    }
  }
}

/// The picker the app uses. Tests override it with a fake.
final mealPhotoPickerProvider = Provider<MealPhotoPicker>(
  (ref) => ImagePickerMealPhotoPicker(),
);
