import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/app_state.dart';
import 'screens/catalog_screen.dart';
import 'screens/custom_release_form.dart';
import 'screens/decoder_screen.dart';
import 'screens/level_setup_screen.dart';
import 'screens/profile_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/release_card.dart';
import 'screens/release_detail_sheet.dart';

/// Bottom-navigation shell.
///
/// The four destinations sit within thumb reach at the bottom of the screen;
/// the previous build put every function behind icons in a top app bar, which
/// is the hardest place to reach one-handed on a modern phone.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  // IndexedStack preserves each tab's scroll position and keyboard state.
  static const _screens = [
    CatalogScreen(),
    DecoderScreen(),
    _OwnedTab(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;

    if (state.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppTheme.racingRed)),
      );
    }

    // Shown until a level has been stored; picking one is what dismisses it.
    if (!state.levelChosen) return const LevelSetupScreen();

    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view),
            label: es ? 'Catálogo' : 'Catalog',
          ),
          NavigationDestination(
            icon: const Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: const Icon(Icons.qr_code_scanner),
            label: es ? 'Decoder' : 'Decoder',
          ),
          NavigationDestination(
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: es ? 'Mi colección' : 'Mine',
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: es ? 'Perfil' : 'Profile',
          ),
        ],
      ),
    );
  }
}

/// "Mine" reuses the catalog grid with the ownership filter pinned on.
class _OwnedTab extends StatefulWidget {
  const _OwnedTab();

  @override
  State<_OwnedTab> createState() => _OwnedTabState();
}

class _OwnedTabState extends State<_OwnedTab> {
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final es = state.isEs;
    final owned =
        state.entries.where((e) => state.ownedIn(e) > 0).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(es ? 'Mi colección' : 'My collection'),
        actions: [
          TextButton(
            onPressed: () => state.setLanguage(state.isEs ? 'en' : 'es'),
            child: Text(
              state.isEs ? 'ES' : 'EN',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      // "Add a car" belongs here rather than in the catalog: a collector
      // reaches for it when the shelf holds something the catalog does not.
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.racingRed,
        foregroundColor: Colors.white,
        onPressed: () => openCustomReleaseForm(context),
        icon: const Icon(Icons.add),
        label: Text(es ? 'Añadir coche' : 'Add car'),
      ),
      body: owned.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.inventory_2_outlined,
                        size: 56, color: Colors.white.withValues(alpha: 0.22)),
                    const SizedBox(height: 14),
                    Text(
                      es ? 'Aún no marcas ninguno' : 'Nothing marked yet',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      es
                          ? 'Toca el botón + sobre cualquier foto del catálogo para agregarlo aquí, o añade uno que no esté en el catálogo.'
                          : 'Tap the + on any catalog photo to add it here, or add one the catalog does not have.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                    ),
                  ],
                ),
              ),
            )
          : _OwnedGrid(state: state),
    );
  }
}

class _OwnedGrid extends StatelessWidget {
  final AppState state;
  const _OwnedGrid({required this.state});

  @override
  Widget build(BuildContext context) {
    final owned =
        state.entries.where((e) => state.ownedIn(e) > 0).toList();
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        childAspectRatio: 0.74,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: owned.length,
      itemBuilder: (context, i) => ReleaseCard(
        entry: owned[i],
        onTap: () => showReleaseDetail(context, owned[i]),
      ),
    );
  }
}
