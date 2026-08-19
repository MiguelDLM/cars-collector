import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';

/// Photo-forward grid card sized for a phone.
///
/// The photo gets most of the cell because identifying a casting visually is
/// the whole point of the app; the metadata below it is trimmed to what tells
/// two variants apart at a glance.
class ReleaseCard extends StatelessWidget {
  final Release release;
  final VoidCallback onTap;

  const ReleaseCard({super.key, required this.release, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    // Rebuild only this card's badge when ownership changes, not the whole grid.
    final owned = context.select<AppState, bool>((s) => s.isOwned(release.id));
    final accent = AppTheme.forCollection(release.collectionType);
    final rarityColor = AppTheme.forRarity(release.rarity);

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
                  _Photo(release: release),
                  if (rarityColor != Colors.transparent)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _Pill(
                        label: release.rarity.toUpperCase(),
                        color: rarityColor,
                      ),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: _OwnButton(
                      owned: owned,
                      onPressed: () => state.toggleOwned(release.id),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: accent, width: 2.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    release.name(context.select<AppState, String>((s) => s.lang)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${release.year}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                      if (release.code.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            release.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.55),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  final Release release;
  const _Photo({required this.release});

  @override
  Widget build(BuildContext context) {
    if (!release.hasPhoto) return const _NoPhoto();
    // cacheWidth decodes at grid size instead of full resolution, which is what
    // keeps memory flat while scrolling thousands of cells on a phone.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      release.assetPath,
      fit: BoxFit.contain,
      cacheWidth: (220 * dpr).round(),
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const _NoPhoto(),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white.withValues(alpha: 0.03),
      child: Center(
        child: Icon(
          Icons.no_photography_outlined,
          color: Colors.white.withValues(alpha: 0.18),
          size: 30,
        ),
      ),
    );
  }
}

class _OwnButton extends StatelessWidget {
  final bool owned;
  final VoidCallback onPressed;
  const _OwnButton({required this.owned, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Padding(
          // Padding brings the tap target to 44dp without enlarging the glyph.
          padding: const EdgeInsets.all(10),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: owned ? Colors.green.shade600 : Colors.black54,
              border: Border.all(
                color: owned ? Colors.green.shade300 : Colors.white38,
                width: 1.5,
              ),
            ),
            child: Icon(
              owned ? Icons.check : Icons.add,
              size: 15,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  const _Pill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: Colors.black,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
