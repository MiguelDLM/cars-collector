import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/models/release.dart';
import 'package:disney_cars_diecast_collector/ui/screens/photo_search_screen.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:disney_cars_diecast_collector/data/image_search.dart';

/// The search endpoint answers 200 for one request and 202 for the next, for
/// the same query. Pinning the client to 200 turned a normal answer into
/// "no results" -- which is why opening the screen showed an empty state while
/// pressing search a second later worked.
void main() {
  const token = '4-939644744373955051923335179627879';
  const page = '<script>vqd="$token";</script>';

  String resultsJson(int n) =>
      '{"results":[${List.generate(n, (i) => '{"image":"https://ebayimg.com/$i.jpg",'
          '"thumbnail":"https://t/$i.jpg","url":"https://x/$i",'
          '"title":"car $i","width":800,"height":800}').join(',')}]}';

  /// A stub search service: [tokenStatus] is what the page request answers.
  MockClient service(List<int> tokenStatus, {int resultStatus = 200}) {
    var call = 0;
    return MockClient((req) async {
      if (req.url.path == '/i.js') {
        return http.Response(resultsJson(3), resultStatus);
      }
      final status = tokenStatus[call.clamp(0, tokenStatus.length - 1)];
      call++;
      // A 202 still carries a usable token; that is what made discarding it
      // wasteful rather than merely cautious.
      return http.Response(page, status);
    });
  }

  test('a 202 answer is a normal answer, not a failure', () async {
    final results =
        await ImageSearch(client: service([202])).search('mater die-cast');
    expect(results, hasLength(3));
  });

  test('a request with no token is retried rather than reported as empty',
      () async {
    var calls = 0;
    final client = MockClient((req) async {
      if (req.url.path == '/i.js') return http.Response(resultsJson(2), 200);
      calls++;
      // First ask comes back with no token at all; the second carries one.
      return calls == 1
          ? http.Response('<html>nothing here</html>', 202)
          : http.Response(page, 200);
    });

    final results = await ImageSearch(client: client).search('sarge');
    expect(results, hasLength(2));
    expect(calls, 2, reason: 'the second ask is what rescues the first');
  });

  test('a search that never ran throws instead of looking like zero results',
      () async {
    final client = MockClient((req) async =>
        req.url.path == '/i.js'
            ? http.Response(resultsJson(5), 200)
            : http.Response('<html>no token, ever</html>', 403));

    expect(
      () => ImageSearch(client: client).search('luigi'),
      throwsA(isA<ImageSearchException>()),
      reason: 'telling the collector to try the English name is useless '
          'advice when the query never left the phone',
    );
  });

  test('a refused result endpoint throws too', () async {
    expect(
      () => ImageSearch(client: service([200], resultStatus: 429))
          .search('flo'),
      throwsA(isA<ImageSearchException>()),
    );
  });

  test('a search that ran and matched nothing is an empty list', () async {
    final client = MockClient((req) async => req.url.path == '/i.js'
        ? http.Response('{"results":[]}', 200)
        : http.Response(page, 200));
    expect(await ImageSearch(client: client).search('zzzz'), isEmpty);
  });

  test('marketplace results outrank fan-art hosts', () async {
    final client = MockClient((req) async {
      if (req.url.path != '/i.js') return http.Response(page, 200);
      return http.Response(
        '{"results":['
        '{"image":"https://static.wikia.nocookie.net/a.png","thumbnail":"t",'
        '"url":"u","title":"movie still","width":800,"height":800},'
        '{"image":"https://i.ebayimg.com/b.jpg","thumbnail":"t",'
        '"url":"u","title":"loose toy","width":800,"height":800}]}',
        200,
      );
    });
    final results = await ImageSearch(client: client).search('doc hudson');
    expect(results.first.url, contains('ebayimg'));
  });

  test('the query mirrors the pipeline, line included', () {
    expect(
      ImageSearch.queryFor('Sheriff (Batch 3)', 'Glow Racers'),
      'Sheriff Glow Racers glow in the dark Mattel Disney Pixar Cars die-cast',
    );
    expect(
      ImageSearch.queryFor(
          'Lightning McQueen (Race & Rescue) (2025 (series))', 'Mainline 1:55'),
      'Lightning McQueen Race & Rescue Mattel Disney Pixar Cars die-cast',
    );
  });

  test('download falls back to thumbnail when origin request is refused',
      () async {
    final client = MockClient((req) async {
      if (req.url.host == 'origin.com') return http.Response('Forbidden', 403);
      if (req.url.host == 'proxy.com') {
        return http.Response.bytes([1, 2, 3], 200);
      }
      return http.Response('Not found', 404);
    });
    final search = ImageSearch(client: client);
    final bytes = await search.download('https://origin.com/pic.jpg',
        fallbackUrl: 'https://proxy.com/thumb.jpg');
    expect(bytes, [1, 2, 3]);
  });

  group('the screen searches on open', () {
    final release = Release(
      id: 'r1',
      nameEn: 'Race & Rescue Red',
      nameEs: 'Red',
      year: 2021,
      code: 'GBV52',
      collectionType: 'Mainline 1:55',
      movie: 'Cars',
      rarity: 'Standard',
      castingName: 'Red',
      blindBagCode: '',
      photo: null,
      characterId: 1,
      variantId: 1,
    );

    Future<void> pump(WidgetTester tester, MockClient client) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: PhotoSearchScreen(
            release: release,
            search: ImageSearch(client: client),
          ),
        ),
      ));
    }

    testWidgets('a search in flight shows a spinner, never an empty state',
        (tester) async {
      // A service that has not answered yet, which is what the screen looks
      // like for the first moment of every visit.
      await pump(
          tester,
          MockClient((req) => Completer<http.Response>().future));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Sin resultados'), findsNothing);
    });

    testWidgets('results arrive without touching the search button',
        (tester) async {
      await pump(tester, service([202]));
      // Real async: the stub answers through a Future the fake clock cannot
      // advance on its own.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Sin resultados'), findsNothing);
      expect(find.byType(GridView), findsOneWidget);
    });

    testWidgets('a service that never answers says so, not "no results"',
        (tester) async {
      await pump(
          tester,
          MockClient((req) async => req.url.path == '/i.js'
              ? http.Response(resultsJson(1), 200)
              : http.Response('<html>no token</html>', 403)));
      // Pumped rather than awaited: the retry's backoff is a Timer started in
      // the widget's zone, so only the test clock advances it.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Sin resultados'), findsNothing);
      expect(find.text('El buscador no respondió'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
