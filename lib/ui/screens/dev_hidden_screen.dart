import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../theme/app_theme.dart';

/// Records the maintainer removed from the catalog, and the way back.
///
/// Without this, a deletion is only reversible by discarding every correction
/// at once -- which turns one misplaced tap into an afternoon's work lost. The
/// shipped asset still holds every one of these, so restoring is just dropping
/// a line from the overlay.
class DevHiddenScreen extends StatelessWidget {
  const DevHiddenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final o = state.overlay;

    final rows = <_Hidden>[
      for (final id in o.deleted.toList()..sort())
        _Hidden(id: id, keeper: null),
      for (final e in (o.mergedInto.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))))
        _Hidden(id: e.key, keeper: e.value),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Eliminados y fusionados' : 'Deleted and merged'),
      ),
      body: rows.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  es
                      ? 'No has quitado ningún registro del catálogo.'
                      : 'You have not removed any record from the catalog.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45)),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              itemCount: rows.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                    child: Text(
                      es
                          ? 'El catálogo instalado sigue teniéndolos todos. '
                              'Restaurar sólo quita la corrección.'
                          : 'The installed catalog still holds every one of '
                              'these. Restoring just drops the correction.',
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.55)),
                    ),
                  );
                }
                final row = rows[i - 1];
                final shipped = state.catalog.shippedById(row.id);
                final keeper = row.keeper == null
                    ? null
                    : state.catalog.byId(row.keeper!) ??
                        state.catalog.shippedById(row.keeper!);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          row.keeper == null ? Icons.delete_outline : Icons.merge,
                          size: 19,
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                shipped?.nameEn ?? row.id,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                row.keeper == null
                                    ? (es ? 'Eliminado' : 'Deleted')
                                    : (es
                                        ? 'Fusionado en ${keeper?.nameEn ?? row.keeper}'
                                        : 'Merged into ${keeper?.nameEn ?? row.keeper}'),
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color:
                                        Colors.white.withValues(alpha: 0.5)),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => state.restoreRelease(row.id),
                          child: Text(es ? 'Restaurar' : 'Restore'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _Hidden {
  final String id;

  /// The record that absorbed this one, or null when it was simply deleted.
  final String? keeper;
  const _Hidden({required this.id, required this.keeper});
}
