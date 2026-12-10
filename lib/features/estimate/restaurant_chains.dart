import '../products/search_text.dart';

// Restaurant and fast-food chains in Germany. No list of the app has their
// products (the BLS and the USDA list have kinds of food, Open Food Facts has
// packages with a barcode), but the AI estimate knows many of them ("Mit KI
// schätzen", server/src/claude.ts). When a search names a chain, the search
// shows that button first instead of at the very end.

/// Display name → the words people type for it, in [foldSearchText] form
/// (lower case, no umlauts or accents). A word with a space must appear as
/// these words one after the other; "'", "&" and "." are ignored.
const _chains = <String, List<String>>{
  "McDonald's": [
    'mcdonalds',
    'mcdonald',
    'mc donalds',
    'mc donald',
    'mces',
    'maces',
    'meces',
    'macces',
    'mecces',
    'mcd',
    'mc',
  ],
  'Burger King': ['burger king', 'burgerking', 'bk'],
  'KFC': ['kfc', 'kentucky fried chicken'],
  'Subway': ['subway'],
  'Starbucks': ['starbucks'],
  'Nordsee': ['nordsee'],
  "Domino's": ['dominos', 'domino'],
  'Pizza Hut': ['pizza hut', 'pizzahut'],
  'Five Guys': ['five guys', 'fiveguys'],
  'Vapiano': ['vapiano'],
  "L'Osteria": ['losteria', 'l osteria'],
  'dean&david': ['dean david', 'deandavid'],
  'Backwerk': ['backwerk'],
  'Ditsch': ['ditsch'],
  'Le Crobag': ['le crobag', 'crobag'],
  'Kamps': ['kamps'],
  'Hans im Glück': ['hans im gluck'],
  'Peter Pane': ['peter pane'],
  'Burgerme': ['burgerme', 'burger me'],
  'Taco Bell': ['taco bell', 'tacobell'],
  'Popeyes': ['popeyes', 'popeye'],
  "Wendy's": ['wendys'],
  "Dunkin'": ['dunkin', 'dunkin donuts'],
  'Tim Hortons': ['tim hortons'],
  'Coffee Fellows': ['coffee fellows'],
  'Espresso House': ['espresso house'],
  'Block House': ['block house', 'blockhouse'],
  'IKEA': ['ikea'],
};

/// The chain a search names ("hamburger mcdonald's" → "McDonald's"), or
/// `null`. Whole words only: "mc" finds McDonald's, "mcflurry" does not
/// (that is a product name the AI knows anyway).
String? restaurantChainIn(String query) {
  final words = foldSearchText(query)
      .replaceAll(RegExp(r"['’`.&]"), '')
      .split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return null;
  for (final MapEntry(key: name, value: spellings) in _chains.entries) {
    for (final spelling in spellings) {
      final parts = spelling.split(' ');
      for (var start = 0; start + parts.length <= words.length; start++) {
        var matches = true;
        for (var i = 0; i < parts.length && matches; i++) {
          matches = words[start + i] == parts[i];
        }
        if (matches) return name;
      }
    }
  }
  return null;
}
