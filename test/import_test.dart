import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/data/import_service.dart';
import 'package:disney_cars_diecast_collector/models/collection_item.dart';
import 'package:disney_cars_diecast_collector/models/custom_release.dart';

/// Round-trips the collection out through the exporter and back in through the
/// importer, then checks the thing that makes a restore dangerous: that it
/// really does replace, and that nothing it replaces is left half-written.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  void mockPaths() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => root.path,
    );
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cars-import-test');
    mockPaths();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
  });

  /// A collection worth losing, so a failed replace is visible.
  void seedRich() {
    SharedPreferences.setMockInitialValues({
      'collector_level': 'pro',
      'currency': '€',
      'owned_ids': <String>['mini_2022_30', 'custom_a'],
      'wishlist_ids': <String>['mini_2022_20'],
      'collection_items': jsonEncode({
        'mini_2022_30':
            const CollectionItem(note: 'la primera', price: 9.5).toJson(),
      }),
      'custom_releases': jsonEncode([
        const CustomRelease(id: 'custom_a', name: 'Coche viejo', year: 2001)
            .toJson(),
      ]),
      'photo_overrides': jsonEncode({'custom_a': 'custom_a_old.jpg'}),
    });
  }

  Future<File> writePhoto(String name) async {
    final dir = Directory('${root.path}/user_photos');
    await dir.create(recursive: true);
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(_onePixelPng);
    return f;
  }

  test('a zip round-trips the whole collection, photos included', () async {
    seedRich();
    await writePhoto('custom_a_old.jpg');

    final source = AppState();
    await source.init();
    final zip = await (await source.exporter()).writeContributionZip();

    // A different device: nothing stored, no photos on disk.
    SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
    root = await Directory.systemTemp.createTemp('cars-import-target');
    mockPaths();

    final target = AppState();
    await target.init();
    expect(target.ownedCount, 0);

    final preview = await ImportService().read(zip.file);
    await target.restore(preview);

    expect(target.ownedCount, 2);
    expect(target.wishlistCount, 1);
    expect(target.customCount, 1);
    expect(target.customById('custom_a')!.name, 'Coche viejo');
    expect(target.itemFor('mini_2022_30').price, 9.5);
    expect(target.currency, '€');

    // The photo came back as an actual file, not just an entry.
    expect(target.hasPhotoOverride('custom_a'), isTrue);
    final path = target.photoPathFor('custom_a');
    expect(path, isNotNull);
    expect(await File(path!).exists(), isTrue);
  });

  test('restoring erases what the backup does not carry', () async {
    // Backup holds one car; the device holds a different, larger collection.
    SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
    final donor = AppState();
    await donor.init();
    await donor.saveCustom(
      const CustomRelease(id: 'custom_new', name: 'Solo este', year: 2024),
      markOwned: true,
    );
    final backup = await (await donor.exporter()).writeCollectionJson();

    seedRich();
    await writePhoto('custom_a_old.jpg');
    final target = AppState();
    await target.init();
    expect(target.ownedCount, 2);
    expect(target.customById('custom_a'), isNotNull);

    await target.restore(await ImportService().read(backup.file));

    // Replaced, not merged: the previous cars are gone.
    expect(target.customCount, 1);
    expect(target.customById('custom_a'), isNull);
    expect(target.customById('custom_new'), isNotNull);
    expect(target.isOwned('mini_2022_30'), isFalse);
    expect(target.itemFor('mini_2022_30').isEmpty, isTrue);
    expect(target.ownedCount, 1);
  });

  test('restoring drops photo files nothing points at any more', () async {
    seedRich();
    final stale = await writePhoto('custom_a_old.jpg');
    final target = AppState();
    await target.init();
    expect(await stale.exists(), isTrue);

    // A backup with no photos at all.
    SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
    final donor = AppState();
    await donor.init();
    final backup = await (await donor.exporter()).writeCollectionJson();
    seedRich();
    final again = AppState();
    await again.init();

    await again.restore(await ImportService().read(backup.file));

    expect(await stale.exists(), isFalse,
        reason: 'an orphaned photo would grow storage with nothing to reach it');
    expect(again.hasPhotoOverride('custom_a'), isFalse);
  });

  test('a JSON backup reports the photos it cannot bring back', () async {
    seedRich();
    await writePhoto('custom_a_old.jpg');
    final state = AppState();
    await state.init();
    final backup = await (await state.exporter()).writeCollectionJson();

    final preview = await ImportService().read(backup.file);

    // It names one override but carries no bytes, so it must not install it.
    expect(preview.droppedPhotos, 1);
    expect(preview.photos, isEmpty);
    expect(preview.hasPhotos, isFalse);
  });

  group('rejects what it cannot restore', () {
    test('a file that is not from this app', () async {
      final f = File('${root.path}/other.json');
      await f.writeAsString('{"format":"something-else"}');

      expect(() => ImportService().read(f),
          throwsA(isA<ImportException>()));
    });

    test('a newer format version, rather than guessing', () async {
      final f = File('${root.path}/future.json');
      await f.writeAsString(jsonEncode({
        'format': 'cars-collector-collection',
        'formatVersion': 99,
      }));

      await expectLater(
        ImportService().read(f),
        throwsA(predicate((e) =>
            e is ImportException && e.message(true).contains('más nueva'))),
      );
    });

    test('malformed JSON', () async {
      final f = File('${root.path}/broken.json');
      await f.writeAsString('{not json');

      expect(() => ImportService().read(f), throwsA(isA<ImportException>()));
    });

    test('an unsupported extension', () async {
      final f = File('${root.path}/photo.png');
      await f.writeAsBytes(_onePixelPng);

      expect(() => ImportService().read(f), throwsA(isA<ImportException>()));
    });

    test('a zip with no collection in it', () async {
      final f = File('${root.path}/empty.zip');
      // Smallest valid empty zip.
      await f.writeAsBytes(
          base64Decode('UEsFBgAAAAAAAAAAAAAAAAAAAAAAAA=='));

      expect(() => ImportService().read(f), throwsA(isA<ImportException>()));
    });

    test('a failed read leaves the collection untouched', () async {
      seedRich();
      final state = AppState();
      await state.init();
      final before = state.ownedCount;

      final f = File('${root.path}/broken2.json');
      await f.writeAsString('{not json');
      try {
        await ImportService().read(f);
      } catch (_) {}

      expect(state.ownedCount, before);
      expect(state.customById('custom_a'), isNotNull);
    });
  });
}

final _onePixelPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
