import 'dart:convert';
import 'package:http/http.dart' as http;

/// The search could not be run at all -- as distinct from running and
/// matching nothing, which is an empty list.
class ImageSearchException implements Exception {
  final String reason;
  const ImageSearchException(this.reason);

  @override
  String toString() => 'ImageSearchException: $reason';
}

/// One candidate picture from a web image search.
class ImageResult {
  final String url;
  final String thumbnailUrl;
  final String sourceUrl;
  final String title;
  final int width;
  final int height;

  const ImageResult({
    required this.url,
    required this.thumbnailUrl,
    required this.sourceUrl,
    required this.title,
    required this.width,
    required this.height,
  });

  String get dimensions => width > 0 && height > 0 ? '$width×$height' : '';
}

/// Web image search for replacing a wrong or missing photo.
///
/// This is the in-app counterpart of `tools/fetch_web_photos.py`: same
/// DuckDuckGo endpoint, same ranking. The difference is who decides. The
/// script had to guess and so was held back behind a human review sheet;
/// here the collector is already looking at the results, so ranking only has
/// to float the plausible ones to the top of the grid.
class ImageSearch {
  static const _ua =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/120.0 Safari/537.36';

  /// Marketplace and retail hosts, which photograph the physical toy.
  static final _preferred = RegExp(
      r'worthpoint|picclick|ebayimg|amazon|media-amazon|mattel|walmart|target|'
      r'toywiz|entertainmentearth|bigbadtoystore|hobbydb|mercari|ecrater|'
      r'dpcarswiki',
      caseSensitive: false);

  /// Hosts that mostly carry movie stills and fan art -- the exact failure the
  /// catalog's photo rule exists to prevent, so they sink rather than lead.
  static final _avoid =
      RegExp(r'fandom|wikia|pinterest|disney\.com|pixar|imdb|youtube',
          caseSensitive: false);

  /// The search page answers 200 for one request and 202 for the next, for
  /// the same query -- its edge layer decides per request. Treating anything
  /// outside 2xx as failure is what matters; pinning it to 200 turns a normal
  /// answer into "no results".
  static bool _ok(int status) => status >= 200 && status < 300;

  /// How many times to ask for a token before giving up.
  ///
  /// One retry is not paranoia: the failure this covers is per request, not
  /// per query, so a second ask usually succeeds where the first did not.
  static const _tokenAttempts = 3;

  final http.Client _client;
  ImageSearch({http.Client? client}) : _client = client ?? http.Client();

  /// Builds the query a collector would type, mirroring the pipeline's.
  static String queryFor(String name, String collectionType) {
    // Remove technical catalog metadata like (Batch ...), (Lote ...), (series), (V-Batch)
    var base = name.replaceAll(
        RegExp(r'\([^)]*?\b[a-z0-9_-]*?(?:batch|series|lote)\b[^)]*?\)',
            caseSensitive: false),
        '');
    base = base.replaceAll(RegExp(r'\(series\)', caseSensitive: false), '');
    // Preserve variant words inside parentheses while removing brackets
    base = base
        .replaceAll(RegExp(r'[()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    const lineHint = {
      'Mini Racers': 'Mini Racers',
      'Glow Racers': 'Glow Racers glow in the dark',
      'Color Changers': 'Color Changers',
      'Light Up': 'Light Up Racers Race to Celebrate',
      'Holiday': 'Holiday Christmas',
      'Neon Racers': 'Neon Racers',
      'Ice Racers': 'Ice Racers',
    };
    return [
      base,
      lineHint[collectionType] ?? '',
      'Mattel Disney Pixar Cars die-cast',
    ].where((s) => s.isNotEmpty).join(' ');
  }

  /// Runs a search, or throws [ImageSearchException] if it could not be run.
  ///
  /// An empty list means the search ran and matched nothing. A failure to
  /// reach the service throws instead, because the two need different words
  /// on screen: "try the English name" is useless advice when the query never
  /// left the phone.
  Future<List<ImageResult>> search(String query) async {
    final vqd = await _vqd(query);
    if (vqd == null) {
      throw const ImageSearchException('no search token');
    }

    final uri = Uri.https('duckduckgo.com', '/i.js', {
      'l': 'us-en',
      'o': 'json',
      'q': query,
      'vqd': vqd,
      'f': ',,,',
      'p': '1',
    });
    final res = await _client.get(uri, headers: {
      'User-Agent': _ua,
      'Referer': 'https://duckduckgo.com/',
    });
    if (!_ok(res.statusCode)) {
      throw ImageSearchException('search refused (${res.statusCode})');
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final results = ((body['results'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map((r) => ImageResult(
              url: (r['image'] as String?) ?? '',
              thumbnailUrl:
                  (r['thumbnail'] as String?) ?? (r['image'] as String?) ?? '',
              sourceUrl: (r['url'] as String?) ?? '',
              title: (r['title'] as String?) ?? '',
              width: (r['width'] as num?)?.toInt() ?? 0,
              height: (r['height'] as num?)?.toInt() ?? 0,
            ))
        .where((r) => r.url.isNotEmpty)
        .toList();

    results.sort((a, b) => _score(b).compareTo(_score(a)));
    return results;
  }

  /// Downloads the full-size image so it can be written to the photo store.
  ///
  /// Falls back to [fallbackUrl] (typically the DuckDuckGo proxy thumbnail)
  /// if the origin host refuses the request (e.g. Cloudflare / anti-hotlinking 403).
  Future<List<int>?> download(String url, {String? fallbackUrl}) async {
    final candidates = [
      url,
      if (fallbackUrl != null &&
          fallbackUrl.isNotEmpty &&
          fallbackUrl != url)
        fallbackUrl,
    ];
    for (final candidate in candidates) {
      try {
        final res = await _client.get(
          Uri.parse(candidate),
          headers: {
            'User-Agent': _ua,
            'Accept':
                'image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8',
          },
        );
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          return res.bodyBytes;
        }
      } catch (_) {
        // try next candidate
      }
    }
    return null;
  }

  /// The search page mints a per-query token that `/i.js` will not answer
  /// without.
  ///
  /// Retried, because the answer varies between identical requests: the same
  /// query returns a page with a token one moment and a 202 with no token the
  /// next. That is the whole reason the first search on opening the screen
  /// used to come up empty while pressing the arrow a second later worked.
  Future<String?> _vqd(String query) async {
    final uri = Uri.https('duckduckgo.com', '/', {
      'q': query,
      'iax': 'images',
      'ia': 'images',
    });
    for (var attempt = 0; attempt < _tokenAttempts; attempt++) {
      final res = await _client.get(uri, headers: {'User-Agent': _ua});
      // Both have to hold: a 2xx status, and a token actually in the body.
      // A 202 is a perfectly good answer and usually carries one; what is not
      // usable is a page with no token in it, whatever the status line says.
      final token = _tokenIn(res.body);
      if (token != null && _ok(res.statusCode)) return token;
      if (attempt < _tokenAttempts - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return null;
  }

  /// Pulls the token out of the page, in either shape it is served in.
  static String? _tokenIn(String body) {
    for (final pattern in _vqdPatterns) {
      final m = pattern.firstMatch(body);
      final token = m?.group(1);
      if (token != null && token.isNotEmpty) return token;
    }
    return null;
  }

  static final _vqdPatterns = [
    RegExp(r'''vqd=['"]?([\d-]+)'''),
    RegExp(r'"vqd"\s*:\s*"([^"]+)"'),
  ];

  static int _score(ImageResult r) {
    var s = 0;
    if (_preferred.hasMatch(r.url)) s += 60;
    if (_avoid.hasMatch(r.url)) s -= 80;
    final w = r.width <= 0 ? 1 : r.width;
    final h = r.height <= 0 ? 1 : r.height;
    if (w >= 300 && w <= 2400) s += 20;
    // Product shots are roughly square; a wide banner is usually a page header.
    final ratio = (w > h ? w / h : h / w);
    if (ratio < 1.8) s += 20;
    return s;
  }

  void dispose() => _client.close();
}
