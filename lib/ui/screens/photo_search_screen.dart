import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/image_search.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import 'photo_crop_screen.dart';

/// Pick a replacement photo off the open web.
///
/// The query is pre-filled the way `tools/fetch_web_photos.py` builds it, and
/// stays editable: the collector knows the car's real name, and a two-word fix
/// beats any ranking heuristic. Results are ordered marketplace-first, since a
/// retail listing photographs the toy while a fan wiki photographs the film.
class PhotoSearchScreen extends StatefulWidget {
  final Release release;

  /// Injectable so a test can stand in for the search service. Null in the
  /// app, which builds its own.
  final ImageSearch? search;

  const PhotoSearchScreen({super.key, required this.release, this.search});

  @override
  State<PhotoSearchScreen> createState() => _PhotoSearchScreenState();
}

class _PhotoSearchScreenState extends State<PhotoSearchScreen> {
  late final ImageSearch _search = widget.search ?? ImageSearch();
  late final TextEditingController _controller;

  List<ImageResult> _results = const [];

  /// True from the first frame, not from inside [initState]'s call to [_run].
  /// The screen opens straight into a search, so the spinner is the honest
  /// initial state -- an empty grid for one frame reads as "nothing found".
  bool _loading = true;
  bool _searched = false;
  String? _error;

  /// The url currently being downloaded, so its tile can show a spinner
  /// instead of the whole grid freezing.
  String? _saving;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ImageSearch.queryFor(
        widget.release.nameEn,
        widget.release.collectionType,
      ),
    );
    _run();
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final query = _controller.text.trim();
    if (query.isEmpty) {
      // Clears the spinner rather than leaving it turning over a search that
      // was never started -- _loading starts true, so returning early here
      // used to mean spinning forever.
      setState(() {
        _loading = false;
        _searched = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _search.search(query);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
        _searched = true;
      });
    } on ImageSearchException catch (_) {
      // The search never ran. Saying "no results" here would be a lie, and the
      // advice that goes with it -- try the English name -- would send the
      // collector rewriting a query that was never the problem.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _searched = true;
        _error = 'service';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _searched = true;
        _error = 'network';
      });
    }
  }

  Future<void> _choose(ImageResult result) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final es = state.isEs;
    setState(() => _saving = result.url);

    final bytes = await _search.download(result.url,
        fallbackUrl: result.thumbnailUrl);
    if (!mounted) return;

    if (bytes == null) {
      setState(() => _saving = null);
      messenger.showSnackBar(SnackBar(
        content: Text(es
            ? 'No se pudo descargar esa imagen, prueba con otra'
            : 'Could not download that image, try another'),
      ));
      return;
    }

    // Cropping before storing, not after: a web result is usually a retail
    // listing, where the car shares the frame with a carded blister, a price
    // flash and a watermark. Trimming it here means the stored file, the
    // export and the pushed photo are all the same cropped picture.
    var stored = bytes;
    var extension = _extensionOf(result.url);
    if (state.dev.cropOnImport) {
      setState(() => _saving = null);
      final cropped = await PhotoCropScreen.run(
        context,
        bytes: bytes,
        title: widget.release.name(state.lang),
        es: es,
      );
      if (!mounted) return;
      if (cropped == null) return;
      stored = cropped;
      // The cropper always hands back JPEG; keeping the url's extension would
      // name a JPEG ".webp".
      if (!identical(stored, bytes)) extension = 'jpg';
      setState(() => _saving = result.url);
    }

    await state.setPhotoBytes(widget.release.id, stored,
        extension: extension);
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(es ? 'Foto actualizada' : 'Photo updated'),
    ));
  }

  /// Keeps the real extension when the url carries one, so the file on disk is
  /// named after what it actually contains.
  static String _extensionOf(String url) {
    final match =
        RegExp(r'\.(jpe?g|png|webp|gif)(\?|$)', caseSensitive: false)
            .firstMatch(url);
    return match?.group(1)?.toLowerCase() ?? 'jpg';
  }

  @override
  Widget build(BuildContext context) {
    final es = context.select<AppState, bool>((s) => s.isEs);

    return Scaffold(
      appBar: AppBar(title: Text(es ? 'Buscar foto' : 'Search photo')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              minLines: 1,
              maxLines: 3,
              keyboardType: TextInputType.text,
              onSubmitted: (_) => _run(),
              decoration: InputDecoration(
                hintText: es ? 'Qué buscar' : 'What to search',
                prefixIcon: const Icon(Icons.search, size: 22),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward, size: 20),
                  onPressed: _run,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Icon(Icons.info_outline,
                    size: 14, color: Colors.white.withValues(alpha: 0.4)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    es
                        ? 'Busca fotos del juguete suelto, no del blíster.'
                        : 'Look for the loose toy, not the carded blister.',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.4)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _body(es)),
        ],
      ),
    );
  }

  Widget _body(bool es) {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: AppTheme.racingRed));
    }
    if (_error != null) {
      final refused = _error == 'service';
      return _Message(
        icon: refused ? Icons.cloud_off : Icons.wifi_off,
        title: refused
            ? (es ? 'El buscador no respondió' : 'The search service balked')
            : (es ? 'Sin conexión' : 'No connection'),
        body: refused
            ? (es
                ? 'No es que no haya fotos: la búsqueda no llegó a ejecutarse. Vuelve a intentarlo.'
                : 'This is not "no photos": the search never ran. Try again.')
            : (es
                ? 'No se pudo alcanzar el buscador. Revisa tu conexión e inténtalo otra vez.'
                : 'Could not reach the search service. Check your connection and retry.'),
        action: TextButton(
          onPressed: _run,
          child: Text(es ? 'Reintentar' : 'Retry'),
        ),
      );
    }
    if (_searched && _results.isEmpty) {
      return _Message(
        icon: Icons.image_not_supported_outlined,
        title: es ? 'Sin resultados' : 'No results',
        body: es
            ? 'Prueba con el nombre en inglés, o quita palabras de la búsqueda.'
            : 'Try the English name, or drop words from the query.',
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        childAspectRatio: 0.82,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _results.length,
      itemBuilder: (_, i) => _ResultTile(
        result: _results[i],
        saving: _saving == _results[i].url,
        // One download at a time: two taps racing would leave the loser's
        // bytes on disk with nothing pointing at them.
        onTap: _saving == null ? () => _choose(_results[i]) : null,
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final ImageResult result;
  final bool saving;
  final VoidCallback? onTap;

  const _ResultTile({
    required this.result,
    required this.saving,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    result.thumbnailUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : const Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                  ),
                  if (saving)
                    Container(
                      color: Colors.black.withValues(alpha: 0.6),
                      child: const Center(
                        child: CircularProgressIndicator(
                            color: AppTheme.racingRed),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _host(result.sourceUrl),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    result.dimensions,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white.withValues(alpha: 0.45)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The host is what tells a collector whether a result is a shop listing or
  /// a fan wiki, which is the judgement they are here to make.
  static String _host(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 52, color: Colors.white.withValues(alpha: 0.25)),
              const SizedBox(height: 14),
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.5)),
              ),
              if (action != null) ...[const SizedBox(height: 10), action!],
            ],
          ),
        ),
      );
}
