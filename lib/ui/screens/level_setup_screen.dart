import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../models/collector_level.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';

/// First-run chooser.
///
/// Shown once, before the catalog, because dropping someone straight into 3,473
/// cards is the saturation this is meant to prevent. The choice is not
/// permanent and the screen says so -- it is changed later in Profile.
class LevelSetupScreen extends StatefulWidget {
  const LevelSetupScreen({super.key});

  @override
  State<LevelSetupScreen> createState() => _LevelSetupScreenState();
}

class _LevelSetupScreenState extends State<LevelSetupScreen> {
  CollectorLevel _picked = CollectorLevel.beginner;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('🏎️', style: TextStyle(fontSize: 34)),
                      TextButton(
                        onPressed: () =>
                            state.setLanguage(state.isEs ? 'en' : 'es'),
                        child: Text(state.isEs ? 'English' : 'Español'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    es ? '¿Cómo coleccionas?' : 'How do you collect?',
                    style: const TextStyle(
                        fontSize: 27, fontWeight: FontWeight.w900, height: 1.15),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    es
                        ? 'El catálogo tiene ${state.all.length} lanzamientos y solo Rayo McQueen ocupa 353. Elige cuánto detalle quieres ver de entrada.'
                        : 'The catalog holds ${state.all.length} releases, and Lightning McQueen alone accounts for 353. Pick how much detail you want up front.',
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Colors.white.withValues(alpha: 0.65)),
                  ),
                  const SizedBox(height: 24),
                  for (final level in CollectorLevel.values)
                    LevelOption(
                      level: level,
                      selected: _picked == level,
                      cardCount: state.cardCountFor(level),
                      onTap: () => setState(() => _picked = level),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 15,
                          color: Colors.white.withValues(alpha: 0.4)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          es
                              ? 'Puedes cambiarlo cuando quieras en Perfil. Ningún nivel elimina autos: los agrupa.'
                              : 'You can change this any time in Profile. No level removes cars, it groups them.',
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: Colors.white.withValues(alpha: 0.4)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.racingRed,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => state.setLevel(_picked),
                child: Text(
                  es ? 'Empezar' : 'Start',
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
