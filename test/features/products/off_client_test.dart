import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/core/errors.dart';
import 'package:food_tracker/features/products/off_client.dart';
import 'package:food_tracker/features/products/off_product_mapper.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../helpers/off_fixtures.dart';

const userAgent =
    'FoodTracker/0.1.0-test (https://github.com/mr-dzzs21/food-tracker)';

/// A client with a fake HTTP layer, a clock we can move forward, and
/// recorded (instant) waits.
class Harness {
  Harness(Future<http.Response> Function(http.Request request) handler) {
    client = OpenFoodFactsClient(
      MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
      userAgent: userAgent,
      clock: Clock(() => now),
      delay: (duration) async => delays.add(duration),
    );
  }

  late final OpenFoodFactsClient client;
  final requests = <http.Request>[];
  final delays = <Duration>[];
  DateTime now = DateTime(2026, 11, 14, 12);
}

Matcher throwsFailure<T extends AppFailure>() => throwsA(isA<T>());

http.Response htmlResponse(int status) => http.Response(
  '<html><body>Page temporarily unavailable</body></html>',
  status,
  headers: {'content-type': 'text/html; charset=utf-8'},
);

void main() {
  group('lookup', () {
    test('success: v3.4 URL, fields list, User-Agent', () async {
      final h = Harness((_) async => jsonResponse(fixtureText('crisps.json')));
      final product = await h.client.lookup('4003586100313');

      expect(product.name, 'chipsfrisch ungarisch');
      expect(product.nutrients.kcal, 533);
      final request = h.requests.single;
      expect(request.url.host, 'world.openfoodfacts.org');
      expect(request.url.path, '/api/v3.4/product/4003586100313');
      expect(
        request.url.queryParameters['fields'],
        OpenFoodFactsClient.productFields,
      );
      expect(request.url.queryParameters['lc'], 'de');
      expect(request.headers['User-Agent'], userAgent);
      expect(h.delays, isEmpty);
    });

    test('the UI language picks the name', () async {
      final h = Harness((_) async => jsonResponse(fixtureText('crisps.json')));
      final product = await h.client.lookup(
        '4003586100313',
        languageCode: 'en',
      );
      expect(product.name, 'Chipsfrisch ungarisch');
      expect(h.requests.single.url.queryParameters['lc'], 'en');
    });

    test('404 product_not_found → ProductNotFound, no retry', () async {
      final h = Harness(
        (_) async => jsonResponse(fixtureText('not_found.json'), status: 404),
      );
      // The recorded code 4099999999994 has a wrong check digit (OFF does
      // not check it, the app does), so a valid unknown code is used here.
      await expectLater(
        h.client.lookup('4099999999996'),
        throwsFailure<ProductNotFound>(),
      );
      expect(h.requests, hasLength(1));
    });

    test('a product of another type → NotFood', () async {
      final h = Harness(
        (_) async => jsonResponse(
          '{"code":"3600523614455","status":"failure",'
          '"result":{"id":"product_found_with_a_different_product_type"}}',
          status: 404,
        ),
      );
      await expectLater(
        h.client.lookup('3600523614455'),
        throwsFailure<NotFood>(),
      );
    });

    test('product_type other than food → NotFood', () async {
      final h = Harness(
        (_) async => jsonResponse(
          '{"code":"3600523614455","status":"success",'
          '"product":{"code":"3600523614455","product_type":"beauty"}}',
        ),
      );
      await expectLater(
        h.client.lookup('3600523614455'),
        throwsFailure<NotFood>(),
      );
    });

    test('invalid barcode → InvalidBarcode without any request', () async {
      final h = Harness((_) async => jsonResponse('{}'));
      await expectLater(
        h.client.lookup('3017624010702'),
        throwsFailure<InvalidBarcode>(),
      );
      await expectLater(
        h.client.lookup('abc'),
        throwsFailure<InvalidBarcode>(),
      );
      expect(h.requests, isEmpty);
    });

    test('UPC-E is looked up as the expanded UPC-A', () async {
      final h = Harness((_) async => jsonResponse(fixtureText('crisps.json')));
      await h.client.lookup('04252614');
      expect(h.requests.single.url.path, '/api/v3.4/product/0042100005264');
    });

    test(
      'a trusted code (search hit) is only normalised, not checked',
      () async {
        final h = Harness(
          (_) async => jsonResponse(fixtureText('crisps.json')),
        );
        // Wrong check digit: refused when scanned, but OFF lists it.
        await h.client.lookup('4003586100314', trusted: true);
        // Not a UPC-E to expand: OFF's own 8-digit code.
        await h.client.lookup('04252614', trusted: true);
        // Leading zeros like OFF.
        await h.client.lookup('0000042376095', trusted: true);
        expect(
          [for (final r in h.requests) r.url.path],
          [
            '/api/v3.4/product/4003586100314',
            '/api/v3.4/product/04252614',
            '/api/v3.4/product/42376095',
          ],
        );
        await expectLater(
          h.client.lookup('abc', trusted: true),
          throwsFailure<InvalidBarcode>(),
        );
      },
    );

    test('a valid EAN-8 is sent as it is', () async {
      final h = Harness((_) async => jsonResponse(fixtureText('water.json')));
      final product = await h.client.lookup('42376095');
      expect(h.requests.single.url.path, '/api/v3.4/product/42376095');
      expect(product.nutrients.kcal, 0);
    });
  });

  group('errors and retry', () {
    test('500 is retried exactly once after 1–2 s', () async {
      final h = Harness((_) async => jsonResponse('{}', status: 500));
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsA(
          isA<ServerUnavailable>().having(
            (f) => f.maintenance,
            'maint.',
            false,
          ),
        ),
      );
      expect(h.requests, hasLength(2));
      expect(h.delays, hasLength(1));
      expect(h.delays.single.inMilliseconds, inInclusiveRange(1000, 2000));
    });

    test('the retry can succeed', () async {
      var calls = 0;
      final h = Harness((_) async {
        calls++;
        return calls == 1
            ? jsonResponse('{}', status: 502)
            : jsonResponse(fixtureText('soft_drink.json'));
      });
      final product = await h.client.lookup('5449000000996');
      expect(product.name, 'Coca-Cola');
      expect(h.requests, hasLength(2));
    });

    test('timeout → RequestTimeout after one retry', () async {
      final h = Harness((_) async => throw TimeoutException('slow'));
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsFailure<RequestTimeout>(),
      );
      expect(h.requests, hasLength(2));
    });

    test('ClientException and SocketException → Offline', () async {
      final a = Harness((_) async => throw http.ClientException('no network'));
      await expectLater(
        a.client.lookup('5449000000996'),
        throwsFailure<Offline>(),
      );
      expect(a.requests, hasLength(2));

      final b = Harness((_) async => throw const SocketException('down'));
      await expectLater(
        b.client.lookup('5449000000996'),
        throwsFailure<Offline>(),
      );
    });

    test('retry: false sends only one request', () async {
      final h = Harness((_) async => throw http.ClientException('no network'));
      await expectLater(
        h.client.lookup('5449000000996', retry: false),
        throwsFailure<Offline>(),
      );
      expect(h.requests, hasLength(1));
      expect(h.delays, isEmpty);
    });

    test('broken JSON → ServerUnavailable, not retried', () async {
      final h = Harness((_) async => jsonResponse('{"code": '));
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsFailure<ServerUnavailable>(),
      );
      expect(h.requests, hasLength(1));
    });

    test('an HTML page with status 200 → maintenance', () async {
      final h = Harness((_) async => htmlResponse(200));
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsA(
          isA<ServerUnavailable>().having((f) => f.maintenance, 'maint.', true),
        ),
      );
    });

    test('429 → RateLimited and a 60 s pause without requests', () async {
      final h = Harness((_) async => jsonResponse('{}', status: 429));
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsFailure<RateLimited>(),
      );
      // No retry: it would break the pause.
      expect(h.requests, hasLength(1));

      h.now = h.now.add(const Duration(seconds: 59));
      await expectLater(
        h.client.lookup('4003586100313'),
        throwsFailure<RateLimited>(),
      );
      expect(h.requests, hasLength(1));

      h.now = h.now.add(const Duration(seconds: 2));
      await expectLater(
        h.client.lookup('4003586100313'),
        throwsFailure<RateLimited>(),
      );
      expect(h.requests, hasLength(2));
    });

    test('503 HTML → maintenance and a 60 s pause', () async {
      final h = Harness((_) async => htmlResponse(503));
      final maintenance = throwsA(
        isA<ServerUnavailable>().having((f) => f.maintenance, 'maint.', true),
      );
      await expectLater(h.client.lookup('5449000000996'), maintenance);
      expect(h.requests, hasLength(1));

      await expectLater(h.client.lookup('4003586100313'), maintenance);
      expect(h.requests, hasLength(1));
    });

    test('each server gets its own pause: a 503 of the search service does '
        'not block barcode lookups', () async {
      final h = Harness(
        (request) async => request.url.host == OpenFoodFactsClient.searchHost
            ? htmlResponse(503)
            : jsonResponse(fixtureText('crisps.json')),
      );
      await expectLater(
        h.client.search('cola'),
        throwsFailure<ServerUnavailable>(),
      );
      expect(h.requests, hasLength(1));

      // The product API is a different server: still asked.
      final product = await h.client.lookup('4003586100313');
      expect(product.name, 'chipsfrisch ungarisch');
      expect(h.requests, hasLength(2));

      // The search service itself is left alone for a minute.
      await expectLater(
        h.client.search('cola'),
        throwsFailure<ServerUnavailable>(),
      );
      expect(h.requests, hasLength(2));
      h.now = h.now.add(const Duration(seconds: 61));
      await expectLater(
        h.client.search('cola'),
        throwsFailure<ServerUnavailable>(),
      );
      expect(h.requests, hasLength(3));
    });

    test('a TLS error (e.g. HandshakeException) → Offline', () async {
      final h = Harness(
        (_) async => throw const HandshakeException('wifi login page'),
      );
      await expectLater(
        h.client.lookup('5449000000996'),
        throwsFailure<Offline>(),
      );
      expect(h.requests, hasLength(2)); // retried once, like "offline"

      final s = Harness((_) async => throw const TlsException('bad cert'));
      await expectLater(s.client.search('cola'), throwsFailure<Offline>());
    });
  });

  group('search', () {
    test('Search-a-licious URL with query, page and fields', () async {
      final h = Harness(
        (_) async => jsonResponse(fixtureText('search_haferflocken.json')),
      );
      final page = await h.client.search(' Haferflocken & Milch ', page: 2);

      expect(page.products, hasLength(4));
      final url = h.requests.single.url;
      expect(url.host, 'search.openfoodfacts.org');
      expect(url.path, '/search');
      // Only products sold in Germany (combined with AND by the server).
      expect(
        url.queryParameters['q'],
        'Haferflocken & Milch countries:"en:germany"',
      );
      expect(url.queryParameters['langs'], 'de,en');
      expect(url.queryParameters['page'], '2');
      expect(url.queryParameters['page_size'], '20');
      expect(url.queryParameters['fields'], OpenFoodFactsClient.searchFields);
      expect(h.requests.single.headers['User-Agent'], userAgent);
    });

    test('asks for nutriments, nutriscore_data and the German and English '
        'names', () {
      final fields = OpenFoodFactsClient.searchFields.split(',');
      expect(
        fields,
        containsAll([
          'nutriments',
          'nutriscore_data',
          'product_name_de',
          'product_name_en',
        ]),
      );
    });

    test('never asks for the Nutri-Score grade (protected trademark, not '
        'shown since 2026-12-15)', () {
      for (final list in [
        OpenFoodFactsClient.productFields,
        OpenFoodFactsClient.searchFields,
      ]) {
        final fields = list.split(',');
        expect(fields, isNot(contains('nutriscore_grade')));
        expect(fields, isNot(contains('nutriscore_version')));
      }
    });

    test(
      'quotes and colons in the text cannot break the country filter',
      () async {
        final h = Harness(
          (_) async => jsonResponse(fixtureText('search_haferflocken.json')),
        );
        await h.client.search('"Bio" hafer:flocken');
        expect(
          h.requests.single.url.queryParameters['q'],
          'Bio hafer flocken countries:"en:germany"',
        );
      },
    );

    test('a text of only quotes sends nothing', () async {
      final h = Harness((_) async => jsonResponse('{}'));
      final page = await h.client.search(' "" ');
      expect(page.products, isEmpty);
      expect(h.requests, isEmpty);
    });

    test('English UI prefers English names', () async {
      final h = Harness(
        (_) async => jsonResponse(fixtureText('search_haferflocken.json')),
      );
      await h.client.search('oats', languageCode: 'en');
      expect(h.requests.single.url.queryParameters['langs'], 'en,de');
    });

    test('an empty query sends nothing', () async {
      final h = Harness((_) async => jsonResponse('{}'));
      final page = await h.client.search('   ');
      expect(page.products, isEmpty);
      expect(h.requests, isEmpty);
    });

    test('two quick searches are spaced 2 s apart', () async {
      final h = Harness(
        (_) async => jsonResponse(fixtureText('search_haferflocken.json')),
      );
      await h.client.search('hafer');
      h.now = h.now.add(const Duration(milliseconds: 500));
      await h.client.search('milch');
      expect(h.delays, [const Duration(milliseconds: 1500)]);
      expect(h.requests, hasLength(2));
    });

    test(
      'a search cancelled while it waits for its turn is not sent',
      () async {
        final requests = <http.Request>[];
        final cancel = Completer<void>();
        final client = OpenFoodFactsClient(
          MockClient((request) async {
            requests.add(request);
            return jsonResponse(fixtureText('search_haferflocken.json'));
          }),
          userAgent: userAgent,
          clock: Clock.fixed(DateTime(2026, 11, 14, 12)),
          // The user types on while the second search waits for its slot.
          delay: (_) async {
            if (!cancel.isCompleted) cancel.complete();
            await Future<void>.delayed(Duration.zero);
          },
        );

        await client.search('sky');
        await expectLater(
          client.search('skyr', cancel: cancel.future),
          throwsA(isA<SearchCancelled>()),
        );
        expect(requests, hasLength(1));
        // A search that is still wanted goes out as usual.
        await client.search('skyr');
        expect(requests, hasLength(2));
        expect(requests.last.url.queryParameters['q'], startsWith('skyr '));
      },
    );

    test('a running search is aborted when it is cancelled', () async {
      final fake = _NeverAnswering();
      final client = OpenFoodFactsClient(
        fake,
        userAgent: userAgent,
        delay: (_) async {},
      );
      final cancel = Completer<void>();

      final search = client.search('skyr', cancel: cancel.future);
      await Future<void>.delayed(Duration.zero);
      expect(fake.sent, hasLength(1));
      cancel.complete();

      // Not "offline": an aborted request is no failure to show.
      await expectLater(search, throwsA(isA<SearchCancelled>()));
    });

    test('a 404 from the search server is a server problem', () async {
      final h = Harness((_) async => jsonResponse('{}', status: 404));
      await expectLater(
        h.client.search('hafer'),
        throwsFailure<ServerUnavailable>(),
      );
    });
  });

  group('broader search when few products are found', () {
    /// A search answer with one hit per code (name = code).
    http.Response hits(List<String> codes, {int pageCount = 1}) => jsonResponse(
      jsonEncode({
        'hits': [
          for (final code in codes) {'code': code, 'product_name': code},
        ],
        'count': codes.length,
        'page': 1,
        'page_count': pageCount,
      }),
    );

    bool isBroad(http.Request request) =>
        request.url.queryParameters['q']!.contains('~');

    test('the broader query: fuzzy + prefix for words of 4 letters', () {
      expect(broadSearchQuery('Börekstange'), '(börekstange~ OR börekstange*)');
      expect(broadSearchQuery('nutela'), '(nutela~ OR nutela*)');
      // Short words stay; signs and quotes cannot break the syntax.
      expect(
        broadSearchQuery('Ei mit "Speck" (Bio)'),
        'ei mit (speck~ OR speck*) bio',
      );
      expect(
        broadSearchQuery('Coca-Cola 0,5'),
        '(coca~ OR coca*) (cola~ OR cola*) 0 5',
      );
      expect(broadSearchQuery('Grießbrei'), '(grießbrei~ OR grießbrei*)');
      // Nothing to make broader.
      expect(broadSearchQuery('Ei mit Öl'), isNull);
      expect(broadSearchQuery('7up 1234'), isNull);
      expect(broadSearchQuery(''), isNull);
    });

    test('merge: normal hits first, then only new ones; the page stays the '
        'normal one', () {
      OffSearchPage page(List<String> codes, {int pageCount = 1}) =>
          OffSearchPage(
            products: [for (final c in codes) OffProduct(barcode: c, name: c)],
            count: codes.length,
            page: 1,
            pageCount: pageCount,
          );
      final merged = mergeSearchPages(
        page(['1', '2']),
        page(['3', '2', '4', '1'], pageCount: 138),
      );
      expect(
        [for (final p in merged.products) p.barcode],
        ['1', '2', '3', '4'],
      );
      expect(merged.count, 4);
      expect(merged.hasMore, isFalse);
    });

    test(
      'fewer than 5 products: one broader search, merged and deduped',
      () async {
        final h = Harness(
          (request) async => isBroad(request)
              ? hits(['91001179', '4000000000002', '4000000000003'])
              : hits(['91001179']),
        );
        final page = await h.client.search(' Börekstange ');

        expect(
          [for (final p in page.products) p.barcode],
          ['91001179', '4000000000002', '4000000000003'],
        );
        expect(page.hasMore, isFalse);
        expect(
          [for (final r in h.requests) r.url.queryParameters['q']],
          [
            'Börekstange countries:"en:germany"',
            '(börekstange~ OR börekstange*) countries:"en:germany"',
          ],
        );
        // Same page, language and fields as the normal search.
        final broad = h.requests.last.url.queryParameters;
        expect(broad['page'], '1');
        expect(broad['langs'], 'de,en');
        expect(broad['fields'], OpenFoodFactsClient.searchFields);
        // Spaced out like every search (the clock does not move here).
        expect(h.delays, [OpenFoodFactsClient.minSearchInterval]);
      },
    );

    test('no results at all: the broader search finds the typo', () async {
      final h = Harness(
        (request) async =>
            isBroad(request) ? hits(['3017620422003']) : hits([]),
      );
      final page = await h.client.search('nutela');
      expect(page.products.single.barcode, '3017620422003');
      expect(h.requests, hasLength(2));
    });

    test('5 products or more pages: no broader search', () async {
      final five = Harness((_) async => hits(['1', '2', '3', '4', '5']));
      await five.client.search('skyr');
      expect(five.requests, hasLength(1));

      // Few hits on this page, but more pages (e.g. a trimmed recording).
      final more = Harness((_) async => hits(['1'], pageCount: 24));
      await more.client.search('skyr');
      expect(more.requests, hasLength(1));
    });

    test(
      'only page 1 gets the broader search; "Mehr laden" stays normal',
      () async {
        final h = Harness((_) async => hits(['1']));
        await h.client.search('Börekstange', page: 2);
        expect(
          h.requests.single.url.queryParameters['q'],
          isNot(contains('~')),
        );
      },
    );

    test('no word with 4 letters: no broader search', () async {
      final h = Harness((_) async => hits([]));
      await h.client.search('Ei');
      expect(h.requests, hasLength(1));
    });

    test('a failed broader search keeps the normal results', () async {
      final h = Harness(
        (request) async => isBroad(request)
            ? jsonResponse('{}', status: 429)
            : hits(['91001179']),
      );
      final page = await h.client.search('Börekstange');
      expect(page.products.single.barcode, '91001179');
      // No retry for the broader search.
      expect(h.requests, hasLength(2));
    });

    test('a broader search cancelled while it waits is not sent', () async {
      final requests = <http.Request>[];
      final cancel = Completer<void>();
      final client = OpenFoodFactsClient(
        MockClient((request) async {
          requests.add(request);
          return hits([]);
        }),
        userAgent: userAgent,
        clock: Clock.fixed(DateTime(2026, 11, 14, 12)),
        // The user types on while the broader search waits for its slot.
        delay: (_) async {
          if (!cancel.isCompleted) cancel.complete();
          await Future<void>.delayed(Duration.zero);
        },
      );

      await expectLater(
        client.search('nutela', cancel: cancel.future),
        throwsA(isA<SearchCancelled>()),
      );
      expect(requests, hasLength(1));
    });
  });
}

/// An HTTP client that never answers but honours the abort trigger of a
/// request, like the real clients do.
class _NeverAnswering extends http.BaseClient {
  final sent = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    sent.add(request);
    final response = Completer<http.StreamedResponse>();
    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(
        abortTrigger.then((_) {
          response.completeError(http.RequestAbortedException(request.url));
        }),
      );
    }
    return response.future;
  }
}
