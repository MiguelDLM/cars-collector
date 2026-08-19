import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/ui/app_shell.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';
import 'package:disney_cars_diecast_collector/models/collector_level.dart';
import 'package:disney_cars_diecast_collector/data/app_info.dart';
import 'package:disney_cars_diecast_collector/ui/screens/profile_screen.dart';

void main() {
  testWidgets('first run asks for a collector level before the catalog',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await tester.runAsync(() => state.init());
    expect(state.levelChosen, isFalse);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.dark, home: const AppShell()),
      ),
    );
    await tester.pump();

    expect(find.text('¿Cómo coleccionas?'), findsOneWidget);
    expect(find.text('Catálogo'), findsNothing);

    await tester.tap(find.text('Empezar'));
    await tester.pump();
    expect(state.levelChosen, isTrue);
    expect(find.text('Catálogo'), findsOneWidget);
  });

  testWidgets('level changes how many cards the catalog shows', (tester) async {
    SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
    final state = AppState();
    await tester.runAsync(() => state.init());

    expect(state.level, CollectorLevel.pro);
    final pro = state.results.length;

    await tester.runAsync(() => state.setLevel(CollectorLevel.beginner));
    final beginner = state.results.length;

    expect(beginner, lessThan(pro));
    // Collapsing the list must not drop releases from the app.
    final reachable =
        state.results.fold<int>(0, (sum, e) => sum + e.count);
    expect(reachable, state.all.length);
  });

  testWidgets('shell boots and shows the four destinations', (tester) async {
    SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
    final state = AppState();

    // Reading the catalog asset is real async I/O, which the fake-async test
    // zone would otherwise never let complete.
    await tester.runAsync(() => state.init());
    expect(state.isLoading, isFalse);
    expect(state.all, isNotEmpty);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.dark, home: const AppShell()),
      ),
    );
    await tester.pump();

    expect(find.text('Catálogo'), findsOneWidget);
    expect(find.text('Decoder'), findsOneWidget);
    expect(find.text('Mi colección'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
  });

  testWidgets('the profile counts in the unit its level browses in',
      (tester) async {
    SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.dark, home: const ProfileScreen()),
      ),
    );
    await tester.pump();

    // The headline says "de N personajes", and N is the browse list -- not
    // the 2,724 raw releases behind it.
    expect(find.text('de ${state.levelTotalCount} personajes'), findsOneWidget);
    expect(state.levelTotalCount, lessThan(state.bundledCount));

    await tester.runAsync(() => state.setLevel(CollectorLevel.pro));
    await tester.pump();
    expect(find.text('de ${state.bundledCount} lanzamientos'), findsOneWidget);
  });

  testWidgets('the profile foot names the app', (tester) async {
    SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.dark, home: const ProfileScreen()),
      ),
    );
    await tester.pump();

    // Scroll to the bottom, where the colophon lives.
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();

    expect(find.text(AppInfo.displayName), findsOneWidget);
    expect(AppInfo.displayName, 'Cars collector');
  });

  testWidgets('search narrows the catalog', (tester) async {
    SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.dark, home: const AppShell()),
      ),
    );
    await tester.pump();

    final before = state.results.length;
    state.setQuery('luigi');
    // setQuery debounces by 180 ms on the fake clock, so advance it by pumping
    // rather than waiting on a real Future.
    await tester.pump(const Duration(milliseconds: 250));

    expect(state.results.length, lessThan(before));
    expect(state.results, isNotEmpty);
    expect(state.results.every((e) => e.searchKey.contains('luigi')), isTrue);
  });
}
