import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/catalog_entry.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';

/// Photo-forward grid card sized for a phone.
///
/// The photo gets most of the cell because identifying a casting visually is
/// the whole point of the app; the metadata below it is trimmed to what tells
/// two variants apart at a glance.
class ReleaseCard extends StatelessWidget {
  final CatalogEntry entry;
  final VoidCallback onTap;

  const ReleaseCard({super.key, required this.entry, required this.onTap});

  Release get release => entry.representative;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    // Rebuild only this card's badge when ownership changes, not the whole grid.
    final ownedCount =
        context.select<AppState, int>((s) => s.ownedIn(entry));
    final owned = ownedCount > 0 && ownedCount == entry.count;
    final partial = ownedCount > 0 && !owned;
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
                      partial: partial,
                      // On a grouped card the button marks the representative;
                      // the sheet is where individual members get ticked off.
                      onPressed: () => state.toggleOwned(release.id),
                    ),
                  ),
                  if (entry.isGroup)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: _CountBadge(
                        owned: ownedCount,
                        total: entry.count,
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
                        entry.isGroup && entry.earliestYear != entry.latestYear
                            ? '${entry.earliestYear}–${entry.latestYear}'
                            : '${release.year}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.isGroup
                              ? entry.collectionTypes.length > 1
                                  ? '${entry.collectionTypes.length} líneas'
                                  : entry.collectionTypes.first
                              : release.code,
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

class _CountBadge extends StatelessWidget {
  final int owned;
  final int total;
  const _CountBadge({required this.owned, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.layers_outlined,
              size: 11, color: Colors.white.withValues(alpha: 0.8)),
          const SizedBox(width: 4),
          Text(
            owned > 0 ? '$owned/$total' : '$total',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnButton extends StatelessWidget {
  final bool owned;
  final bool partial;
  final VoidCallback onPressed;
  const _OwnButton({
    required this.owned,
    this.partial = false,
    required this.onPressed,
  });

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
              color: owned
                  ? Colors.green.shade600
                  : partial
                      ? Colors.amber.shade800
                      : Colors.black54,
              border: Border.all(
                color: owned
                    ? Colors.green.shade300
                    : partial
                        ? Colors.amber.shade400
                        : Colors.white38,
                width: 1.5,
              ),
            ),
            child: Icon(
              owned
                  ? Icons.check
                  : partial
                      ? Icons.remove
                      : Icons.add,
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
