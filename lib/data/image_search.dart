import 'dart:convert';
import 'package:http/http.dart' as http;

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

  final http.Client _client;
  ImageSearch({http.Client? client}) : _client = client ?? http.Client();

  /// Builds the query a collector would type, mirroring the pipeline's.
  static String queryFor(String name, String collectionType) {
    // Parenthesised batch/variant suffixes hurt more than they help: they are
    // catalog bookkeeping, not words that appear on a listing.
    final base = name.replaceAll(RegExp(r'\(.*?\)'), '').trim();
    const lineHint = {
      'Mini Racers': 'Mini Racers',
      'Glow Racers': 'Glow Racers glow in the dark',
      'Color Changers': 'Color Changers',
    };
    return [
      base,
      lineHint[collectionType] ?? '',
      'Mattel Disney Pixar Cars die-cast',
    ].where((s) => s.isNotEmpty).join(' ');
  }

  Future<List<ImageResult>> search(String query) async {
    final vqd = await _vqd(query);
    if (vqd == null) return const [];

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
    if (res.statusCode != 200) return const [];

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
  Future<List<int>?> download(String url) async {
    try {
      final res = await _client
          .get(Uri.parse(url), headers: {'User-Agent': _ua});
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      return res.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  /// The search page mints a per-query token that `/i.js` will not answer
  /// without.
  Future<String?> _vqd(String query) async {
    final uri = Uri.https('duckduckgo.com', '/', {
      'q': query,
      'iax': 'images',
      'ia': 'images',
    });
    final res = await _client.get(uri, headers: {'User-Agent': _ua});
    if (res.statusCode != 200) return null;
    final m = RegExp(r'''vqd=['"]?([\d-]+)''').firstMatch(res.body);
    return m?.group(1);
  }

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
