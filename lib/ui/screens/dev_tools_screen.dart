import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/duplicate_finder.dart';
import '../theme/app_theme.dart';
import 'dev_duplicates_screen.dart';
import 'dev_github_screen.dart';
import 'dev_hidden_screen.dart';
import 'dev_records_screen.dart';

/// The maintainer's side of the app.
///
/// Everything here edits the *catalog* rather than the collection, which is the
/// line that decides what belongs on this screen: a collector marks what they
/// own, a maintainer decides what exists. Hidden behind seven taps because the
/// two audiences are the same install, and a collector who wanders in here can
/// make records disappear.
class DevToolsScreen extends StatelessWidget {
  const DevToolsScreen({super.key});

  static Future<void> open(BuildContext context) {
    final state = context.read<AppState>();
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const DevToolsScreen(),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final dev = state.dev;
    final o = state.overlay;
    final dim = Colors.white.withValues(alpha: 0.5);

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Herramientas de desarrollo' : 'Developer tools'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.racingRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: AppTheme.racingRed.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.construction,
                    size: 19, color: AppTheme.racingRed),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    es
                        ? 'Estas opciones cambian el catálogo, no tu colección. Los cambios se guardan como correcciones sobre el catálogo instalado y se pueden deshacer.'
                        : 'These options change the catalog, not your collection. Changes are stored as corrections over the installed catalog and can be undone.',
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          _Heading(es ? 'Correcciones pendientes' : 'Pending corrections'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _Stat(
                        label: es ? 'Editados' : 'Edited',
                        value: o.edits.length),
                    _Stat(
                        label: es ? 'Eliminados' : 'Deleted',
                        value: o.deleted.length),
                    _Stat(
                        label: es ? 'Fusionados' : 'Merged',
                        value: o.mergedInto.length),
                  ],
                ),
                if (!o.isEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _confirmDiscard(context),
                      icon: const Icon(Icons.restart_alt, size: 17),
                      label: Text(es
                          ? 'Descartar todas'
                          : 'Discard all'),
                      style: TextButton.styleFrom(
                          foregroundColor: AppTheme.racingRed),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 22),
          _Heading(es ? 'Editar el catálogo' : 'Edit the catalog'),
          _Tile(
            icon: Icons.edit_note,
            title: es ? 'Editor de registros' : 'Record editor',
            subtitle: es
                ? 'Rejilla con fotos: corregir campos, cambiar imágenes, eliminar, y seleccionar varios para fusionarlos.'
                : 'A photo grid: fix fields, change images, delete, and select several to merge them.',
            onTap: () => _push(context, const DevRecordsScreen()),
          ),
          if (o.deleted.isNotEmpty || o.mergedInto.isNotEmpty)
            _Tile(
              icon: Icons.visibility_off_outlined,
              title: es
                  ? 'Eliminados y fusionados'
                  : 'Deleted and merged',
              subtitle: es
                  ? 'Ver los registros que quitaste del catálogo y devolver cualquiera.'
                  : 'Review the records you removed and put any of them back.',
              onTap: () => _push(context, const DevHiddenScreen()),
            ),
          _Tile(
            icon: Icons.merge,
            title: es ? 'Buscar duplicados' : 'Find duplicates',
            subtitle: es
                ? 'Agrupa los que parecen el mismo producto y los abre en el editor ya seleccionados.'
                : 'Groups records that look like one product and opens them in the editor, pre-ticked.',
            trailing: _DuplicateBadge(),
            onTap: () => _push(context, const DevDuplicatesScreen()),
          ),

          const SizedBox(height: 22),
          _Heading(es ? 'Imágenes' : 'Images'),
          SwitchListTile(
            value: dev.cropOnImport,
            onChanged: dev.setCropOnImport,
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppTheme.racingRed,
            title: Text(
              es ? 'Recortar al importar' : 'Crop on import',
              style:
                  const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              es
                  ? 'Abre el recortador después de elegir o descargar una foto. La mayoría de resultados de internet son la caja, no el coche.'
                  : 'Opens the cropper after a photo is picked or downloaded. Most web results show the package, not the car.',
              style: TextStyle(fontSize: 11.5, height: 1.35, color: dim),
            ),
          ),

          const SizedBox(height: 22),
          _Heading(es ? 'Publicar' : 'Publish'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              es
                  ? 'Las correcciones y las fotos que cambies viajan juntas. Tras aplicarlas con la tubería, entran en la siguiente build para todos.'
                  : 'Corrections and any photos you change travel together. Once the pipeline applies them, they land in the next build for everyone.',
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.55)),
            ),
          ),
          _Tile(
            icon: Icons.cloud_upload_outlined,
            title: es ? 'Subir al repositorio' : 'Push to the repository',
            subtitle: dev.hasToken
                ? '${dev.target.label} · ${es ? 'token guardado' : 'token saved'}'
                : '${dev.target.label} · ${es ? 'falta el token' : 'token missing'}',
            onTap: () => _push(context, const DevGitHubScreen()),
          ),

          const SizedBox(height: 30),
          OutlinedButton.icon(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await state.dev.setUnlocked(false);
              navigator.pop();
            },
            icon: const Icon(Icons.lock_outline, size: 18),
            label: Text(es
                ? 'Salir del modo desarrollador'
                : 'Leave developer mode'),
          ),
          const SizedBox(height: 8),
          Text(
            es
                ? 'Al salir se borra el token guardado. Las correcciones se conservan.'
                : 'Leaving deletes the saved token. The corrections are kept.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: dim),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget screen) {
    final state = context.read<AppState>();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: screen,
      ),
    ));
  }

  Future<void> _confirmDiscard(BuildContext context) async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(es
            ? '¿Descartar las correcciones?'
            : 'Discard the corrections?'),
        content: Text(
          es
              ? 'El catálogo vuelve exactamente a como se instaló: ${state.overlay.changeCount} cambios se pierden. Los autos que añadiste y tus fotos no se tocan.'
              : 'The catalog returns to exactly how it was installed: ${state.overlay.changeCount} changes are lost. Cars you added and your photos are untouched.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(es ? 'Cancelar' : 'Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.racingRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(es ? 'Descartar' : 'Discard'),
          ),
        ],
      ),
    );
    if (ok == true) await state.clearOverlay();
  }
}

/// How many duplicate groups are waiting, computed lazily.
///
/// A badge rather than a number in the subtitle, because the scan costs a few
/// passes over the catalog and doing it on every rebuild of the menu would be
/// paying for a number nobody is reading yet.
class _DuplicateBadge extends StatefulWidget {
  @override
  State<_DuplicateBadge> createState() => _DuplicateBadgeState();
}

class _DuplicateBadgeState extends State<_DuplicateBadge> {
  int? _count;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      final dismissed = state.dev.dismissedDuplicates;
      final n = DuplicateFinder.scan(state.catalog.bundled)
          .where((g) => !dismissed.contains(g.key))
          .length;
      if (mounted) setState(() => _count = n);
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = _count;
    if (count == null || count == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.pistonGold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$count',
          style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.pistonGold)),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text,
            style:
                const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
      );
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text('$value',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: value == 0
                      ? Colors.white.withValues(alpha: 0.35)
                      : AppTheme.pistonGold,
                )),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.55))),
          ],
        ),
      );
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(icon, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Colors.white.withValues(alpha: 0.55))),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                  Icon(Icons.chevron_right,
                      color: Colors.white.withValues(alpha: 0.35)),
                ],
              ),
            ),
          ),
        ),
      );
}
