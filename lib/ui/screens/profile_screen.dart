import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_info.dart';
import '../../data/app_state.dart';
import '../../data/dev_settings.dart';
import '../../models/collector_level.dart';
import '../theme/app_theme.dart';
import 'backup_screen.dart';
import 'dev_tools_screen.dart';

/// Collection progress plus the two settings that change what the app shows:
/// the collector level and the language.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    // Counted in cards at the current level, the same unit the catalog shows
    // and the Mine tab lists. Reporting raw releases here made the headline
    // disagree with every other number in the app: a Beginner browsing 625
    // cards was told they had 3 of 2,724.
    final owned = state.levelOwnedCount;
    final total = state.levelTotalCount;
    final unit = state.level.unitFor(state.lang);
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
                  es ? 'de $total $unit' : 'of $total $unit',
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
              const SizedBox(width: 12),
              Expanded(
                child: _MiniStat(
                  label: es ? 'Míos' : 'Custom',
                  value: '${state.customCount}',
                  icon: Icons.auto_awesome,
                  color: AppTheme.customAccent,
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
          const SizedBox(height: 24),
          Text(
            es ? 'Moneda' : 'Currency',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            es
                ? 'Con la que se muestran los precios de compra que anotas.'
                : 'Used to show the purchase prices you record.',
            style: TextStyle(
                fontSize: 12.5, color: Colors.white.withValues(alpha: 0.55)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in const ['€', '\$', '£', 'MX\$', 'ARS', 'COP'])
                ChoiceChip(
                  label: Text(c),
                  selected: state.currency == c,
                  onSelected: (_) => state.setCurrency(c),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const Divider(height: 32),
          _ExportRow(
            title: es ? 'Exportar e importar' : 'Export and import',
            subtitle: es
                ? 'Guarda tu colección como hoja de cálculo o copia de seguridad, restáurala, y saca tus aportaciones para el catálogo.'
                : 'Save your collection as a spreadsheet or a backup, restore it, and extract your contributions for the catalog.',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ChangeNotifierProvider<AppState>.value(
                value: state,
                child: const BackupScreen(),
              ),
            )),
          ),
          if (state.dev.unlocked) ...[
            const SizedBox(height: 10),
            _ExportRow(
              icon: Icons.construction,
              title: es
                  ? 'Herramientas de desarrollo'
                  : 'Developer tools',
              subtitle: es
                  ? 'Editar el catálogo, fusionar duplicados y publicar las correcciones.'
                  : 'Edit the catalog, merge duplicates and publish the corrections.',
              onTap: () => DevToolsScreen.open(context),
            ),
          ],
          const SizedBox(height: 36),
          const _Colophon(),
        ],
      ),
    );
  }
}

/// Name, mark and version, at the foot of the last screen -- and the way into
/// the developer tools.
///
/// The package id is here because it is the one identifier that survives a
/// rename of everything else: it is what a bug report, a store listing and an
/// `adb` session all agree on.
///
/// Seven taps on the mark unlock the maintainer's tools. A hidden gesture
/// rather than a visible switch because the app has two audiences in one
/// install: a collector who should never meet a "delete this record" button,
/// and the person who maintains the catalog. Seven is Android's own count for
/// the same job, which makes it a gesture people already know rather than one
/// they have to be told.
class _Colophon extends StatefulWidget {
  const _Colophon();

  @override
  State<_Colophon> createState() => _ColophonState();
}

class _ColophonState extends State<_Colophon> {
  int _taps = 0;
  Timer? _reset;

  /// Taps further apart than this start the count again, so idly poking the
  /// logo over a week does not eventually open the tools.
  ///
  /// A timer rather than a comparison against `DateTime.now()`: the wall clock
  /// is the same either way, but a timer is something the widget tester can
  /// advance, so the rule can actually be tested rather than asserted in a
  /// comment.
  static const _window = Duration(seconds: 2);

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _onTap() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final messenger = ScaffoldMessenger.of(context);
    _taps += 1;
    _reset?.cancel();
    _reset = Timer(_window, () => _taps = 0);

    if (state.dev.unlocked) {
      // Already unlocked: the gesture is just a shortcut in, and counting
      // towards an unlock that already happened would be nonsense.
      if (_taps >= DevSettings.unlockTaps) {
        _taps = 0;
        _reset?.cancel();
        if (mounted) await DevToolsScreen.open(context);
      }
      return;
    }

    final left = DevSettings.unlockTaps - _taps;
    if (left <= 0) {
      _taps = 0;
      _reset?.cancel();
      await state.dev.setUnlocked(true);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text(es
            ? 'Herramientas de desarrollo activadas'
            : 'Developer tools enabled'),
      ));
      if (mounted) await DevToolsScreen.open(context);
      return;
    }
    // Silent until the halfway point: a hint on the first tap would stop it
    // being hidden at all.
    if (left <= 3) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        duration: const Duration(milliseconds: 900),
        content: Text(es
            ? 'Faltan $left toques'
            : '$left taps to go'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dim = Colors.white.withValues(alpha: 0.35);

    return Column(
      children: [
        GestureDetector(
          onTap: _onTap,
          // Opaque so the taps land on the whole 56dp square rather than only
          // on the mark's opaque pixels.
          behavior: HitTestBehavior.opaque,
          child: Opacity(
            opacity: 0.75,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/ico.png',
                width: 56,
                height: 56,
                // The source is 1254px square; decoding it at footer size keeps
                // 6 MB of bitmap out of memory for a 56dp mark.
                cacheWidth:
                    (56 * MediaQuery.devicePixelRatioOf(context)).round(),
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          AppInfo.displayName,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
        if (AppInfo.isLoaded) ...[
          const SizedBox(height: 3),
          Text(
            'v${AppInfo.versionLabel}',
            style: TextStyle(
              fontSize: 12,
              color: dim,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

/// Doorway to the export screen. A row rather than a button because it leads
/// somewhere rather than doing something.
class _ExportRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData icon;

  const _ExportRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.icon = Icons.ios_share,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: Colors.white.withValues(alpha: 0.55)),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: Colors.white.withValues(alpha: 0.35)),
              ],
            ),
          ),
        ),
      );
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
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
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
