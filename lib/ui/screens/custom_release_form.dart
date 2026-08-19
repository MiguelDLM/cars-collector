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
    _movie = TextEditingController(text: e?.movie ?? '');
    _casting = TextEditingController(text: e?.castingName ?? '');
    _rarity = e?.rarity ?? 'Standard';
  }

  @override
  void dispose() {
    for (final c in [_name, _year, _code, _line, _movie, _casting]) {
      c.dispose();
    }
    super.dispose();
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
            _Field(
              controller: _line,
              label: es ? 'Colección o línea' : 'Collection or line',
              hint: es
                  ? 'Vacío = Personalizados'
                  : 'Blank = Personalizados',
              textCapitalization: TextCapitalization.words,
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
  final String label;
  final String? hint;
  final bool autofocus;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final String? Function(String?)? validator;

  const _Field({
    required this.controller,
    required this.label,
    this.hint,
    this.autofocus = false,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          validator: validator,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
      );
}
