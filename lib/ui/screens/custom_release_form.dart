import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/custom_release.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import '../widgets/release_photo.dart';
import 'photo_source_sheet.dart';

/// Opens the add/edit form, carrying the state provider across the route.
///
/// Routes push above the provider that [showModalBottomSheet] and the shell
/// installed, so the value has to be handed forward explicitly.
void openCustomReleaseForm(BuildContext context, {CustomRelease? existing}) {
  final state = context.read<AppState>();
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: CustomReleaseForm(existing: existing),
    ),
  ));
}

/// Add or edit a car the catalog does not have.
///
/// Only the name is required. A collector standing at a swap meet with a car
/// in one hand and a phone in the other will fill in two fields, not eight, so
/// everything else is optional and the form saves without them.
class CustomReleaseForm extends StatefulWidget {
  /// Null when adding; the existing record when editing.
  final CustomRelease? existing;

  const CustomReleaseForm({super.key, this.existing});

  @override
  State<CustomReleaseForm> createState() => _CustomReleaseFormState();
}

class _CustomReleaseFormState extends State<CustomReleaseForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _year;
  late final TextEditingController _code;
  late final TextEditingController _line;
  late final FocusNode _lineFocusNode;
  late final TextEditingController _movie;
  late final TextEditingController _casting;
  late String _rarity;

  /// The id is minted up front, not on save, because the photo picker needs
  /// something to key the image by before the record exists.
  late final String _id;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _id = e?.id ?? CustomRelease.newId();
    _name = TextEditingController(text: e?.name ?? '');
    _year = TextEditingController(
        text: '${e?.year ?? DateTime.now().year}');
    _code = TextEditingController(text: e?.code ?? '');
    _line = TextEditingController(text: e?.collectionType ?? '');
    _lineFocusNode = FocusNode();
    _movie = TextEditingController(text: e?.movie ?? '');
    _casting = TextEditingController(text: e?.castingName ?? '');
    _rarity = e?.rarity ?? 'Standard';
  }

  @override
  void dispose() {
    _lineFocusNode.dispose();
    for (final c in [_name, _year, _code, _line, _movie, _casting]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _getExistingLines(AppState state) {
    final s = <String>{};
    for (final r in state.catalog.releases) {
      final t = r.collectionType.trim();
      if (t.isNotEmpty) s.add(t);
    }
    s.add(CustomRelease.defaultCollectionType);
    final list = s.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  Map<String, int> _getLineCounts(AppState state) {
    final counts = <String, int>{};
    for (final r in state.catalog.releases) {
      final t = r.collectionType.trim();
      if (t.isNotEmpty) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    return counts;
  }

  void _showLinePickerSheet(
    BuildContext context,
    List<String> lines,
    Map<String, int> counts,
  ) {
    final state = context.read<AppState>();
    final es = state.isEs;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceRaised,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _LinePickerSheet(
        lines: lines,
        counts: counts,
        selectedLine: _line.text.trim(),
        es: es,
        onSelected: (line) {
          setState(() {
            _line.text = line;
          });
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();

    final car = CustomRelease(
      id: _id,
      name: _name.text.trim(),
      year: int.tryParse(_year.text.trim()) ?? DateTime.now().year,
      code: _code.text.trim(),
      collectionType: _line.text.trim(),
      movie: _movie.text.trim(),
      rarity: _rarity,
      castingName: _casting.text.trim(),
    );
    await state.saveCustom(car, markOwned: !_isEditing);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _confirmDelete() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceRaised,
        title: Text(es ? '¿Eliminar este coche?' : 'Delete this car?'),
        content: Text(
          es
              ? 'Se borra el coche, su foto y sus datos de compra. No se puede deshacer.'
              : 'Removes the car, its photo and its purchase details. This cannot be undone.',
          style: const TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(es ? 'Cancelar' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.racingRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(es ? 'Eliminar' : 'Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await state.deleteCustom(_id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;

    // A preview built from the form's own id, so a photo attached before the
    // first save is visible immediately.
    final preview = CustomRelease(
      id: _id,
      name: _name.text.trim(),
      year: int.tryParse(_year.text.trim()) ?? DateTime.now().year,
    ).toRelease();

    final existingLines = _getExistingLines(state);
    final lineCounts = _getLineCounts(state);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing
            ? (es ? 'Editar coche' : 'Edit car')
            : (es ? 'Añadir coche' : 'Add car')),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: AppTheme.racingRed,
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            _PhotoBox(release: preview),
            const SizedBox(height: 22),
            _Field(
              controller: _name,
              label: es ? 'Nombre' : 'Name',
              hint: es ? 'p. ej. Rayo McQueen Dinoco' : 'e.g. Dinoco McQueen',
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? (es ? 'Ponle un nombre' : 'Give it a name')
                  : null,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Field(
                    controller: _year,
                    label: es ? 'Año' : 'Year',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    validator: (v) {
                      final y = int.tryParse((v ?? '').trim());
                      // Mattel's Cars line starts in 2006; anything before that
                      // is a typo, and a year in the future is one too.
                      if (y == null || y < 1950 || y > DateTime.now().year + 1) {
                        return es ? 'Año inválido' : 'Invalid year';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Field(
                    controller: _code,
                    label: es ? 'Código' : 'Code',
                    hint: 'HMD78',
                    textCapitalization: TextCapitalization.characters,
                  ),
                ),
              ],
            ),
            RawAutocomplete<String>(
              textEditingController: _line,
              focusNode: _lineFocusNode,
              optionsBuilder: (TextEditingValue textEditingValue) {
                final query = textEditingValue.text.trim().toLowerCase();
                if (query.isEmpty) {
                  return const Iterable<String>.empty();
                }
                return existingLines
                    .where((l) => l.toLowerCase().contains(query));
              },
              onSelected: (String selection) {
                setState(() {
                  _line.text = selection;
                });
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    color: AppTheme.surfaceCard,
                    elevation: 8,
                    shadowColor: Colors.black.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: 200,
                        maxWidth: MediaQuery.of(context).size.width - 40,
                      ),
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        shrinkWrap: true,
                        itemCount: options.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                        itemBuilder: (context, index) {
                          final option = options.elementAt(index);
                          final count = lineCounts[option] ?? 0;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => onSelected(option),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: AppTheme.forCollection(option),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      option,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  if (count > 0)
                                    Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.white
                                            .withValues(alpha: 0.4),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                return _Field(
                  controller: controller,
                  focusNode: focusNode,
                  label: es ? 'Colección o línea' : 'Collection or line',
                  hint: es
                      ? 'Vacío = Personalizados'
                      : 'Blank = Personalizados',
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_line.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: es ? 'Borrar' : 'Clear',
                          onPressed: () {
                            setState(() {
                              _line.clear();
                            });
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.list_rounded, size: 22),
                        tooltip: es
                            ? 'Ver colecciones existentes'
                            : 'View existing collections',
                        color: Colors.white.withValues(alpha: 0.7),
                        onPressed: () => _showLinePickerSheet(
                            context, existingLines, lineCounts),
                      ),
                    ],
                  ),
                );
              },
            ),
            _Field(
              controller: _movie,
              label: es ? 'Película' : 'Film',
              hint: 'Cars (2006)',
              textCapitalization: TextCapitalization.words,
            ),
            _Field(
              controller: _casting,
              label: es ? 'Molde' : 'Casting',
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 6),
            Text(
              es ? 'RAREZA' : 'RARITY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final r in const ['Standard', 'Chase', 'Exclusive'])
                  ChoiceChip(
                    label: Text(_rarityLabel(r, es)),
                    selected: _rarity == r,
                    onSelected: (_) => setState(() => _rarity = r),
                  ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.racingRed,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _save,
            child: Text(
              _isEditing
                  ? (es ? 'Guardar cambios' : 'Save changes')
                  : (es ? 'Añadir a mi colección' : 'Add to my collection'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  static String _rarityLabel(String rarity, bool es) {
    if (!es) return rarity;
    switch (rarity) {
      case 'Chase':
        return 'Chase';
      case 'Exclusive':
        return 'Exclusiva';
      default:
        return 'Estándar';
    }
  }
}

/// Tappable photo slot. Photos attach by release id, so this works before the
/// record has ever been saved and keeps working after.
class _PhotoBox extends StatelessWidget {
  final Release release;
  const _PhotoBox({required this.release});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final has = state.hasPhotoOverride(release.id);

    return GestureDetector(
      onTap: () => showPhotoSourceSheet(context, release),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: has
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ReleasePhoto(release: release, decodeWidth: 400),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.edit, size: 13),
                          const SizedBox(width: 5),
                          Text(es ? 'Cambiar' : 'Change',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_a_photo_outlined,
                        size: 30, color: Colors.white.withValues(alpha: 0.35)),
                    const SizedBox(height: 10),
                    Text(
                      es ? 'Añadir foto' : 'Add photo',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.6)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      es
                          ? 'Galería, cámara o internet'
                          : 'Gallery, camera or the web',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.35)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String? hint;
  final bool autofocus;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final VoidCallback? onFieldSubmitted;

  const _Field({
    required this.controller,
    this.focusNode,
    required this.label,
    this.hint,
    this.autofocus = false,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.suffixIcon,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted != null
              ? (_) => onFieldSubmitted!()
              : null,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            suffixIcon: suffixIcon,
          ),
        ),
      );
}

class _LinePickerSheet extends StatefulWidget {
  final List<String> lines;
  final Map<String, int> counts;
  final String selectedLine;
  final bool es;
  final ValueChanged<String> onSelected;

  const _LinePickerSheet({
    required this.lines,
    required this.counts,
    required this.selectedLine,
    required this.es,
    required this.onSelected,
  });

  @override
  State<_LinePickerSheet> createState() => _LinePickerSheetState();
}

class _LinePickerSheetState extends State<_LinePickerSheet> {
  late final TextEditingController _filterController;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _filterController = TextEditingController();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.lines.where((l) {
      if (_filter.isEmpty) return true;
      return l.toLowerCase().contains(_filter.toLowerCase());
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, scrollController) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.es ? 'Colecciones y líneas' : 'Collections and lines',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.es
                      ? 'Elige una existente para evitar errores al escribir.'
                      : 'Pick an existing one to avoid spelling mistakes.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _filterController,
                  onChanged: (v) => setState(() => _filter = v.trim()),
                  decoration: InputDecoration(
                    hintText: widget.es ? 'Buscar línea…' : 'Search line…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _filter.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _filterController.clear();
                              setState(() => _filter = '');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.es
                            ? 'No se encontraron coincidencias.\nPuedes escribirla directamente en el formulario.'
                            : 'No matches found.\nYou can type it directly in the form.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, index) {
                      final line = filtered[index];
                      final isSelected = widget.selectedLine == line ||
                          (widget.selectedLine.isEmpty &&
                              line == CustomRelease.defaultCollectionType);
                      final count = widget.counts[line] ?? 0;
                      final countLabel = widget.es
                          ? '$count ${count == 1 ? 'coche' : 'coches'}'
                          : '$count ${count == 1 ? 'car' : 'cars'}';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: isSelected
                              ? AppTheme.racingRed.withValues(alpha: 0.15)
                              : AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              widget.onSelected(line);
                              Navigator.pop(ctx);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: AppTheme.forCollection(line),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      line,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.white
                                                .withValues(alpha: 0.9),
                                      ),
                                    ),
                                  ),
                                  if (count > 0)
                                    Text(
                                      countLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.white
                                            .withValues(alpha: 0.4),
                                      ),
                                    ),
                                  if (isSelected) ...[
                                    const SizedBox(width: 8),
                                    const Icon(Icons.check,
                                        size: 18, color: AppTheme.pistonGold),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

