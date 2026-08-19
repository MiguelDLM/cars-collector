import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/release.dart';

/// The picture for a release, wherever it comes from.
///
/// Resolution order is collector first, catalog second: a photo the user
/// supplied always wins, because the only reason to supply one is that the
/// shipped photo was wrong or missing. Custom cars have no shipped photo at
/// all, so for them this is the only source.
///
/// Everything that draws a die-cast goes through here, so replacing a photo
/// updates the grid, the detail sheet, the versions list and the same-casting
/// strip at once.
class ReleasePhoto extends StatelessWidget {
  final Release release;

  /// Decode width in logical pixels. Passing the size actually drawn is what
  /// keeps a grid of thousands of cells flat in memory.
  final double? decodeWidth;

  final BoxFit fit;
  final Widget? placeholder;

  const ReleasePhoto({
    super.key,
    required this.release,
    this.decodeWidth,
    this.fit = BoxFit.contain,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    // Watch only this release's override, so replacing one photo does not
    // rebuild every card in the grid.
    final userPath =
        context.select<AppState, String?>((s) => s.photoPathFor(release.id));

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth =
        decodeWidth == null ? null : (decodeWidth! * dpr).round();

    if (userPath != null) {
      return Image.file(
        File(userPath),
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.medium,
        // A file can vanish underneath us -- an OS cleanup, a restore from a
        // backup that skipped it. Fall through to the catalog photo rather
        // than showing a broken cell.
        errorBuilder: (_, __, ___) => _catalogPhoto(cacheWidth),
      );
    }
    return _catalogPhoto(cacheWidth);
  }

  Widget _catalogPhoto(int? cacheWidth) {
    if (!release.hasPhoto) return _fallback;
    return Image.asset(
      release.assetPath,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => _fallback,
    );
  }

  Widget get _fallback => placeholder ?? const NoPhotoPlaceholder();
}

class NoPhotoPlaceholder extends StatelessWidget {
  final double iconSize;
  const NoPhotoPlaceholder({super.key, this.iconSize = 30});

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white.withValues(alpha: 0.03),
        child: Center(
          child: Icon(
            Icons.no_photography_outlined,
            color: Colors.white.withValues(alpha: 0.18),
            size: iconSize,
          ),
        ),
      );
}
