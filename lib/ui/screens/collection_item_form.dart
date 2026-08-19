import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/collection_item.dart';
import '../theme/app_theme.dart';

/// What the collector paid, where, when, and anything else worth remembering.
///
/// This is about the individual copy, not the product: two collectors owning
/// the same release paid different prices in different shops. The catalog can
/// never know any of it, so it all lives here.
Future<void> showCollectionItemForm(
  BuildContext context, {
  required String releaseId,
  required String title,
}) {
  // Read the provider now, not inside the builder. The builder runs again
  // every time the sheet rebuilds -- which the keyboard sliding up for the
  // price field guarantees -- and by then the calling widget may have been
  // deactivated, making a lookup through its context throw.
  final state = context.read<AppState>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surfaceRaised,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: _CollectionItemForm(releaseId: releaseId, title: title),
    ),
  );
}

class _CollectionItemForm extends StatefulWidget {
  final String releaseId;
  final String title;
  const _CollectionItemForm({required this.releaseId, required this.title});

  @override
  State<_CollectionItemForm> createState() => _CollectionItemFormState();
}

class _CollectionItemFormState extends State<_CollectionItemForm> {
  late final TextEditingController _price;
  late final TextEditingController _boughtAt;
  late final TextEditingController _note;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    final item = context.read<AppState>().itemFor(widget.releaseId);
    _price = TextEditingController(
        text: item.price == null ? '' : _formatPrice(item.price!));
    _boughtAt = TextEditingController(text: item.boughtAt);
    _note = TextEditingController(text: item.note);
    _date = item.purchaseDate;
  }

  /// Drops the decimals on a whole number so a €5 car reads "5", not "5.0".
  static String _formatPrice(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _price.dispose();
    _boughtAt.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(1990),
      lastDate: now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx)
              .colorScheme
              .copyWith(primary: AppTheme.racingRed),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    // Both separators reach the same number: a Spanish keyboard offers a comma
    // where the parser wants a dot.
    final price =
        double.tryParse(_price.text.trim().replaceAll(',', '.'));
    await state.setItem(
      widget.releaseId,
      CollectionItem(
        note: _note.text.trim(),
        price: price,
        boughtAt: _boughtAt.text.trim(),
        purchaseDate: _date,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.95,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Text(
              es ? 'Mi ejemplar' : 'My copy',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5, color: Colors.white.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: es ? 'Precio' : 'Price',
                      prefixText: '${state.currency} ',
                      hintText: '0',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _DateField(
                    date: _date,
                    label: es ? 'Fecha de compra' : 'Purchase date',
                    emptyLabel: es ? 'Sin fecha' : 'No date',
                    onTap: _pickDate,
                    onClear: _date == null
                        ? null
                        : () => setState(() => _date = null),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _boughtAt,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: es ? 'Comprado en' : 'Bought at',
                hintText: es
                    ? 'Tienda, mercadillo, Wallapop…'
                    : 'Shop, flea market, eBay…',
                prefixIcon: const Icon(Icons.storefront_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: es ? 'Nota' : 'Note',
                hintText: es
                    ? 'Estado, si viene en blíster, con quién lo cambiaste…'
                    : 'Condition, still carded, who you swapped it with…',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.racingRed,
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: _save,
              child: Text(es ? 'Guardar' : 'Save',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A date shown the way the rest of the form's fields look, since Flutter has
/// no read-only date input that matches a TextField.
class _DateField extends StatelessWidget {
  final DateTime? date;
  final String label;
  final String emptyLabel;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateField({
    required this.date,
    required this.label,
    required this.emptyLabel,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined, size: 20),
          suffixIcon: onClear == null
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClear,
                ),
        ),
        child: Text(
          date == null ? emptyLabel : formatDate(date!),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: date == null
                ? Colors.white.withValues(alpha: 0.4)
                : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// `dd/mm/yyyy`, the form both locales of this app read comfortably. Written
/// out rather than pulling in `intl` for one line.
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';
