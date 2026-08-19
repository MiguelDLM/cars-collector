import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/release_card.dart';
import 'release_detail_sheet.dart';

/// Catalog browser: sticky search, filters in a sheet, virtualised photo grid.
///
/// Filters live in a bottom sheet rather than as a permanent chip row because
/// on a phone every row of chrome costs a row of cars.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.results;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _SearchRow(controller: _controller),
            _ResultBar(count: results.length, total: state.all.length),
            Expanded(
              child: results.isEmpty
                  ? const _EmptyState()
                  : GridView.builder(
                      // Extra bottom padding clears the navigation bar.
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      gridDelegate: _gridFor(context),
                      itemCount: results.length,
                      // Keeps a screen of cells alive either side for smooth flings.
                      cacheExtent: 600,
                      itemBuilder: (_, i) {
                        final e = results[i];
                        return ReleaseCard(
                          entry: e,
                          onTap: () => showReleaseDetail(context, e),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  SliverGridDelegate _gridFor(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    // maxCrossAxisExtent keeps cells a consistent physical size across phones
    // and tablets instead of stretching two huge cards on a wide screen.
    return SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: w < 360 ? 180 : 200,
      childAspectRatio: 0.74,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
    );
  }
}

class _SearchRow extends StatelessWidget {
  final TextEditingController controller;
  const _SearchRow({required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onChanged: state.setQuery,
              decoration: InputDecoration(
                hintText: state.isEs
                    ? 'Buscar personaje, código, año…'
                    : 'Search character, code, year…',
                prefixIcon: const Icon(Icons.search, size: 22),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () {
                          controller.clear();
                          state.setQuery('');
                        },
                      ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _FilterButton(active: state.hasActiveFilter),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final bool active;
  const _FilterButton({required this.active});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      height: 50,
      child: Material(
        color: active ? AppTheme.racingRed : AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openFilterSheet(context),
          child: const Icon(Icons.tune, size: 22),
        ),
      ),
    );
  }
}

void _openFilterSheet(BuildContext context) {
  final state = context.read<AppState>();
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceRaised,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const _FilterSheet(),
    ),
  );
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      maxChildSize: 0.9,
      builder: (_, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                es ? 'Filtros' : 'Filters',
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: state.clearFilters,
                child: Text(es ? 'Limpiar' : 'Clear'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SheetLabel(es ? 'Mi colección' : 'My collection'),
          Wrap(
            spacing: 8,
            children: [
              for (final f in OwnershipFilter.values)
                ChoiceChip(
                  label: Text(_ownershipLabel(f, es)),
                  selected: state.ownership == f,
                  onSelected: (_) => state.setOwnership(f),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _SheetLabel(es ? 'Colección' : 'Collection'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(es ? 'Todas' : 'All'),
                selected: state.collectionType == null,
                onSelected: (_) => state.setCollectionType(null),
              ),
              for (final t in state.catalog.collectionTypes)
                ChoiceChip(
                  label: Text(t),
                  selected: state.collectionType == t,
                  onSelected: (_) => state.setCollectionType(t),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _SheetLabel(es ? 'Año' : 'Year'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(es ? 'Todos' : 'All'),
                selected: state.year == null,
                onSelected: (_) => state.setYear(null),
              ),
              for (final y in state.catalog.years)
                ChoiceChip(
                  label: Text('$y'),
                  selected: state.year == y,
                  onSelected: (_) => state.setYear(y),
                ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppTheme.racingRed,
            ),
            onPressed: () => Navigator.pop(context),
            child: Text(
              es
                  ? 'Ver ${state.results.length} resultados'
                  : 'Show ${state.results.length} results',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  static String _ownershipLabel(OwnershipFilter f, bool es) {
    switch (f) {
      case OwnershipFilter.all:
        return es ? 'Todos' : 'All';
      case OwnershipFilter.owned:
        return es ? 'Los que tengo' : 'Owned';
      case OwnershipFilter.wishlist:
        return es ? 'Deseados' : 'Wishlist';
      case OwnershipFilter.missing:
        return es ? 'Me faltan' : 'Missing';
    }
  }
}

class _SheetLabel extends StatelessWidget {
  final String text;
  const _SheetLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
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

class _ResultBar extends StatelessWidget {
  final int count;
  final int total;
  const _ResultBar({required this.count, required this.total});

  @override
  Widget build(BuildContext context) {
    final es = context.select<AppState, bool>((s) => s.isEs);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          Text(
            es ? '$count de $total' : '$count of $total',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off,
                size: 56, color: Colors.white.withValues(alpha: 0.25)),
            const SizedBox(height: 14),
            Text(
              es ? 'Sin resultados' : 'No results',
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              es
                  ? 'Prueba con otro nombre, código o quita algún filtro.'
                  : 'Try another name or code, or clear a filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 16),
            if (state.hasActiveFilter)
              OutlinedButton.icon(
                onPressed: state.clearFilters,
                icon: const Icon(Icons.filter_alt_off, size: 18),
                label: Text(es ? 'Quitar filtros' : 'Clear filters'),
              ),
          ],
        ),
      ),
    );
  }
}
