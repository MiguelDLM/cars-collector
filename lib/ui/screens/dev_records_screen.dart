import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/catalog_edit.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import '../widgets/release_photo.dart';
import 'dev_merge_sheet.dart';
import 'photo_source_sheet.dart';

/// Browse the catalog the way a collector does, but one release per cell.
///
/// Photo-forward on purpose. Deciding that a record is wrong, that two rows are
/// one product, or that a picture belongs to a different car are all judgements
/// made by *looking*; a list of names cannot support any of them. The grid is
/// the collector's, and the difference is the unit: the catalog groups by
/// character or variant, while this shows every individual release, because a
/// correction applies to a row and not to a group.
///
/// Long-press starts a selection, and a selection is what merges.
class DevRecordsScreen extends StatefulWidget {
  /// Records to arrive with already ticked, so the duplicate finder can hand
  /// a candidate group straight over instead of making them be found again.
  final List<String> initialSelection;

  /// Pre-filled search, used the same way.
  final String initialQuery;

  const DevRecordsScreen({
    super.key,
    this.initialSelection = const [],
    this.initialQuery = '',
  });

  @override
  State<DevRecordsScreen> createState() => _DevRecordsScreenState();
}

class _DevRecordsScreenState extends State<DevRecordsScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery;
  late final Set<String> _selected = {...widget.initialSelection};

  bool _onlyEdited = false;
  bool _onlyWithoutPhoto = false;

  bool get _selecting => _selected.isNotEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Everything the filters admit, in catalog order.
  ///
  /// Uncapped, unlike the old list: a grid is virtualised, so 2,672 cells cost
  /// what is on screen. Capping it at 200 quietly hid records from anyone
  /// scrolling to find one, which is the opposite of what an editor is for.
  List<Release> _matches(AppState state) {
    final tokens = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final edits = state.overlay.edits;

    return [
      for (final r in state.catalog.bundled)
        if (!(_onlyEdited && !edits.containsKey(r.id)) &&
            !(_onlyWithoutPhoto && (r.hasPhoto || state.hasPhotoOverride(r.id))) &&
            !tokens.any((t) => !r.searchKey.contains(t) && !r.id.contains(t)))
          r
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final matches = _matches(state);

    return Scaffold(
      appBar: AppBar(
        title: Text(_selecting
            ? (es
                ? '${_selected.length} seleccionados'
                : '${_selected.length} selected')
            : (es ? 'Editor de registros' : 'Record editor')),
        leading: _selecting
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: es ? 'Cancelar selección' : 'Clear selection',
                onPressed: () => setState(_selected.clear),
              )
            : null,
        actions: [
          if (_selecting && matches.isNotEmpty)
            TextButton(
              onPressed: () => setState(
                  () => _selected.addAll(matches.map((r) => r.id))),
              child: Text(es ? 'Todos' : 'All'),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: es
                      ? 'Buscar nombre, código, año o id…'
                      : 'Search name, code, year or id…',
                  prefixIcon: const Icon(Icons.search, size: 22),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => setState(() {
                            _controller.clear();
                            _query = '';
                          }),
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  FilterChip(
                    label: Text(es
                        ? 'Corregidos ${state.overlay.edits.length}'
                        : 'Corrected ${state.overlay.edits.length}'),
                    selected: _onlyEdited,
                    onSelected: (v) => setState(() => _onlyEdited = v),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text(es ? 'Sin foto' : 'No photo'),
                    selected: _onlyWithoutPhoto,
                    onSelected: (v) => setState(() => _onlyWithoutPhoto = v),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  Text(
                    es
                        ? '${matches.length} registros'
                        : '${matches.length} records',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.45)),
                  ),
                  const Spacer(),
                  if (!_selecting)
                    Text(
                      es
                          ? 'Mantén pulsado para seleccionar'
                          : 'Long-press to select',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.35)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? Center(
                      child: Text(
                        es ? 'Sin resultados' : 'No matches',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.4)),
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                          12, 4, 12, _selecting ? 110 : 24),
                      gridDelegate: _gridFor(context),
                      itemCount: matches.length,
                      cacheExtent: 600,
                      itemBuilder: (_, i) {
                        final r = matches[i];
                        return _DevReleaseCard(
                          release: r,
                          selected: _selected.contains(r.id),
                          selecting: _selecting,
                          edited: state.overlay.edits.containsKey(r.id),
                          onTap: () => _selecting
                              ? _toggle(r.id)
                              : openRecordEditor(context, r),
                          onLongPress: () => _toggle(r.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _selecting ? _selectionBar(state, es) : null,
    );
  }

  void _toggle(String id) => setState(() {
        _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
      });

  SliverGridDelegate _gridFor(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: w < 360 ? 180 : 200,
      childAspectRatio: 0.72,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
    );
  }

  /// The bar that turns a selection into an action.
  Widget _selectionBar(AppState state, bool es) {
    final enough = _selected.length >= 2;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceRaised,
          border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                enough
                    ? (es
                        ? 'Se conservará uno de los ${_selected.length}'
                        : 'One of the ${_selected.length} will survive')
                    : (es
                        ? 'Selecciona al menos dos para fusionar'
                        : 'Select at least two to merge'),
                style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.6)),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.racingRed),
              onPressed: enough ? () => _merge(state) : null,
              icon: const Icon(Icons.merge, size: 18),
              label: Text(es ? 'Fusionar' : 'Merge'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _merge(AppState state) async {
    // Resolved against the live catalog rather than the filtered grid, so a
    // record selected before the search was narrowed still travels.
    final members = [
      for (final id in _selected)
        if (state.catalog.byId(id) != null) state.catalog.byId(id)!
    ];
    if (members.length < 2) return;
    final merged = await showMergeSheet(context, members);
    if (merged && mounted) setState(_selected.clear);
  }
}

/// One release, photo first, with room for a selection tick.
class _DevReleaseCard extends StatelessWidget {
  final Release release;
  final bool selected;
  final bool selecting;
  final bool edited;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _DevReleaseCard({
    required this.release,
    required this.selected,
    required this.selecting,
    required this.edited,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final accent = release.isCustom
        ? AppTheme.customAccent
        : AppTheme.forCollection(release.collectionType);

    return Card(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppTheme.pistonGold
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ReleasePhoto(release: release, decodeWidth: 220),
                    if (edited)
                      const Positioned(
                        top: 6,
                        left: 6,
                        child: _Chip(
                            icon: Icons.edit_note, color: AppTheme.pistonGold),
                      ),
                    if (selecting)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 24,
                          color: selected
                              ? AppTheme.pistonGold
                              : Colors.white.withValues(alpha: 0.65),
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 4)
                          ],
                        ),
                      ),
                    if (selected)
                      IgnorePointer(
                        child: Container(
                          color:
                              AppTheme.pistonGold.withValues(alpha: 0.16),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: accent, width: 2.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      release.name(lang),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          height: 1.2),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        '${release.year}',
                        if (release.code.isNotEmpty) release.code,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      release.collectionType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.45)),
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
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _Chip({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 13, color: color),
      );
}

/// Opens the field editor for one catalog record.
Future<void> openRecordEditor(BuildContext context, Release release) {
  final state = context.read<AppState>();
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: DevRecordForm(releaseId: release.id),
    ),
  ));
}

/// Field-by-field editor for a shipped record.
///
/// Saves a *delta*, not a row. Each field is compared against the value the
/// asset shipped, and only the ones that differ are stored -- so putting an
/// original value back removes the correction, and the file pushed to GitHub
/// stays a list of changes rather than a copy of the catalog.
class DevRecordForm extends StatefulWidget {
  final String releaseId;
  const DevRecordForm({super.key, required this.releaseId});

  @override
  State<DevRecordForm> createState() => _DevRecordFormState();
}

class _DevRecordFormState extends State<DevRecordForm> {
  final _fields = <String, TextEditingController>{};
  Release? _shipped;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final shipped = state.catalog.shippedById(widget.releaseId);
    _shipped = shipped;
    // Pre-filled from the *corrected* record, so reopening the form shows what
    // the app currently displays rather than making the maintainer retype an
    // edit they already made.
    final current = state.catalog.byId(widget.releaseId) ?? shipped;
    if (current == null) return;
    _fields['nameEs'] = TextEditingController(text: current.nameEs);
    _fields['nameEn'] = TextEditingController(text: current.nameEn);
    _fields['year'] = TextEditingController(text: '${current.year}');
    _fields['code'] = TextEditingController(text: current.code);
    _fields['collectionType'] =
        TextEditingController(text: current.collectionType);
    _fields['movie'] = TextEditingController(text: current.movie);
    _fields['rarity'] = TextEditingController(text: current.rarity);
    _fields['castingName'] = TextEditingController(text: current.castingName);
    _fields['blindBagCode'] =
        TextEditingController(text: current.blindBagCode);
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final shipped = _shipped;

    if (shipped == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(es
              ? 'Ese registro ya no está en el catálogo.'
              : 'That record is no longer in the catalog.'),
        ),
      );
    }

    // The live record, so the photo shown is the one the card shows -- which
    // is the one a maintainer is deciding whether to replace.
    final current = state.catalog.byId(widget.releaseId) ?? shipped;

    final labels = es
        ? const {
            'nameEs': 'Nombre (español)',
            'nameEn': 'Nombre (inglés)',
            'year': 'Año',
            'code': 'Código Mattel',
            'collectionType': 'Línea',
            'movie': 'Película',
            'rarity': 'Rareza',
            'castingName': 'Molde',
            'blindBagCode': 'Sello de bolsa',
          }
        : const {
            'nameEs': 'Name (Spanish)',
            'nameEn': 'Name (English)',
            'year': 'Year',
            'code': 'Mattel code',
            'collectionType': 'Line',
            'movie': 'Movie',
            'rarity': 'Rarity',
            'castingName': 'Casting',
            'blindBagCode': 'Blind bag stamp',
          };

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Corregir registro' : 'Correct record'),
        actions: [
          TextButton(
            onPressed: () => _save(context),
            child: Text(es ? 'Guardar' : 'Save',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.pistonGold)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _PhotoHeader(release: current),
          const SizedBox(height: 14),
          Text(
            shipped.id,
            style: TextStyle(
                fontSize: 11.5, color: Colors.white.withValues(alpha: 0.35)),
          ),
          const SizedBox(height: 16),
          for (final key in _fields.keys) ...[
            TextField(
              controller: _fields[key],
              keyboardType:
                  key == 'year' ? TextInputType.number : TextInputType.text,
              decoration: InputDecoration(
                labelText: labels[key],
                helperText: _originalOf(shipped, key),
                helperStyle: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.35)),
              ),
            ),
            const SizedBox(height: 14),
          ],
          const Divider(height: 32),
          OutlinedButton.icon(
            onPressed: () => _restore(context),
            icon: const Icon(Icons.undo, size: 18),
            label: Text(es
                ? 'Restaurar los valores del catálogo'
                : 'Restore the catalog values'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: AppTheme.racingRed.withValues(alpha: 0.85)),
            onPressed: () => _confirmDelete(context, shipped),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(es
                ? 'Eliminar del catálogo'
                : 'Delete from the catalog'),
          ),
          const SizedBox(height: 10),
          Text(
            es
                ? 'Eliminar marca el registro como inexistente. Se puede deshacer desde Herramientas de desarrollo, y viaja en la próxima subida al repositorio.'
                : 'Deleting marks the record as one that should not exist. It can be undone from the developer tools, and travels in the next push.',
            style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.45)),
          ),
        ],
      ),
    );
  }

  /// The shipped value, shown under each field so a maintainer can see what
  /// they are changing without leaving the form.
  String? _originalOf(Release shipped, String key) {
    final value = switch (key) {
      'nameEs' => shipped.nameEs,
      'nameEn' => shipped.nameEn,
      'year' => '${shipped.year}',
      'code' => shipped.code,
      'collectionType' => shipped.collectionType,
      'movie' => shipped.movie,
      'rarity' => shipped.rarity,
      'castingName' => shipped.castingName,
      'blindBagCode' => shipped.blindBagCode,
      _ => '',
    };
    if (value == (_fields[key]?.text ?? '')) return null;
    final es = context.read<AppState>().isEs;
    return value.isEmpty
        ? (es ? 'catálogo: (vacío)' : 'catalog: (empty)')
        : (es ? 'catálogo: $value' : 'catalog: $value');
  }

  Future<void> _save(BuildContext context) async {
    final shipped = _shipped;
    if (shipped == null) return;
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);

    String text(String key) => _fields[key]!.text.trim();
    String? diff(String key, String original) {
      final value = text(key);
      return value == original ? null : value;
    }

    final year = int.tryParse(text('year'));
    final edit = CatalogEdit(
      nameEs: diff('nameEs', shipped.nameEs),
      nameEn: diff('nameEn', shipped.nameEn),
      year: year == null || year == shipped.year ? null : year,
      code: diff('code', shipped.code),
      collectionType: diff('collectionType', shipped.collectionType),
      movie: diff('movie', shipped.movie),
      rarity: diff('rarity', shipped.rarity),
      castingName: diff('castingName', shipped.castingName),
      blindBagCode: diff('blindBagCode', shipped.blindBagCode),
    );
    await state.editRelease(shipped.id, edit);
    navigator.pop();
  }

  Future<void> _restore(BuildContext context) async {
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    await state.editRelease(widget.releaseId, CatalogEdit.empty);
    navigator.pop();
  }

  Future<void> _confirmDelete(BuildContext context, Release shipped) async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(es ? '¿Eliminar el registro?' : 'Delete the record?'),
        content: Text(
          es
              ? '"${shipped.nameEn}" desaparecerá del catálogo en este dispositivo, junto con tus marcas de tengo/deseado sobre él.'
              : '"${shipped.nameEn}" will disappear from the catalog on this device, along with your owned/wishlist marks on it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(es ? 'Cancelar' : 'Cancel'),
          ),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: AppTheme.racingRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(es ? 'Eliminar' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.deleteRelease(shipped.id);
    navigator.pop();
  }
}

/// The record's picture, with the way to replace it.
///
/// In the editor rather than only on the card, because updating a photograph
/// is a catalog correction like any other: it travels in the same push and
/// lands in the same rebuild.
class _PhotoHeader extends StatelessWidget {
  final Release release;
  const _PhotoHeader({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final replaced = state.hasPhotoOverride(release.id);

    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 104,
            height: 104,
            color: Colors.white.withValues(alpha: 0.03),
            child: ReleasePhoto(release: release, decodeWidth: 104),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                replaced
                    ? (es ? 'Foto reemplazada' : 'Photo replaced')
                    : release.hasPhoto
                        ? (es ? 'Foto del catálogo' : 'Catalog photo')
                        : (es ? 'Sin foto' : 'No photo'),
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                es
                    ? 'La foto que pongas viaja en la próxima subida y entra en la siguiente build.'
                    : 'A photo you set travels in the next push and lands in the following build.',
                style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: Colors.white.withValues(alpha: 0.5)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => showPhotoSourceSheet(context, release),
                icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                label: Text(es ? 'Cambiar foto' : 'Change photo'),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    visualDensity: VisualDensity.compact),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
