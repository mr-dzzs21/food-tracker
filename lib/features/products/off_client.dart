import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException, TlsException;
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;

import '../../core/errors.dart';
import 'gtin.dart';
import 'off_product_mapper.dart';

/// Waits for [duration]. Tests pass a function that returns at once.
typedef Delay = Future<void> Function(Duration duration);

/// A small client for the Open Food Facts API.
///
/// - Product lookup by barcode: `world.openfoodfacts.org/api/v3.4/…`
/// - Text search: `search.openfoodfacts.org` (the only working full-text
///   search of OFF today).
///
/// Every problem is thrown as an [AppFailure], so the UI can show a friendly
/// message. Rules: .notes/research/off-api.md, R1, R2, R8–R11.
class OpenFoodFactsClient {
  OpenFoodFactsClient(
    this._http, {
    required this.userAgent,
    Clock? clock,
    Delay? delay,
    Random? random,
  }) : _clock = clock ?? const Clock(),
       _delay = delay ?? Future<void>.delayed,
       _random = random ?? Random();

  /// API version for product lookups. v3.5 and later use a new nutrition
  /// format that OFF still calls "under development"; v3.4 is the newest
  /// version with the simple `nutriments` object. Change it only together
  /// with off_product_mapper.dart.
  static const productApiVersion = 'v3.4';

  /// The fields we ask for. Without this list a response can be 150 KB;
  /// with it, 2–4 KB.
  static const productFields =
      'code,product_name,product_name_de,product_name_en,generic_name,'
      'generic_name_de,abbreviated_product_name,brands,quantity,'
      'product_quantity,product_quantity_unit,serving_size,serving_quantity,'
      'serving_quantity_unit,nutrition_data_per,image_front_small_url,'
      'image_front_thumb_url,nutriments,nutrient_levels,nova_group,'
      'categories_tags,lang,completeness,'
      'states_tags,product_type';

  /// `nutriments` holds the kcal of most hits (in 2026-11 the search
  /// service briefly sent none; it does again since 2026-12).
  /// `nutriscore_data` stays as a second source of the energy. The names in
  /// German and English are asked for separately: `product_name` is the
  /// name in the product's main language, for example Bulgarian for a Lidl
  /// product that also has a German name. The Nutri-Score grade itself is
  /// not asked for: the app does not show it (protected trademark, owner
  /// decision 2026-12-15).
  static const searchFields =
      'code,product_name,product_name_de,product_name_en,brands,quantity,'
      'image_front_small_url,nutriscore_data,nutriments,'
      'completeness';

  /// Text searches only find products sold in Germany (owner decision: the
  /// list was full of foreign brands). Barcode lookups stay worldwide – the
  /// user holds the product in their hand. The field is `countries` (the
  /// search service rejects `countries_tags`).
  static const searchCountryFilter = 'countries:"en:germany"';

  static const productHost = 'world.openfoodfacts.org';
  static const searchHost = 'search.openfoodfacts.org';

  /// Our own choice; OFF names no timeout.
  static const requestTimeout = Duration(seconds: 10);

  /// After "too many requests" (429) or "unavailable" (503) we leave that
  /// OFF server alone for a minute, as their rules ask. Each server (search,
  /// products) gets its own pause: an overloaded search service must not
  /// block barcode lookups.
  static const coolDown = Duration(seconds: 60);

  /// OFF allows only about 10 searches per minute, so searches are spaced
  /// out a little.
  static const minSearchInterval = Duration(seconds: 2);

  /// When the first page of a search has fewer products than this (and no
  /// further pages), one broader search follows ([broadSearchQuery]): typos
  /// ("nutela") and longer names ("Börekstange…") still find something.
  static const fallbackBelow = 5;

  final http.Client _http;

  /// Tells OFF which app is asking, for example
  /// `FoodTracker/0.1.0 (https://github.com/mr-dzzs21/food-tracker)`.
  final String userAgent;
  final Clock _clock;
  final Delay _delay;
  final Random _random;

  /// The pause of each host (see [coolDown]): until when, and why.
  final _coolDowns = <String, ({DateTime until, AppFailure reason})>{};
  DateTime? _lastSearchAt;

  /// Looks up one product by [barcode].
  ///
  /// The barcode is checked first ([InvalidBarcode] without any request);
  /// with [trusted] (a code from Open Food Facts itself, see
  /// [trustedLookupCode]) it is only normalised. [languageCode] decides
  /// which product name is picked. With [retry], a temporary problem
  /// (timeout, no network, server error) is tried once more after 1–2
  /// seconds.
  ///
  /// Throws [ProductNotFound], [NotFood], [Offline], [RequestTimeout],
  /// [RateLimited] or [ServerUnavailable].
  Future<OffProduct> lookup(
    String barcode, {
    String languageCode = 'de',
    bool retry = true,
    bool trusted = false,
  }) async {
    final code = trusted ? trustedLookupCode(barcode) : lookupCodeFor(barcode);
    if (code == null) throw InvalidBarcode(barcode);

    final uri = Uri.https(
      productHost,
      '/api/$productApiVersion/product/$code',
      {'lc': languageCode, 'fields': productFields},
    );
    final response = await _getJson(uri, retry: retry);
    final body = response.body;

    final result = body['result'];
    final resultId = result is Map<String, Object?> ? result['id'] : null;
    if (resultId == 'product_found_with_a_different_product_type') {
      throw NotFood(code);
    }
    final product = body['product'];
    if (response.statusCode == 404 ||
        body['status'] == 'failure' ||
        product is! Map<String, Object?>) {
      throw ProductNotFound(code);
    }

    final parsed = parseOffProduct(
      product,
      languageCode: languageCode,
      requestedCode: code,
    );
    final type = parsed.productType;
    if (type != null && type != 'food') throw NotFood(code);
    return parsed;
  }

  /// Searches products by text. Call it on submit or after the user stopped
  /// typing for a moment, never for every key press (OFF rules); searches
  /// are spaced out by [minSearchInterval].
  ///
  /// [page] starts at 1. An empty [query] gives an empty result without a
  /// request. Only products sold in Germany are found
  /// ([searchCountryFilter]).
  ///
  /// When page 1 has fewer than [fallbackBelow] products and no more pages,
  /// one broader search runs ([broadSearchQuery], spaced out and cancelled
  /// like any search) and its new products follow the normal ones
  /// ([mergeSearchPages]). Later pages never do this. A failed broader
  /// search is ignored: the normal results are shown.
  ///
  /// When [cancel] completes (nobody needs the results any more, for example
  /// because the user typed on), a search still waiting for its turn is not
  /// sent and a running request is aborted; both throw [SearchCancelled].
  Future<OffSearchPage> search(
    String query, {
    int page = 1,
    int pageSize = 20,
    String languageCode = 'de',
    Future<void>? cancel,
  }) async {
    // Quotes and colons mean something in the search syntax ("field:value")
    // and would break the country filter, so they become spaces.
    final words = query
        .replaceAll(RegExp('[":]'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (words.isEmpty) return OffSearchPage.empty;

    var cancelled = false;
    if (cancel != null) unawaited(cancel.then((_) => cancelled = true));
    Future<OffSearchPage> send(String terms, {required bool retry}) =>
        _searchOnce(
          terms,
          page: page,
          pageSize: pageSize,
          languageCode: languageCode,
          retry: retry,
          cancel: cancel,
          isCancelled: () => cancelled,
        );

    final normal = await send(words, retry: true);
    if (page != 1 ||
        normal.hasMore ||
        normal.products.length >= fallbackBelow) {
      return normal;
    }
    final broad = broadSearchQuery(words);
    if (broad == null) return normal;
    try {
      // No retry: the normal results are there already.
      return mergeSearchPages(normal, await send(broad, retry: false));
    } on AppFailure {
      return normal;
    }
  }

  /// One search request for [terms] (Lucene syntax of the search service),
  /// combined with the country filter.
  Future<OffSearchPage> _searchOnce(
    String terms, {
    required int page,
    required int pageSize,
    required String languageCode,
    required bool retry,
    required Future<void>? cancel,
    required bool Function() isCancelled,
  }) async {
    await _waitForSearchSlot();
    // Waiting for the slot can take two seconds – the user may have typed on.
    if (isCancelled()) throw const SearchCancelled();
    _lastSearchAt = _clock.now();
    final uri = Uri.https(searchHost, '/search', {
      // Words and filter are combined with AND.
      'q': '$terms $searchCountryFilter',
      // Names in the UI language are preferred.
      'langs': languageCode == 'en' ? 'en,de' : 'de,en',
      'page_size': '$pageSize',
      'page': '$page',
      'fields': searchFields,
    });
    final response = await _getJson(
      uri,
      retry: retry,
      cancel: cancel,
      isCancelled: isCancelled,
    );
    if (response.statusCode != 200) throw const ServerUnavailable();
    return parseOffSearchPage(response.body, languageCode: languageCode);
  }

  /// Sends a GET request and returns the JSON object, trying once more after
  /// a temporary problem when [retry] is true (not when [isCancelled] says
  /// the result is no longer needed).
  Future<_JsonResponse> _getJson(
    Uri uri, {
    required bool retry,
    Future<void>? cancel,
    bool Function()? isCancelled,
  }) async {
    _throwIfCoolingDown(uri.host);
    try {
      return await _send(uri, cancel);
    } on _TemporaryFailure catch (first) {
      if (!retry) throw first.failure;
      // Wait 1–2 s. The random part ("jitter") keeps many phones from
      // retrying at exactly the same moment.
      await _delay(Duration(milliseconds: 1000 + _random.nextInt(1001)));
      if (isCancelled?.call() ?? false) throw const SearchCancelled();
      try {
        return await _send(uri, cancel);
      } on _TemporaryFailure catch (second) {
        throw second.failure;
      }
    }
  }

  /// One request; [cancel] aborts it. Throws [_TemporaryFailure] for
  /// problems worth one more try, and an [AppFailure] for everything else.
  Future<_JsonResponse> _send(Uri uri, [Future<void>? cancel]) async {
    final http.Response response;
    try {
      final request = http.AbortableRequest('GET', uri, abortTrigger: cancel)
        ..headers.addAll({
          'User-Agent': userAgent,
          'Accept': 'application/json',
        });
      response = await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(requestTimeout);
    } on http.RequestAbortedException {
      // Must come before ClientException (its parent class): not "offline".
      throw const SearchCancelled();
    } on TimeoutException {
      throw const _TemporaryFailure(RequestTimeout());
    } on SocketException {
      throw const _TemporaryFailure(Offline());
    } on TlsException {
      // No secure connection (for example HandshakeException behind a Wi-Fi
      // login page): for the user that is "no internet", like above.
      throw const _TemporaryFailure(Offline());
    } on http.ClientException {
      throw const _TemporaryFailure(Offline());
    }

    final status = response.statusCode;
    final isJson = (response.headers['content-type'] ?? '').contains('json');
    if (status == 429) {
      _startCoolDown(uri.host, const RateLimited());
    }
    if (status == 503) {
      // Often an HTML page "temporarily unavailable" (maintenance/overload).
      _startCoolDown(uri.host, ServerUnavailable(maintenance: !isJson));
    }
    if (!isJson) {
      // An HTML page instead of data: maintenance, overload or a Wi-Fi
      // login page.
      const failure = ServerUnavailable(maintenance: true);
      throw status >= 500 ? const _TemporaryFailure(failure) : failure;
    }
    if (status >= 500) throw const _TemporaryFailure(ServerUnavailable());

    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ServerUnavailable();
    }
    // 404 is a normal answer of the product API ("not found").
    if (body is! Map<String, Object?> || (status != 200 && status != 404)) {
      throw const ServerUnavailable();
    }
    return (statusCode: status, body: body);
  }

  /// Blocks all requests to [host] for [coolDown] and throws [reason].
  ///
  /// No retry here on purpose: a retry 1–2 s later would break the
  /// "leave OFF alone for a minute" rule.
  Never _startCoolDown(String host, AppFailure reason) {
    _coolDowns[host] = (until: _clock.now().add(coolDown), reason: reason);
    throw reason;
  }

  void _throwIfCoolingDown(String host) {
    final coolDown = _coolDowns[host];
    if (coolDown != null && _clock.now().isBefore(coolDown.until)) {
      throw coolDown.reason;
    }
  }

  /// Waits until [minSearchInterval] has passed since the last search that
  /// was sent.
  Future<void> _waitForSearchSlot() async {
    final last = _lastSearchAt;
    if (last != null) {
      final waited = _clock.now().difference(last);
      if (waited < minSearchInterval) await _delay(minSearchInterval - waited);
    }
  }
}

/// The broader search for [text] (Lucene syntax of the search service), or
/// `null` when it would not be broader.
///
/// Every word of at least 4 letters may have small typos (`~`: "nutela"
/// finds "Nutella"; the service picks the distance from the word length,
/// `börek~` and `börek~1` found the same products) or go on (`*`:
/// "börekstange" also finds "Börekstangen"): `(börekstange~ OR
/// börekstange*)`. Shorter words stay as they are. Words are split at everything that is not a
/// letter or digit ("Coca-Cola" → `coca`, `cola`) and lower-cased, so no
/// character of the user can break the syntax. `null` when no word has 4
/// letters.
String? broadSearchQuery(String text) {
  final words = [
    for (final match in _wordPattern.allMatches(text.toLowerCase())) match[0]!,
  ];
  bool isLong(String word) => _letterPattern.allMatches(word).length >= 4;
  if (!words.any(isLong)) return null;
  return [for (final word in words) isLong(word) ? '($word~ OR $word*)' : word]
      .join(' ');
}

final _wordPattern = RegExp(r'[\p{L}\p{N}]+', unicode: true);
final _letterPattern = RegExp(r'\p{L}', unicode: true);

/// [first] followed by the products of [extra] it does not have yet (same
/// barcode). Page and page count stay those of [first]: the broader search
/// only adds to its first page, "Mehr laden" stays a normal search.
OffSearchPage mergeSearchPages(OffSearchPage first, OffSearchPage extra) {
  final barcodes = {for (final product in first.products) product.barcode};
  final added = [
    for (final product in extra.products)
      if (barcodes.add(product.barcode)) product,
  ];
  return OffSearchPage(
    products: [...first.products, ...added],
    count: first.count + added.length,
    page: first.page,
    pageCount: first.pageCount,
  );
}

/// Thrown by [OpenFoodFactsClient.search] when its `cancel` future completed
/// before the answer arrived. Not an [AppFailure]: nobody shows it, the
/// screen already asks for another search.
class SearchCancelled implements Exception {
  const SearchCancelled();
}

typedef _JsonResponse = ({int statusCode, Map<String, Object?> body});

/// A problem that may go away by itself (timeout, no network, server error).
class _TemporaryFailure implements Exception {
  const _TemporaryFailure(this.failure);
  final AppFailure failure;
}
