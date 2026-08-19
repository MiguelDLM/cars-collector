import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../theme/app_theme.dart';

/// Collection progress, per line.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final owned = state.ownedCount;
    final total = state.all.length;
    final byCollection = state.totalByCollection();
    final ownedBy = state.statsByCollection();

    return Scaffold(
      appBar: AppBar(title: Text(es ? 'Mi progreso' : 'My progress')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.racingRed, Color(0xFF7B1414)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  '$owned',
                  style: const TextStyle(
                      fontSize: 46, fontWeight: FontWeight.w900, height: 1),
                ),
                const SizedBox(height: 4),
                Text(
                  es ? 'de $total lanzamientos' : 'of $total releases',
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : owned / total,
                    minHeight: 9,
                    backgroundColor: Colors.black.withValues(alpha: 0.3),
                    valueColor:
                        const AlwaysStoppedAnimation(AppTheme.pistonGold),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  total == 0
                      ? '0%'
                      : '${(owned / total * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: es ? 'Deseados' : 'Wishlist',
                  value: '${state.wishlistCount}',
                  icon: Icons.favorite,
                  color: AppTheme.racingRed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniStat(
                  label: es ? 'Me faltan' : 'Missing',
                  value: '${total - owned}',
                  icon: Icons.radio_button_unchecked,
                  color: AppTheme.pistonGold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            es ? 'Por colección' : 'By collection',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          for (final entry in byCollection.entries)
            _CollectionRow(
              label: entry.key,
              owned: ownedBy[entry.key] ?? 0,
              total: entry.value,
              color: AppTheme.forCollection(entry.key),
            ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800)),
            Text(
              label,
              style: TextStyle(
                  fontSize: 12, color: Colors.white.withValues(alpha: 0.55)),
            ),
          ],
        ),
      );
}

class _CollectionRow extends StatelessWidget {
  final String label;
  final int owned;
  final int total;
  final Color color;
  const _CollectionRow({
    required this.label,
    required this.owned,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600)),
              Text(
                '$owned / $total',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : owned / total,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}
