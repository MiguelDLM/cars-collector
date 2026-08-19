import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/catalog_entry.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';

/// Detail as a draggable bottom sheet rather than a pushed route: it keeps the
/// grid visible behind, and swiping it away is a one-thumb gesture where
/// reaching a back button at the top of a tall phone is not.
Future<void> showReleaseDetail(BuildContext context, CatalogEntry entry) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceRaised,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: context.read<AppState>(),
      child: _ReleaseDetailSheet(entry: entry),
    ),
  );
}

class _ReleaseDetailSheet extends StatelessWidget {
  final CatalogEntry entry;
  const _ReleaseDetailSheet({required this.entry});

  Release get release => entry.representative;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final accent = AppTheme.forCollection(release.collectionType);
    final owned = state.isOwned(release.id);
    final wished = state.isWishlisted(release.id);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.95,
      builder: (_, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          if (release.hasPhoto)
            Container(
              height: 210,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Image.asset(
                release.assetPath,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            )
          else
            Container(
              height: 130,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.no_photography_outlined,
                        color: Colors.white.withValues(alpha: 0.25), size: 30),
                    const SizedBox(height: 8),
                    Text(
                      es
                          ? 'Sin foto verificada del juguete'
                          : 'No verified toy photo yet',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.45)),
                    ),
                  ],
                ),
              ),
            ),
          Text(
            release.name(state.lang),
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, height: 1.2),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Tag(release.collectionType, accent),
              _Tag('${release.year}', Colors.white24),
              if (release.rarity != 'Standard')
                _Tag(release.rarity, AppTheme.forRarity(release.rarity)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: owned ? Icons.check_circle : Icons.add_circle_outline,
                  label: owned
                      ? (es ? 'La tengo' : 'Owned')
                      : (es ? 'Marcar como mía' : 'Mark as owned'),
                  color: owned ? Colors.green.shade600 : AppTheme.surfaceCard,
                  onPressed: () => state.toggleOwned(release.id),
                ),
              ),
              const SizedBox(width: 10),
              _IconAction(
                icon: wished ? Icons.favorite : Icons.favorite_border,
                color: wished ? AppTheme.racingRed : AppTheme.surfaceCard,
                onPressed: () => state.toggleWishlisted(release.id),
              ),
            ],
          ),
          const SizedBox(height: 22),
          FutureBuilder<ReleaseDetail?>(
            future: state.detail(release.id),
            builder: (context, snap) {
              final d = snap.data;
              final description = d?.description(state.lang) ?? '';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (description.isNotEmpty) ...[
                    Text(
                      description,
                      style: TextStyle(
                        height: 1.5,
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  _SpecTable(rows: [
                    if (release.code.isNotEmpty)
                      (es ? 'Código' : 'Code', release.code),
                    if (d?.packagingCode.isNotEmpty ?? false)
                      (es ? 'Empaque' : 'Packaging', d!.packagingCode),
                    if (d?.stampCode.isNotEmpty ?? false)
                      (es ? 'Sello' : 'Stamp', d!.stampCode),
                    if (release.blindBagCode.isNotEmpty)
                      (es ? 'Bolsa sorpresa' : 'Blind bag',
                          release.blindBagCode),
                    if (d?.seriesNumber.isNotEmpty ?? false)
                      (es ? 'Serie' : 'Series', d!.seriesNumber),
                    if (d?.releaseDate.isNotEmpty ?? false)
                      (es ? 'Lanzamiento' : 'Released', d!.releaseDate),
                    if (release.movie.isNotEmpty)
                      (es ? 'Película' : 'Film', release.movie),
                    if (release.castingName.isNotEmpty)
                      (es ? 'Molde' : 'Casting', release.castingName),
                  ]),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          if (entry.isGroup) _GroupMembers(entry: entry),
          const SizedBox(height: 22),
          _SameCasting(release: release),
        ],
      ),
    );
  }
}

/// The releases this card folded together, each tickable on its own.
///
/// This is what keeps the levels honest: Beginner collapses the browse list but
/// never removes a release from the app, so a collector can still record that
/// they own the Dinoco deco specifically.
class _GroupMembers extends StatelessWidget {
  final CatalogEntry entry;
  const _GroupMembers({required this.entry});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final owned = state.ownedIn(entry);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              es ? 'Versiones' : 'Versions',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              '$owned / ${entry.count}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: owned == entry.count
                    ? Colors.green.shade400
                    : Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          es
              ? 'Marca las que tengas. Cambia de nivel en Perfil para verlas por separado en el catálogo.'
              : 'Tick the ones you own. Change level in Profile to browse them separately.',
          style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: Colors.white.withValues(alpha: 0.45)),
        ),
        const SizedBox(height: 10),
        for (final r in entry.members)
          _MemberRow(release: r, isOwned: state.isOwned(r.id)),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  final Release release;
  final bool isOwned;
  const _MemberRow({required this.release, required this.isOwned});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final accent = AppTheme.forCollection(release.collectionType);

    return InkWell(
      onTap: () => state.toggleOwned(release.id),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 38,
              child: release.hasPhoto
                  ? Image.asset(release.assetPath,
                      fit: BoxFit.contain, cacheWidth: 110)
                  : Icon(Icons.directions_car,
                      color: Colors.white.withValues(alpha: 0.2), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    release.name(state.lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        '${release.year}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accent),
                      ),
                      if (release.code.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            release.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isOwned ? Icons.check_circle : Icons.circle_outlined,
              size: 22,
              color: isOwned
                  ? Colors.green.shade500
                  : Colors.white.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }
}

/// Other releases pressed from the same metal mold. This is how a collector
/// spots that two differently-named cars are physically the same casting.
class _SameCasting extends StatelessWidget {
  final Release release;
  const _SameCasting({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final siblings = state.catalog.sameCasting(release);
    if (siblings.isEmpty) return const SizedBox.shrink();
    final es = state.isEs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${es ? 'Mismo molde' : 'Same casting'} · ${siblings.length}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          release.castingName,
          style: TextStyle(
              fontSize: 12, color: Colors.white.withValues(alpha: 0.5)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: siblings.length > 20 ? 20 : siblings.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final s = siblings[i];
              return SizedBox(
                width: 88,
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: s.hasPhoto
                            ? Image.asset(s.assetPath,
                                fit: BoxFit.contain, cacheWidth: 176)
                            : const Icon(Icons.directions_car,
                                color: Colors.white24),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.name(state.lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SpecTable extends StatelessWidget {
  final List<(String, String)> rows;
  const _SpecTable({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 108,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.22),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style:
                const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          minimumSize: const Size.fromHeight(50),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      );
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  const _IconAction({
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 56,
        height: 50,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            padding: EdgeInsets.zero,
          ),
          onPressed: onPressed,
          child: Icon(icon, size: 21),
        ),
      );
}
