import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/data/export_service.dart';
import 'package:disney_cars_diecast_collector/models/collection_item.dart';
import 'package:disney_cars_diecast_collector/models/custom_release.dart';

/// Exercises the export formats end to end, against a real temporary
/// directory, so the files a collector actually receives are the ones asserted
/// here.
///
/// The zip written by the last test is left where `tools/import_contribution.py`
/// can be pointed at it, which is how the two halves of the contribution round
/// trip get checked against each other rather than each against its own idea
/// of the format.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cars-export-test');
    // path_provider has no implementation under `flutter test`; pointing it at
    // a real directory is what lets UserPhotoStore and the exporter run for
    // real instead of being stubbed into meaninglessness.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => root.path,
    );

    SharedPreferences.setMockInitialValues({
      'collector_level': 'pro',
      'currency': '€',
      'owned_ids': <String>['mini_2022_30', 'custom_1'],
      'wishlist_ids': <String>['mini_2022_31'],
      'collection_items': jsonEncode({
        'mini_2022_30': const CollectionItem(
          note: 'Viene con una marca, "casi nuevo"',
          price: 12.5,
          boughtAt: 'Wallapop, Madrid',
        ).toJson(),
      }),
      'custom_releases': jsonEncode([
        const CustomRelease(
          id: 'custom_1',
          name: 'Rayo McQueen pirata',
          year: 2019,
          collectionType: 'Rarezas',
        ).toJson(),
      ]),
      'photo_overrides': jsonEncode({'custom_1': 'custom_1_abc.jpg'}),
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
  });

  Future<ExportService> exporterWithPhoto() async {
    final state = AppState();
    await state.init();
    // A real file for the override to point at: a 1x1 PNG, enough for the
    // importer's decoder to accept it.
    final photos = Directory('${root.path}/user_photos');
    await photos.create(recursive: true);
    await File('${photos.path}/custom_1_abc.jpg').writeAsBytes(_onePixelPng);
    return state.exporter();
  }

  test('CSV quotes the cells that would otherwise break the columns', () async {
    final exporter = await exporterWithPhoto();
    final csv = exporter.collectionCsv();

    expect(csv.codeUnitAt(0), 0xFEFF, reason: 'Excel needs the BOM');
    final lines = const LineSplitter().convert(csv);
    expect(lines.first, contains('comprado_en'));

    // The note carries both a comma and a double quote.
    final row = lines.firstWhere((l) => l.contains('mini_2022_30'));
    expect(row, contains('"Wallapop, Madrid"'));
    expect(row, contains('""casi nuevo""'));
  });

  test('CSV holds only what the collector owns or wants', () async {
    final exporter = await exporterWithPhoto();
    final lines = const LineSplitter().convert(exporter.collectionCsv());

    // Header plus the two owned and the one wished.
    expect(lines.length, 4);
    expect(lines.where((l) => l.contains('custom_1')).single, contains('si'));
  });

  test('an id the catalog no longer carries still gets a row', () async {
    // `mini_2022_31` is deliberately not a real id: it stands in for a record
    // a catalog rebuild renumbered or dropped. Its row has to survive, or the
    // collector's data disappears from their own export without a word.
    final exporter = await exporterWithPhoto();
    final lines = const LineSplitter().convert(exporter.collectionCsv());

    final orphan = lines.firstWhere((l) => l.startsWith('mini_2022_31'));
    expect(orphan, contains('deseado'));
    expect(orphan, endsWith(',no'), reason: 'en_catalogo should be "no"');
  });

  test('the backup carries names beside ids so it stays readable', () async {
    final exporter = await exporterWithPhoto();
    final payload = exporter.collectionPayload();

    final owned = (payload['owned'] as List).cast<Map<String, dynamic>>();
    expect(owned, hasLength(2));
    expect(owned.every((e) => e.containsKey('name')), isTrue);

    final counts = payload['counts'] as Map<String, dynamic>;
    expect(counts['owned'], 2);
    expect(counts['custom'], 1);
    expect(counts['replacedPhotos'], 1);
  });

  test('the photo manifest says whether a shipped photo was displaced',
      () async {
    final exporter = await exporterWithPhoto();
    final manifest = exporter.photoManifest();

    final entry = manifest.single;
    expect(entry['releaseId'], 'custom_1');
    expect(entry['isCustom'], isTrue);
    // A custom has no catalog photo to displace, so this is a gap fill.
    expect(entry['replacesCatalogPhoto'], isFalse);
    expect(entry['file'], 'photos/custom_1_abc.jpg');
  });

  test('the catalog dump merges the detail fields back in', () async {
    final exporter = await exporterWithPhoto();
    final rows = await exporter.catalogPayload();

    expect(rows, isNotEmpty);
    // Only bundled releases: a custom is a contribution, not catalog.
    expect(rows.any((r) => r['id'] == 'custom_1'), isFalse);
    // At least somewhere, the on-demand detail fields made it across.
    expect(rows.any((r) => r.containsKey('descriptionEn')), isTrue);
    expect(rows.first.containsKey('characterId'), isTrue);
  });

  test('the contribution zip carries photo bytes, not just filenames',
      () async {
    final exporter = await exporterWithPhoto();
    final result = await exporter.writeContributionZip();

    expect(await result.file.exists(), isTrue);
    expect(result.bytes, greaterThan(0));

    // Hand the real artefact to the Python importer, which runs next.
    final handoff = File('${Directory.systemTemp.path}/cars-contribution.zip');
    await result.file.copy(handoff.path);
    expect(await handoff.exists(), isTrue);
  });

  test('an override whose file vanished is dropped, not left dangling',
      () async {
    final state = AppState();
    await state.init();
    // No file written this time: the override points at nothing.
    final exporter = await state.exporter();
    final result = await exporter.writeContributionZip();

    expect(result.description, contains('0 fotos'));
  });
}

/// The smallest decodable PNG: 1x1, opaque.
final _onePixelPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
