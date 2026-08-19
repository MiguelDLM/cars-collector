import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/catalog_entry.dart';
import '../../models/collection_item.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import '../widgets/release_photo.dart';
import 'collection_item_form.dart';
import 'custom_release_form.dart';
import 'photo_source_sheet.dart';

/// Detail as a draggable bottom sheet rather than a pushed route: it keeps the
/// grid visible behind, and swiping it away is a one-thumb gesture where
/// reaching a back button at the top of a tall phone is not.
Future<void> showReleaseDetail(BuildContext context, CatalogEntry entry) {
  // Read eagerly: the builder re-runs on every rebuild of the sheet, and the
  // grid cell that opened it can be scrolled out of the viewport and
  // deactivated by then, which makes a lookup through its context throw.
  final state = context.read<AppState>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceRaised,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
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
    final accent = release.isCustom
        ? AppTheme.customAccent
        : AppTheme.forCollection(release.collectionType);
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
          _DetailPhoto(release: release),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  release.name(state.lang),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, height: 1.2),
                ),
              ),
              // Only a hand-typed car is editable; the catalog's own records
              // are rebuilt from the pipeline and would lose any edit.
              if (release.isCustom)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: es ? 'Editar' : 'Edit',
                  onPressed: () {
                    final custom = state.customById(release.id);
                    if (custom == null) return;
                    // Grab the navigator before popping: closing the sheet
                    // deactivates this context, so it cannot be used to push
                    // afterwards. The sheet has to close first, because
                    // editing can delete the car and would leave the sheet
                    // showing a record that no longer exists.
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    navigator.push(MaterialPageRoute(
                      builder: (_) => ChangeNotifierProvider<AppState>.value(
                        value: state,
                        child: CustomReleaseForm(existing: custom),
                      ),
                    ));
                  },
                ),
            ],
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
                  color: owned ? AppTheme.ownedGreen : AppTheme.surfaceCard,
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
          const SizedBox(height: 18),
          _MyCopy(release: release),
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

/// The hero photo, with the door to replacing it.
///
/// The replace affordance sits on the picture itself rather than in a menu:
/// the moment a collector wants it is the moment they are looking at a photo
/// that shows the wrong car.
class _DetailPhoto extends StatelessWidget {
  final Release release;
  const _DetailPhoto({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final overridden = state.hasPhotoOverride(release.id);
    final hasAny = overridden || release.hasPhoto;

    return Container(
      height: hasAny ? 210 : 150,
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasAny)
            ReleasePhoto(release: release, decodeWidth: 420)
          else
            Center(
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
          if (overridden)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, size: 11),
                    const SizedBox(width: 4),
                    Text(es ? 'Tu foto' : 'Your photo',
                        style: const TextStyle(
                            fontSize: 10, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Material(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => showPhotoSourceSheet(context, release),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(hasAny ? Icons.edit : Icons.add_a_photo_outlined,
                          size: 14),
                      const SizedBox(width: 6),
                      Text(
                        hasAny
                            ? (es ? 'Cambiar foto' : 'Change photo')
                            : (es ? 'Añadir foto' : 'Add photo'),
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Price, shop, date and note for the collector's own copy.
///
/// Shown only once they own it: asking what someone paid for a car they do not
/// have is noise on every one of 3,470 cards.
class _MyCopy extends StatelessWidget {
  final Release release;
  const _MyCopy({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isOwned(release.id)) return const SizedBox.shrink();

    final es = state.isEs;
    final item = state.itemFor(release.id);
    final rows = _rows(item, state.currency, es);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined,
                  size: 17, color: Colors.white.withValues(alpha: 0.65)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  es ? 'Mi ejemplar' : 'My copy',
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => showCollectionItemForm(
                  context,
                  releaseId: release.id,
                  title: release.name(state.lang),
                ),
                child: Text(
                  rows.isEmpty && item.note.isEmpty
                      ? (es ? 'Añadir' : 'Add')
                      : (es ? 'Editar' : 'Edit'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (rows.isEmpty && item.note.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6, top: 2),
              child: Text(
                es
                    ? 'Anota cuánto te costó, dónde lo compraste y cuándo.'
                    : 'Record what it cost, where you bought it and when.',
                style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.45)),
              ),
            )
          else ...[
            const SizedBox(height: 6),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8, right: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 108,
                      child: Text(
                        label,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.white.withValues(alpha: 0.45)),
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
            if (item.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 6),
                child: Text(
                  item.note,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static List<(String, String)> _rows(
      CollectionItem item, String currency, bool es) {
    return [
      if (item.price != null)
        (
          es ? 'Precio' : 'Price',
          '$currency ${item.price! == item.price!.roundToDouble() ? item.price!.toStringAsFixed(0) : item.price!.toStringAsFixed(2)}'
        ),
      if (item.boughtAt.isNotEmpty)
        (es ? 'Comprado en' : 'Bought at', item.boughtAt),
      if (item.purchaseDate != null)
        (es ? 'Fecha' : 'Date', formatDate(item.purchaseDate!)),
    ];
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
                    ? AppTheme.ownedGreenBright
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
              child: ReleasePhoto(
                release: release,
                decodeWidth: 46,
                placeholder: Icon(Icons.directions_car,
                    color: Colors.white.withValues(alpha: 0.2), size: 18),
              ),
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
                  ? AppTheme.ownedGreenBright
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
                        child: ReleasePhoto(
                          release: s,
                          decodeWidth: 88,
                          placeholder: const Icon(Icons.directions_car,
                              color: Colors.white24),
                        ),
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
