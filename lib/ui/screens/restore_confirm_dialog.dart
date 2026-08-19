import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/import_service.dart';
import '../theme/app_theme.dart';

/// The point of no return, stated in numbers.
///
/// A restore replaces rather than merges, so agreeing to it means agreeing to
/// lose whatever is on the device. "Are you sure?" does not give anyone what
/// they need to answer that; the counts on both sides do. The two columns are
/// deliberately literal -- this many go, this many arrive -- because the same
/// dialog has to read correctly whether the backup is bigger than the current
/// collection or very much smaller.
Future<bool?> showRestoreConfirmDialog(
  BuildContext context, {
  required ImportPreview preview,
  required Map<String, int> current,
}) {
  final es = context.read<AppState>().isEs;

  return showDialog<bool>(
    context: context,
    // A stray tap outside must not be able to answer this one.
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceRaised,
      icon: const Icon(Icons.warning_amber_rounded,
          color: AppTheme.racingRed, size: 32),
      title: Text(
        es ? '¿Reemplazar tu colección?' : 'Replace your collection?',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              es
                  ? 'Esto no combina las dos colecciones. Todo lo que tienes ahora se borra y se sustituye por lo que trae la copia.'
                  : 'This does not merge the two collections. Everything you have now is erased and replaced by what the backup holds.',
              style: const TextStyle(fontSize: 13.5, height: 1.45),
            ),
            const SizedBox(height: 16),
            _Comparison(
              rows: [
                (
                  es ? 'En propiedad' : 'Owned',
                  current['owned'] ?? 0,
                  preview.owned.length
                ),
                (
                  es ? 'Deseados' : 'Wishlist',
                  current['wishlist'] ?? 0,
                  preview.wishlist.length
                ),
                (
                  es ? 'Coches propios' : 'Custom cars',
                  current['custom'] ?? 0,
                  preview.customs.length
                ),
                (
                  es ? 'Con datos de compra' : 'With purchase data',
                  current['items'] ?? 0,
                  preview.items.length
                ),
                (
                  es ? 'Fotos propias' : 'Your photos',
                  current['photos'] ?? 0,
                  preview.photos.length
                ),
              ],
              es: es,
            ),
            if (preview.droppedPhotos > 0) ...[
              const SizedBox(height: 14),
              _Note(
                icon: Icons.image_not_supported_outlined,
                text: es
                    ? 'La copia menciona ${preview.droppedPhotos} foto(s) tuyas pero no las incluye — un .json guarda los nombres, no las imágenes. Esas tarjetas volverán a la foto del catálogo. Para recuperarlas, restaura desde el .zip.'
                    : 'The backup names ${preview.droppedPhotos} of your photos but does not include them — a .json stores names, not images. Those cards will fall back to the catalog photo. Restore from the .zip to get them back.',
              ),
            ],
            if (preview.isEmpty) ...[
              const SizedBox(height: 14),
              _Note(
                icon: Icons.error_outline,
                danger: true,
                text: es
                    ? 'La copia está vacía. Continuar dejaría tu colección en blanco.'
                    : 'The backup is empty. Continuing would leave your collection blank.',
              ),
            ],
            const SizedBox(height: 14),
            Text(
              _source(preview, es),
              style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.45)),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(es ? 'Cancelar' : 'Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.racingRed,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            es ? 'Borrar y reemplazar' : 'Erase and replace',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

/// Where the file came from, so a collector with several backups can tell
/// which one they just picked before overwriting anything with it.
String _source(ImportPreview preview, bool es) {
  final when = preview.exportedAt;
  final date = when == null || when.length < 10
      ? null
      : '${when.substring(8, 10)}/${when.substring(5, 7)}/${when.substring(0, 4)}';
  final parts = [
    preview.sourceName,
    if (date != null) (es ? 'del $date' : 'from $date'),
    if (preview.appVersion != null) 'v${preview.appVersion}',
  ];
  return parts.join(' · ');
}

class _Comparison extends StatelessWidget {
  final List<(String, int, int)> rows;
  final bool es;
  const _Comparison({required this.rows, required this.es});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Spacer(),
              SizedBox(
                width: 62,
                child: Text(
                  es ? 'Ahora' : 'Now',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Colors.white.withValues(alpha: 0.45)),
                ),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  es ? 'DESPUÉS' : 'AFTER',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.pistonGold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (label, now, after) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                  SizedBox(
                    width: 62,
                    child: Text(
                      '$now',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        // Struck through where the number drops: that is the
                        // part a collector needs to catch before agreeing.
                        decoration: after < now
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        decorationColor: AppTheme.racingRed,
                        color: Colors.white.withValues(alpha: 0.55),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '$after',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: after < now
                            ? AppTheme.racingRed
                            : after > now
                                ? AppTheme.ownedGreenBright
                                : Colors.white,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool danger;
  const _Note({required this.icon, required this.text, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppTheme.racingRed : AppTheme.pistonGold;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 12, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
