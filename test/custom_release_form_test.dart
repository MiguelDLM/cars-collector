import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/models/custom_release.dart';
import 'package:disney_cars_diecast_collector/ui/screens/custom_release_form.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'custom release form displays collection suggestions sheet and selects a line',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const CustomReleaseForm(),
        ),
      ),
    );
    await tester.pump();

    // Verify the collection field is present
    expect(find.text('Colección o línea'), findsOneWidget);
    expect(find.byIcon(Icons.list_rounded), findsOneWidget);

    // Tap the list button to open the suggestions bottom sheet
    await tester.tap(find.byIcon(Icons.list_rounded));
    await tester.pumpAndSettle();

    // Verify sheet contents
    expect(find.text('Colecciones y líneas'), findsOneWidget);
    expect(find.text('Elige una existente para evitar errores al escribir.'),
        findsOneWidget);
    expect(find.text('Mainline 1:55'), findsOneWidget);
    expect(find.text('Mini Racers'), findsOneWidget);

    // Tap Mini Racers
    await tester.tap(find.text('Mini Racers'));
    await tester.pumpAndSettle();

    // Verify the line textfield has Mini Racers
    expect(find.text('Mini Racers'), findsOneWidget);

    // Verify clear button is now shown
    expect(find.byIcon(Icons.close), findsOneWidget);

    // Tap clear button
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    // Field is now empty (hint 'Vacío = Personalizados')
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('custom release form filters suggestions in bottom sheet search',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const CustomReleaseForm(),
        ),
      ),
    );
    await tester.pump();

    // Open sheet
    await tester.tap(find.byIcon(Icons.list_rounded));
    await tester.pumpAndSettle();

    // Type in search field
    final searchFinder = find.byType(TextField);
    await tester.enterText(searchFinder.last, 'glow');
    await tester.pump();

    expect(find.text('Glow Racers'), findsOneWidget);
    expect(find.text('Mainline 1:55'), findsNothing);
  });

  testWidgets('custom release form allows typing new custom line',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await tester.runAsync(() => state.init());

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const CustomReleaseForm(),
        ),
      ),
    );
    await tester.pump();

    // Enter custom name and line
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre'), 'Mi Coche');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Colección o línea'),
        'Mi Colección Personalizada');
    await tester.pump();

    // Tap save button
    await tester.tap(find.text('Añadir a mi colección'));
    await tester.pumpAndSettle();

    // Verify saved custom release has the custom line
    expect(state.customCount, 1);
    expect(state.catalog.custom.first.collectionType,
        'Mi Colección Personalizada');
  });
}
