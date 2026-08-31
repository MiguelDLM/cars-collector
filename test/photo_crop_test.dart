import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:disney_cars_diecast_collector/ui/screens/photo_crop_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Minimal valid 1x1 transparent PNG
  final samplePng = Uint8List.fromList([
    137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
    0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0,
    0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1,
    13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
  ]);

  testWidgets('PhotoCropScreen returns null when user backs out / cancels', (tester) async {
    List<int>? returnedResult;

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              returnedResult = await PhotoCropScreen.run(
                context,
                bytes: samplePng,
                title: 'Test Car',
                es: true,
              );
            },
            child: const Text('Open Cropper'),
          ),
        ),
      ),
    ));

    // Open cropper
    await tester.tap(find.text('Open Cropper'));
    await tester.pumpAndSettle();

    expect(find.byType(PhotoCropScreen), findsOneWidget);
    expect(find.text('Test Car'), findsOneWidget);

    // Tap close button (cancel)
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();

    // Confirm cropper is closed and returnedResult is null
    expect(find.byType(PhotoCropScreen), findsNothing);
    expect(returnedResult, isNull);
  });

  testWidgets('PhotoCropScreen returns bytes when user taps Use / Usar', (tester) async {
    List<int>? returnedResult;

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              returnedResult = await PhotoCropScreen.run(
                context,
                bytes: samplePng,
                title: 'Test Car',
                es: true,
              );
            },
            child: const Text('Open Cropper'),
          ),
        ),
      ),
    ));

    // Open cropper
    await tester.tap(find.text('Open Cropper'));
    await tester.pumpAndSettle();

    expect(find.byType(PhotoCropScreen), findsOneWidget);

    // Tap "Usar"
    await tester.tap(find.text('Usar'));
    await tester.pumpAndSettle();

    // Confirm cropper is closed and returnedResult contains bytes
    expect(find.byType(PhotoCropScreen), findsNothing);
    expect(returnedResult, isNotNull);
    expect(returnedResult, isNotEmpty);
  });
}
