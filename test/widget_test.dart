import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/ui/app_shell.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';

void main() {
  testWidgets('shell boots and shows the four destinations', (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.text('Progreso'), findsOneWidget);
  });

  testWidgets('search narrows the catalog', (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(state.results.every((r) => r.searchKey.contains('luigi')), isTrue);
  });
}
