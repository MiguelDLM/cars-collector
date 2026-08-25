import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/duplicate_finder.dart';
import '../../models/release.dart';
import '../theme/app_theme.dart';
import 'dev_records_screen.dart';

/// Records that look like one product.
///
/// This finds candidates; it does not merge them. Tapping a group opens the
/// record editor with those releases already ticked, so the merge happens
/// where every other merge happens -- in a selection, over the photographs,
/// with the rest of the catalog one scroll away in case the group is missing
/// a fourth row the detector could not see.
///
/// The detector proposes; nothing merges without a tap. That split matters:
/// the Python pipeline already collapsed everything it could *prove* was a
/// duplicate, so what is left here is by definition the ambiguous remainder,
/// and an automatic pass over it would quietly destroy real variants -- the
/// data has Becky and Jesse Wheelin, Petey and Tubbs Pacer, Tolga and Vladimir
/// Trunkov, all of which a rule based on names alone would eat.
class DevDuplicatesScreen extends StatefulWidget {
  const DevDuplicatesScreen({super.key});

  @override
  State<DevDuplicatesScreen> createState() => _DevDuplicatesScreenState();
}

class _DevDuplicatesScreenState extends State<DevDuplicatesScreen> {
  List<DuplicateGroup>? _groups;

  @override
  void initState() {
    super.initState();
    // After the first frame: the scan is a few passes over ~2,700 records and
    // running it inside build would show a frozen screen instead of a spinner.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  void _scan() {
    final state = context.read<AppState>();
    final groups = DuplicateFinder.scan(state.catalog.bundled);
    if (mounted) setState(() => _groups = groups);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final dismissed = state.dev.dismissedDuplicates;
    final all = _groups;
    final visible =
        all?.where((g) => !dismissed.contains(g.key)).toList() ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Duplicados' : 'Duplicates'),
        actions: [
          if (dismissed.isNotEmpty)
            IconButton(
              tooltip: es ? 'Mostrar los descartados' : 'Show dismissed again',
              onPressed: () async {
                await state.dev.clearDismissedDuplicates();
                _scan();
              },
              icon: const Icon(Icons.visibility_outlined),
            ),
        ],
      ),
      body: all == null
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.racingRed))
          : visible.isEmpty
              ? _empty(es, dismissed.length)
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
                  itemCount: visible.length + 1,
                  itemBuilder: (_, i) {
                    if (i == 0) return _header(es, visible.length);
                    final g = visible[i - 1];
                    return _GroupCard(
                      group: g,
                      onMerge: () => _openSelection(g),
                      onDismiss: () async {
                        await state.dev.dismissDuplicate(g.key);
                      },
                    );
                  },
                ),
    );
  }

  Widget _header(bool es, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
        child: Text(
          es
              ? '$count grupos por revisar. Fusionar conserva un registro y '
                  'oculta el resto; lo que tengas marcado como tuyo pasa al que '
                  'se conserva.'
              : '$count groups to review. Merging keeps one record and hides '
                  'the rest; anything you marked as owned moves to the keeper.',
          style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.55)),
        ),
      );

  Widget _empty(bool es, int dismissedCount) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.done_all, size: 40, color: AppTheme.pistonGold),
              const SizedBox(height: 14),
              Text(
                es
                    ? 'No queda ningún duplicado por revisar.'
                    : 'No duplicates left to review.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (dismissedCount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  es
                      ? '$dismissedCount descartados como productos distintos.'
                      : '$dismissedCount dismissed as genuinely different.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.45)),
                ),
              ],
            ],
          ),
        ),
      );

  /// Hands the group to the editor with its members already selected.
  ///
  /// Rescanning on the way back rather than trusting the outcome: the
  /// maintainer may have merged the group, part of it, or something else
  /// entirely once they were looking at the whole catalog.
  Future<void> _openSelection(DuplicateGroup group) async {
    final state = context.read<AppState>();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: DevRecordsScreen(
          initialSelection: group.members.map((r) => r.id).toList(),
        ),
      ),
    ));
    if (mounted) _scan();
  }
}

class _GroupCard extends StatelessWidget {
  final DuplicateGroup group;
  final VoidCallback onMerge;
  final Future<void> Function() onDismiss;

  const _GroupCard({
    required this.group,
    required this.onMerge,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final es = lang == 'es';
    final dim = Colors.white.withValues(alpha: 0.5);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.pistonGold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    group.reason.labelFor(lang),
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.pistonGold),
                  ),
                ),
                const Spacer(),
                Text('${group.members.length}',
                    style: TextStyle(fontSize: 12, color: dim)),
              ],
            ),
            const SizedBox(height: 10),
            for (final r in group.members)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      r.hasPhoto ? Icons.image : Icons.image_not_supported,
                      size: 15,
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.name(lang),
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                          Text(
                            _subtitle(r),
                            style: TextStyle(fontSize: 11, color: dim),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                TextButton(
                  onPressed: onDismiss,
                  child: Text(es ? 'Son distintos' : 'Not duplicates'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: onMerge,
                  icon: const Icon(Icons.checklist, size: 17),
                  label: Text(es ? 'Revisar' : 'Review'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _subtitle(Release r) => [
        '${r.year}',
        if (r.code.isNotEmpty) r.code,
        if (r.collectionType.isNotEmpty) r.collectionType,
      ].join(' · ');
}
