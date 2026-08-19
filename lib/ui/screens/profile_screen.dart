import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/collector_level.dart';
import '../theme/app_theme.dart';

/// Collection progress plus the two settings that change what the app shows:
/// the collector level and the language.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final owned = state.ownedCount;
    final total = state.all.length;
    final byCollection = state.totalByCollection();
    final ownedBy = state.statsByCollection();

    return Scaffold(
      appBar: AppBar(title: Text(es ? 'Perfil' : 'Profile')),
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
          const SizedBox(height: 8),
          const Divider(height: 32),
          Text(
            es ? 'Nivel de coleccionista' : 'Collector level',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            es
                ? 'Define cuántas tarjetas ves en el catálogo. No borra nada: las versiones agrupadas siguen dentro de cada ficha.'
                : 'Sets how many cards the catalog shows. Nothing is removed: grouped versions stay inside each card.',
            style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.55)),
          ),
          const SizedBox(height: 14),
          for (final level in CollectorLevel.values)
            LevelOption(
              level: level,
              selected: state.level == level,
              cardCount: state.cardCountFor(level),
              onTap: () => state.setLevel(level),
            ),
          const SizedBox(height: 24),
          Text(
            es ? 'Idioma' : 'Language',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'es', label: Text('Español')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {state.lang},
            onSelectionChanged: (s) => state.setLanguage(s.first),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppTheme.racingRed,
              selectedForegroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

/// A selectable collector level, showing how many cards it yields so the
/// trade-off is concrete rather than abstract.
class LevelOption extends StatelessWidget {
  final CollectorLevel level;
  final bool selected;
  final int cardCount;
  final VoidCallback onTap;

  const LevelOption({
    super.key,
    required this.level,
    required this.selected,
    required this.cardCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final es = lang == 'es';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected
            ? AppTheme.racingRed.withValues(alpha: 0.16)
            : AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? AppTheme.racingRed
                    : Colors.white.withValues(alpha: 0.07),
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? AppTheme.racingRed
                      : Colors.white.withValues(alpha: 0.3),
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            level.titleFor(lang),
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              es ? '$cardCount autos' : '$cardCount cars',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        level.blurbFor(lang),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        level.detailFor(lang),
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.3,
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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
