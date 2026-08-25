import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/duplicate_finder.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import '../widgets/release_photo.dart';

/// Picks which of the selected records survives a merge.
///
/// Shown with photographs rather than as a list of names, because that is what
/// the decision actually turns on: two rows with the same name and year are
/// told apart by the picture, and choosing the survivor is choosing which
/// picture the catalog keeps.
Future<bool> showMergeSheet(BuildContext context, List<Release> members) async {
  final state = context.read<AppState>();
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surfaceRaised,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: _MergeSheet(members: members),
    ),
  );
  return result ?? false;
}

class _MergeSheet extends StatefulWidget {
  final List<Release> members;
  const _MergeSheet({required this.members});

  @override
  State<_MergeSheet> createState() => _MergeSheetState();
}

class _MergeSheetState extends State<_MergeSheet> {
  late String _keeper = DuplicateFinder.preferredKeeper(widget.members).id;
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final lang = state.lang;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(es ? '¿Cuál se conserva?' : 'Which one survives?',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              es
                  ? 'Los demás quedan ocultos y apuntando a éste. Lo que tengas marcado pasa al que se conserva, y se puede deshacer.'
                  : 'The others are hidden and point at this one. Anything you marked moves to the survivor, and it is reversible.',
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: Colors.white.withValues(alpha: 0.5)),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final r in widget.members)
                      _KeeperOption(
                        release: r,
                        selected: _keeper == r.id,
                        lang: lang,
                        es: es,
                        onTap: _working
                            ? null
                            : () => setState(() => _keeper = r.id),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.racingRed,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _working ? null : _merge,
                icon: const Icon(Icons.merge, size: 18),
                label: Text(
                  es
                      ? 'Fusionar ${widget.members.length} en 1'
                      : 'Merge ${widget.members.length} into 1',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _merge() async {
    setState(() => _working = true);
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    await state.mergeReleases(
      keeper: _keeper,
      losers: widget.members
          .map((r) => r.id)
          .where((id) => id != _keeper)
          .toList(),
    );
    if (mounted) navigator.pop(true);
  }
}

/// One candidate survivor: its photograph, its name, and what tells it apart.
class _KeeperOption extends StatelessWidget {
  final Release release;
  final bool selected;
  final String lang;
  final bool es;
  final VoidCallback? onTap;

  const _KeeperOption({
    required this.release,
    required this.selected,
    required this.lang,
    required this.es,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppTheme.pistonGold.withValues(alpha: 0.14)
            : AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? AppTheme.pistonGold
                    : Colors.white.withValues(alpha: 0.07),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 62,
                    height: 62,
                    child: ReleasePhoto(release: release, decodeWidth: 62),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        release.name(lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          '${release.year}',
                          if (release.code.isNotEmpty) release.code,
                          if (release.collectionType.isNotEmpty)
                            release.collectionType,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.55)),
                      ),
                      if (!release.hasPhoto) ...[
                        const SizedBox(height: 3),
                        Text(
                          es ? 'sin foto' : 'no photo',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.racingRed
                                  .withValues(alpha: 0.85)),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 21,
                  color: selected
                      ? AppTheme.pistonGold
                      : Colors.white.withValues(alpha: 0.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
