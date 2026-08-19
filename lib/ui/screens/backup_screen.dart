import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/app_state.dart';
import '../../data/import_service.dart';
import '../theme/app_theme.dart';
import 'restore_confirm_dialog.dart';

/// Copies of the collection, out and back in.
///
/// Three exports rather than one, because they answer different questions.
/// The spreadsheet is for reading, the backup is for keeping, and the bundle
/// is for feeding the collector's additions back into the shipped catalog.
///
/// The restore is the same road travelled backwards, and it is destructive:
/// it makes the device match the backup, which means discarding whatever it
/// held instead. That asymmetry is why the exports are one tap and the restore
/// is a tap, a summary of what changes, and a confirmation.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

enum _Kind { csv, backup, contribution }

class _BackupScreenState extends State<BackupScreen> {
  /// Which export is being built, so only its tile shows a spinner. The
  /// catalog bundle reads every detail record and every photo off disk, which
  /// is long enough that an unmarked tap reads as the app having ignored it.
  _Kind? _busy;

  bool _reading = false;
  bool _restoring = false;

  Future<void> _run(_Kind kind) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final es = state.isEs;
    setState(() => _busy = kind);

    try {
      final exporter = await state.exporter();
      final result = switch (kind) {
        _Kind.csv => await exporter.writeCollectionCsv(),
        _Kind.backup => await exporter.writeCollectionJson(),
        _Kind.contribution => await exporter.writeContributionZip(),
      };
      if (!mounted) return;
      setState(() => _busy = null);

      final name = result.file.uri.pathSegments.last;
      await Share.shareXFiles(
        [XFile(result.file.path)],
        subject: name,
        text: result.description,
      );
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text('$name · ${result.readableSize}'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = null);
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppTheme.racingRed,
        content: Text(es ? 'No se pudo exportar: $e' : 'Export failed: $e'),
      ));
    }
  }

  /// Pick a file, read it, show what it would do, and only then write.
  ///
  /// Nothing touches the store until the collector has seen the counts and
  /// agreed, so a wrong file picked by accident costs a tap to dismiss rather
  /// than the collection.
  Future<void> _restore() async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final es = state.isEs;

    final picked = await FilePicker.platform.pickFiles(
      // Deliberately not filtered by extension: Android's document picker
      // hides files whose MIME type it cannot guess, and a .json shared out of
      // one app and back into another regularly arrives as octet-stream.
      type: FileType.any,
      withData: false,
    );
    final path = picked?.files.single.path;
    if (path == null) return;

    setState(() => _reading = true);
    ImportPreview preview;
    try {
      preview = await ImportService().read(File(path));
    } on ImportException catch (e) {
      if (!mounted) return;
      setState(() => _reading = false);
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppTheme.racingRed,
        content: Text(e.message(es)),
      ));
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _reading = false);
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppTheme.racingRed,
        content: Text(es ? 'No se pudo leer el archivo' : 'Could not read the file'),
      ));
      return;
    }
    if (!mounted) return;
    setState(() => _reading = false);

    final confirmed = await showRestoreConfirmDialog(
      context,
      preview: preview,
      current: state.currentTotals,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _restoring = true);
    try {
      await state.restore(preview);
      if (!mounted) return;
      setState(() => _restoring = false);
      messenger.showSnackBar(SnackBar(
        content: Text(es
            ? 'Restaurado: ${preview.owned.length} en propiedad, '
                '${preview.customs.length} propios'
            : 'Restored: ${preview.owned.length} owned, '
                '${preview.customs.length} custom'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _restoring = false);
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppTheme.racingRed,
        content: Text(es ? 'Falló la restauración: $e' : 'Restore failed: $e'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final empty = !state.hasAnythingToExport;

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Exportar e importar' : 'Export and import'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            es
                ? 'Los archivos se generan en el momento y se pasan al menú de compartir. Nada sale del dispositivo hasta que tú elijas a dónde mandarlo.'
                : 'Files are generated on the spot and handed to the share sheet. Nothing leaves the device until you pick where it goes.',
            style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Colors.white.withValues(alpha: 0.6)),
          ),
          if (empty) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.pistonGold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppTheme.pistonGold.withValues(alpha: 0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: AppTheme.pistonGold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      es
                          ? 'Todavía no has marcado nada ni añadido coches propios. Los archivos saldrían vacíos.'
                          : 'You have not marked anything or added any cars yet. The files would come out empty.',
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          _SectionLabel(es ? 'Mi colección' : 'My collection'),
          _ExportTile(
            icon: Icons.table_chart_outlined,
            title: es ? 'Hoja de cálculo (CSV)' : 'Spreadsheet (CSV)',
            body: es
                ? 'Una fila por coche que tienes o deseas, con precio, tienda, fecha y nota. Se abre en Excel o Google Sheets.'
                : 'One row per car you own or want, with price, shop, date and note. Opens in Excel or Google Sheets.',
            meta: es
                ? '${state.ownedCount + state.wishlistCount} filas'
                : '${state.ownedCount + state.wishlistCount} rows',
            busy: _busy == _Kind.csv,
            enabled: _busy == null,
            onTap: () => _run(_Kind.csv),
          ),
          _ExportTile(
            icon: Icons.backup_outlined,
            title: es ? 'Copia de seguridad (JSON)' : 'Backup (JSON)',
            body: es
                ? 'Todo tu estado: lo que tienes, lo que deseas, los datos de compra y tus coches propios. Guarda los nombres junto a los ids, para que siga siendo legible aunque el catálogo se renumere.'
                : 'Your whole state: owned, wishlist, purchase details and your own cars. Keeps names alongside ids, so it stays readable even if the catalog renumbers.',
            meta: es
                ? '${state.ownedCount} · ${state.customCount} propios'
                : '${state.ownedCount} · ${state.customCount} custom',
            busy: _busy == _Kind.backup,
            enabled: _busy == null,
            onTap: () => _run(_Kind.backup),
          ),
          const SizedBox(height: 20),
          _SectionLabel(es ? 'Para el catálogo' : 'For the catalog'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              es
                  ? 'Los coches que añades y las fotos que reemplazas son correcciones al catálogo. Este paquete las saca para poder devolverlas a la tubería de datos y publicarlas en la siguiente versión.'
                  : 'The cars you add and the photos you replace are corrections to the catalog. This bundle extracts them so they can go back into the data pipeline and ship in the next release.',
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: Colors.white.withValues(alpha: 0.5)),
            ),
          ),
          _ExportTile(
            icon: Icons.folder_zip_outlined,
            title: es ? 'Aportación al catálogo (ZIP)' : 'Catalog bundle (ZIP)',
            body: es
                ? 'El catálogo completo sin comprimir, tus coches propios y las fotos que reemplazaste — con los bytes de cada imagen, no solo los nombres.'
                : 'The full uncompacted catalog, your own cars, and the photos you replaced — with each image\'s bytes, not just its filename.',
            meta: es
                ? '${state.bundledCount} modelos · ${state.replacedPhotoCount} fotos'
                : '${state.bundledCount} models · ${state.replacedPhotoCount} photos',
            accent: AppTheme.customAccent,
            busy: _busy == _Kind.contribution,
            enabled: _busy == null,
            onTap: () => _run(_Kind.contribution),
          ),
          const SizedBox(height: 16),
          Text(
            es
                ? 'Se procesa con: python3 tools/import_contribution.py <archivo.zip>'
                : 'Consumed by: python3 tools/import_contribution.py <file.zip>',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: Colors.white.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 28),
          const Divider(height: 32),
          _SectionLabel(es ? 'Restaurar' : 'Restore'),
          _RestoreTile(
            busy: _reading || _restoring,
            label: _restoring
                ? (es ? 'Restaurando…' : 'Restoring…')
                : _reading
                    ? (es ? 'Leyendo el archivo…' : 'Reading the file…')
                    : (es
                        ? 'Restaurar desde una copia'
                        : 'Restore from a backup'),
            body: es
                ? 'Acepta un .json o un .zip de los que exporta esta app. Solo el zip trae las fotos: la copia en JSON guarda sus nombres, no las imágenes.'
                : 'Takes a .json or a .zip exported by this app. Only the zip carries photos: the JSON backup stores their names, not the images.',
            onTap: (_reading || _restoring) ? null : _restore,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.racingRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: AppTheme.racingRed.withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 19, color: AppTheme.racingRed),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    es
                        ? 'Restaurar reemplaza tu colección entera: lo que tengas ahora se borra, incluidos tus coches propios y tus fotos. Verás qué cambia y tendrás que confirmarlo antes de que se escriba nada.'
                        : 'Restoring replaces your whole collection: whatever you have now is erased, including your own cars and photos. You will see what changes and confirm before anything is written.',
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            es
                ? 'Si no estás seguro, exporta primero una copia de lo que tienes ahora.'
                : 'If in doubt, export a backup of what you have now first.',
            style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.45)),
          ),
        ],
      ),
    );
  }
}

/// The way in. Styled apart from the export tiles because it writes rather
/// than reads.
class _RestoreTile extends StatelessWidget {
  final String label;
  final String body;
  final bool busy;
  final VoidCallback? onTap;

  const _RestoreTile({
    required this.label,
    required this.body,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: busy
                      ? const CircularProgressIndicator(
                          strokeWidth: 2.2, color: AppTheme.racingRed)
                      : const Icon(Icons.settings_backup_restore,
                          size: 22, color: AppTheme.racingRed),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: Colors.white.withValues(alpha: 0.6)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: Colors.white.withValues(alpha: 0.5),
          ),
        ),
      );
}

class _ExportTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String meta;
  final Color accent;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  const _ExportTile({
    required this.icon,
    required this.title,
    required this.body,
    required this.meta,
    this.accent = AppTheme.mainlineAccent,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Opacity(
            opacity: enabled || busy ? 1 : 0.5,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: busy
                        ? CircularProgressIndicator(
                            strokeWidth: 2.2, color: accent)
                        : Icon(icon, size: 22, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 14.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          body,
                          style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: Colors.white.withValues(alpha: 0.6)),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            meta,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
