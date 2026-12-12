import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';

/// The picture of a food: the product photo from Open Food Facts, or the
/// picture of a simple food bundled with the app (made with an AI in one
/// look, see assets/food_pictures/README.md). Shown small in lists, big on
/// the product page and full screen with zoom (widgets/food_picture_view.dart).
sealed class FoodPicture {
  const FoodPicture();

  /// The picture of a food stored on the device, or `null` (own foods, the
  /// AI's estimates, basic foods).
  static FoodPicture? ofFood(Food food) {
    final url = food.imageUrl;
    if (url != null) return OffPicture(url);
    final key = food.externalId;
    if (key != null && food.source.isSimpleFood) return SimplePicture(key);
    return null;
  }
}

/// A photo of the product from Open Food Facts (CC BY-SA, by its
/// contributors). [url] is the small front photo the app stores; the other
/// sizes come from the same address: Open Food Facts keeps each photo as
/// 100, 200 and 400 px and in full size ("…/front_de.39.200.jpg").
class OffPicture extends FoodPicture {
  const OffPicture(this.url);

  final String url;

  static final _size = RegExp(r'\.(\d+|full)\.jpg$');

  String _sized(String size) =>
      _size.hasMatch(url) ? url.replaceFirst(_size, '.$size.jpg') : url;

  /// About 200 px: for the lists.
  String get thumbUrl => _sized('200');

  /// 400 px: shown first on the product page while [fullUrl] loads.
  String get mediumUrl => _sized('400');

  /// The photo as it was taken: for the product page and full screen.
  String get fullUrl => _sized('full');

  @override
  bool operator ==(Object other) => other is OffPicture && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// The bundled picture of a simple food ("Brötchen"), by its key in the
/// list. Not every simple food has one yet: [simplePictureKeysProvider]
/// knows which.
class SimplePicture extends FoodPicture {
  const SimplePicture(this.key);

  final String key;

  String get asset => '$simplePicturesFolder$key.jpg';

  @override
  bool operator ==(Object other) => other is SimplePicture && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Where the pictures of the simple foods lie, one `<key>.jpg` each.
const simplePicturesFolder = 'assets/food_pictures/';

/// The keys of the simple foods that have a bundled picture, read from the
/// app's asset list.
final simplePictureKeysProvider = FutureProvider<Set<String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return {
    for (final asset in manifest.listAssets())
      if (asset.startsWith(simplePicturesFolder) && asset.endsWith('.jpg'))
        asset.substring(simplePicturesFolder.length, asset.length - 4),
  };
});
