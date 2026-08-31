import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import 'photo_crop_screen.dart';
import 'photo_search_screen.dart';

/// Where a replacement photo can come from.
///
/// The catalog's photo rule is strict on purpose -- it would rather ship no
/// photo than the wrong one -- which leaves gaps, and matching by name still
/// occasionally lands a Mini Racer's picture on a mainline card. This is the
/// escape hatch: the collector holds the actual toy, so they are the better
/// authority.
Future<void> showPhotoSourceSheet(BuildContext context, Release release) {
  // Resolved before the sheet opens: reading it inside the builder would look
  // up through the calling widget's context on every rebuild, which throws
  // once that widget has been deactivated.
  final state = context.read<AppState>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceRaised,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: _PhotoSourceSheet(release: release),
    ),
  );
}

class _PhotoSourceSheet extends StatelessWidget {
  final Release release;
  const _PhotoSourceSheet({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final hasOverride = state.hasPhotoOverride(release.id);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              es ? 'Cambiar foto' : 'Change photo',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              es
                  ? 'La foto que elijas se guarda en tu dispositivo y sustituye a la del catálogo.'
                  : 'The photo you pick is stored on your device and replaces the catalog one.',
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: Colors.white.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 18),
            _SourceTile(
              icon: Icons.photo_library_outlined,
              label: es ? 'Elegir de la galería' : 'Choose from gallery',
              onTap: () => _pick(context, ImageSource.gallery),
            ),
            _SourceTile(
              icon: Icons.photo_camera_outlined,
              label: es ? 'Tomar una foto' : 'Take a photo',
              onTap: () => _pick(context, ImageSource.camera),
            ),
            _SourceTile(
              icon: Icons.travel_explore,
              label: es ? 'Buscar en internet' : 'Search the web',
              subtitle: es
                  ? 'Resultados de tiendas y coleccionistas'
                  : 'Results from shops and collectors',
              onTap: () {
                // Captured before the pop: closing this sheet deactivates the
                // context, and reading either off it afterwards throws.
                final navigator = Navigator.of(context);
                final appState = context.read<AppState>();
                navigator.pop();
                navigator.push(MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider<AppState>.value(
                    value: appState,
                    child: PhotoSearchScreen(release: release),
                  ),
                ));
              },
            ),
            if (hasOverride)
              _SourceTile(
                icon: Icons.restore,
                label: release.hasPhoto
                    ? (es ? 'Restaurar la del catálogo' : 'Restore catalog photo')
                    : (es ? 'Quitar la foto' : 'Remove photo'),
                danger: true,
                onTap: () async {
                  await context.read<AppState>().clearPhotoOverride(release.id);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    // Captured before the sheet closes. Popping deactivates this context, and
    // the cropper needs a navigator to push onto afterwards.
    final navigator = Navigator.of(context);
    final es = state.isEs;
    Navigator.pop(context);
    try {
      // Downscaling at pick time keeps a 12 MP camera shot from becoming a
      // 5 MB file in app storage for a card drawn 200 px wide.
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;
      if (!state.dev.cropOnImport) {
        await state.setPhotoFromFile(release.id, picked.path);
        return;
      }
      // Read into memory only on the cropping path: the plain path hands the
      // picker's file straight to the photo store, which copies it without
      // ever holding the whole image at once.
      final bytes = await picked.readAsBytes();
      final cropped = await navigator.push<List<int>>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PhotoCropScreen(
          bytes: bytes,
          title: release.name(state.lang),
          es: es,
        ),
      ));
      if (cropped == null) return;
      // The picker re-encodes to JPEG at imageQuality 85 and so does the
      // cropper, so the stored file is a JPEG either way.
      await state.setPhotoBytes(release.id, cropped, extension: 'jpg');
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(es ? 'No se pudo abrir la imagen' : 'Could not open image'),
      ));
    }
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final bool danger;
  final VoidCallback onTap;

  const _SourceTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.danger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppTheme.racingRed : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: color)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.45)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
