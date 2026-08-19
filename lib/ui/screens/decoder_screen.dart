import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/catalog_entry.dart';
import '../../models/release.dart';
import 'release_detail_sheet.dart';

/// Mini Racers blind-bag decoder.
///
/// Mini Racers ship in opaque bags; the stamp pressed into the seam is the only
/// way to tell what is inside before opening it. This is the screen you use
/// standing in a shop aisle, so the input is large and the keyboard opens on
/// arrival.
class DecoderScreen extends StatefulWidget {
  const DecoderScreen({super.key});

  @override
  State<DecoderScreen> createState() => _DecoderScreenState();
}

class _DecoderScreenState extends State<DecoderScreen> {
  final _controller = TextEditingController();
  List<Release> _matches = const [];
  bool _searched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _decode(String raw) {
    setState(() {
      _matches = context.read<AppState>().decode(raw);
      _searched = raw.trim().isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Decodificador' : 'Decoder'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          // Stretch so the banner fills the width instead of shrinking to its text.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE65100), Color(0xFFBF360C)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    es
                        ? '¿Qué viene en la bolsa?'
                        : "What's inside the bag?",
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    es
                        ? 'Escribe el código troquelado en la orilla de la bolsa, por ejemplo U45A/12.'
                        : 'Type the code stamped on the bag seam, e.g. U45A/12.',
                    style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                onChanged: _decode,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.5,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'U45A/12',
                  hintStyle: TextStyle(
                    letterSpacing: 2.5,
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _controller.clear();
                            _decode('');
                          },
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildResults(es)),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(bool es) {
    if (!_searched) {
      return _Hint(
        icon: Icons.qr_code_2,
        title: es ? 'Escribe un código' : 'Enter a code',
        body: es
            ? 'El sello está impreso en el borde soldado de la bolsa.'
            : 'The stamp is printed on the sealed edge of the bag.',
      );
    }
    if (_matches.isEmpty) {
      return _Hint(
        icon: Icons.help_outline,
        title: es ? 'Código no encontrado' : 'Code not found',
        body: es
            ? 'Revisa el sello e inténtalo de nuevo. Formato: letra, número, letra, diagonal y número.'
            : 'Check the stamp and try again. Format: letter, number, letter, slash, number.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: _matches.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final r = _matches[i];
        return Card(
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            leading: SizedBox(
              width: 60,
              height: 48,
              child: r.hasPhoto
                  ? Image.asset(r.assetPath,
                      fit: BoxFit.contain, cacheWidth: 140)
                  : const Icon(Icons.directions_car, color: Colors.white24),
            ),
            title: Text(
              r.name(context.read<AppState>().lang),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            subtitle: Text(
              '${r.blindBagCode.isNotEmpty ? r.blindBagCode : r.code} · ${r.year}',
              style: TextStyle(
                  fontSize: 12, color: Colors.white.withValues(alpha: 0.55)),
            ),
            trailing: const Icon(Icons.chevron_right, size: 20),
            // The decoder always names one exact bag, so it opens that single
            // release rather than whatever group the level would fold it into.
            onTap: () => showReleaseDetail(
              context,
              CatalogEntry(representative: r, members: [r]),
            ),
          ),
        );
      },
    );
  }
}

class _Hint extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Hint({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 54, color: Colors.white.withValues(alpha: 0.22)),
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
            ],
          ),
        ),
      );
}
