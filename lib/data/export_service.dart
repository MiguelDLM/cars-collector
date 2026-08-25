import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import '../models/custom_release.dart';
import 'app_info.dart';
import 'catalog_repository.dart';
import 'collection_store.dart';
import 'user_photo_store.dart';

/// What an export produced, so the UI can say what it handed over.
class ExportResult {
  final File file;
  final String description;
  final int bytes;

  const ExportResult(
      {required this.file, required this.description, required this.bytes});

  String get readableSize => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
          ? '${(bytes / 1024).toStringAsFixed(0)} KB'
          : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Writes the collection and the catalog out to shareable files.
///
/// Two audiences, deliberately not merged into one format:
///
/// * **The collector**, who wants their own collection somewhere safe or in a
///   spreadsheet. Their export is about the copies they own -- what each cost,
///   where it came from.
/// * **The maintainer**, who uses the app itself as an authoring tool: adding
///   cars the catalog lacks and replacing photos that are wrong, then folding
///   both back into the shipped catalog. Their export has to carry image
///   *bytes*, not filenames, which is why it is a zip.
///
/// Everything is written to the temporary directory and handed to the share
/// sheet. Nothing is written anywhere the app would have to ask for storage
/// permission to reach.
class ExportService {
  static const formatVersion = 1;

  /// Stamped into every export so a bundle names the build that made it.
  /// Falls back only when the platform channel is unavailable.
  static String get appVersion =>
      AppInfo.isLoaded ? AppInfo.versionLabel : 'unknown';

  final CatalogRepository catalog;
  final CollectionStore store;
  final UserPhotoStore photos;
  final Directory tempDir;

  const ExportService({
    required this.catalog,
    required this.store,
    required this.photos,
    required this.tempDir,
  });

  String get _stamp {
    final n = DateTime.now();
    return '${n.year}${_pad(n.month)}${_pad(n.day)}'
        '-${_pad(n.hour)}${_pad(n.minute)}';
  }

  static String _pad(int v) => v.toString().padLeft(2, '0');

  // --- 1. The collector's backup ------------------------------------------

  /// Full personal state as JSON.
  ///
  /// Names travel alongside ids on purpose. Ids are the pipeline's, and the
  /// pipeline can renumber them; a backup that says only `mini_2022_30` turns
  /// into nothing a human can reconstruct, while one that also says "Luigi
  /// (Casa della Tires V-Batch)" survives.
  Map<String, dynamic> collectionPayload() {
    final byId = {for (final r in catalog.releases) r.id: r};

    Map<String, dynamic> entry(String id) {
      final r = byId[id];
      return {
        'id': id,
        if (r != null) 'name': r.nameEn,
        if (r != null) 'year': r.year,
        if (r != null && r.code.isNotEmpty) 'code': r.code,
        if (r != null && r.collectionType.isNotEmpty) 'line': r.collectionType,
      };
    }

    final items = store.items;
    return {
      'format': 'cars-collector-collection',
      'formatVersion': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'appVersion': appVersion,
      'currency': store.currency ?? '€',
      'collectorLevel': store.level,
      'counts': {
        'owned': store.owned.length,
        'wishlist': store.wishlist.length,
        'custom': store.customs.length,
        'annotated': items.length,
        'replacedPhotos': store.photoOverrides.length,
      },
      'owned': store.owned.map(entry).toList(),
      'wishlist': store.wishlist.map(entry).toList(),
      'items': {
        for (final e in items.entries)
          e.key: {
            ...e.value.toJson(),
            if (byId[e.key] != null) 'name': byId[e.key]!.nameEn,
          }
      },
      'customReleases': store.customs.map((c) => c.toJson()).toList(),
      // Filenames only: the bytes are not in this file. The maintainer bundle
      // is the one that carries them.
      'replacedPhotos': store.photoOverrides,
    };
  }

  Future<ExportResult> writeCollectionJson() async {
    final payload = collectionPayload();
    final text = const JsonEncoder.withIndent('  ').convert(payload);
    final file = File('${tempDir.path}/mi-coleccion-$_stamp.json');
    await file.writeAsString(text);
    final counts = payload['counts'] as Map<String, dynamic>;
    return ExportResult(
      file: file,
      description: '${counts['owned']} en propiedad · '
          '${counts['custom']} propios · ${counts['annotated']} con datos',
      bytes: await file.length(),
    );
  }

  // --- 2. The collector's spreadsheet -------------------------------------

  /// One row per release the collector owns or wants.
  String collectionCsv() {
    final currency = store.currency ?? '€';
    final rows = <List<String>>[
      [
        'id',
        'nombre',
        'año',
        'codigo',
        'linea',
        'rareza',
        'estado',
        'precio',
        'moneda',
        'comprado_en',
        'fecha_compra',
        'nota',
        'propio',
        'foto_reemplazada',
        'en_catalogo',
      ],
    ];

    final seen = <String>{};
    for (final r in catalog.releases) {
      final owned = store.isOwned(r.id);
      final wished = store.isWishlisted(r.id);
      if (!owned && !wished) continue;
      seen.add(r.id);
      final item = store.itemFor(r.id);
      rows.add([
        r.id,
        r.nameEn,
        '${r.year}',
        r.code,
        r.collectionType,
        r.rarity,
        owned ? 'tengo' : 'deseado',
        item.price == null ? '' : _price(item.price!),
        item.price == null ? '' : currency,
        item.boughtAt,
        item.purchaseDate == null
            ? ''
            : item.purchaseDate!.toIso8601String().substring(0, 10),
        item.note,
        r.isCustom ? 'si' : 'no',
        store.photoOverrideFor(r.id) == null ? 'no' : 'si',
        'si',
      ]);
    }

    // Marked ids the catalog no longer carries. A rebuild can renumber or drop
    // a record, and dropping the collector's row along with it would delete
    // their data from the export silently -- the one thing an export must not
    // do. The row goes out with whatever is still known about it.
    for (final id in {...store.owned, ...store.wishlist}) {
      if (seen.contains(id)) continue;
      final item = store.itemFor(id);
      rows.add([
        id,
        '',
        '',
        '',
        '',
        '',
        store.isOwned(id) ? 'tengo' : 'deseado',
        item.price == null ? '' : _price(item.price!),
        item.price == null ? '' : currency,
        item.boughtAt,
        item.purchaseDate == null
            ? ''
            : item.purchaseDate!.toIso8601String().substring(0, 10),
        item.note,
        CustomRelease.isCustomId(id) ? 'si' : 'no',
        store.photoOverrideFor(id) == null ? 'no' : 'si',
        'no',
      ]);
    }

    // A BOM, because the most likely thing to open this is Excel, and Excel
    // reads a BOM-less UTF-8 CSV as Latin-1 -- which turns every "año" and
    // every accented car name into mojibake.
    return '﻿${rows.map(_csvRow).join('\r\n')}\r\n';
  }

  Future<ExportResult> writeCollectionCsv() async {
    final text = collectionCsv();
    final file = File('${tempDir.path}/mi-coleccion-$_stamp.csv');
    await file.writeAsString(text);
    return ExportResult(
      file: file,
      description: '${store.owned.length + store.wishlist.length} filas',
      bytes: await file.length(),
    );
  }

  static String _price(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static String _csvRow(List<String> cells) => cells.map(_csvCell).join(',');

  /// RFC 4180 quoting. Car names carry commas ("Luigi (Casa della Tires,
  /// V-Batch)") and notes carry newlines, so neither can go in raw.
  static String _csvCell(String raw) {
    final needsQuotes =
        raw.contains(',') || raw.contains('"') || raw.contains(RegExp(r'[\r\n]'));
    final escaped = raw.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }

  // --- 3. The maintainer's bundle -----------------------------------------

  /// Every release the app knows, with its detail fields merged back in.
  ///
  /// This is the flat, un-interned view: `catalog.json` stores repeated strings
  /// in lookup tables and splits the long fields into `details.json`, which is
  /// right for an app payload and wrong for something a human diffs against a
  /// fresh scrape.
  Future<List<Map<String, dynamic>>> catalogPayload() async {
    final out = <Map<String, dynamic>>[];
    for (final r in catalog.bundled) {
      final d = await catalog.detail(r.id);
      out.add({
        'id': r.id,
        'nameEn': r.nameEn,
        if (r.nameEs != r.nameEn) 'nameEs': r.nameEs,
        'year': r.year,
        if (r.code.isNotEmpty) 'code': r.code,
        if (r.collectionType.isNotEmpty) 'collectionType': r.collectionType,
        if (r.movie.isNotEmpty) 'movie': r.movie,
        'rarity': r.rarity,
        if (r.castingName.isNotEmpty) 'castingName': r.castingName,
        if (r.blindBagCode.isNotEmpty) 'blindBagCode': r.blindBagCode,
        'photo': r.photo,
        'characterId': r.characterId,
        'variantId': r.variantId,
        if (d != null) ...{
          if (d.descriptionEn.isNotEmpty) 'descriptionEn': d.descriptionEn,
          if (d.descriptionEs.isNotEmpty) 'descriptionEs': d.descriptionEs,
          if (d.seriesNumber.isNotEmpty) 'seriesNumber': d.seriesNumber,
          if (d.releaseDate.isNotEmpty) 'releaseDate': d.releaseDate,
          if (d.packagingCode.isNotEmpty) 'packagingCode': d.packagingCode,
          if (d.stampCode.isNotEmpty) 'stampCode': d.stampCode,
          if (d.castingId.isNotEmpty) 'castingId': d.castingId,
        },
      });
    }
    return out;
  }

  /// Describes each replaced photo well enough for the pipeline to place it.
  ///
  /// `replacesCatalogPhoto` is the distinction that matters on the way back in:
  /// a photo filling a gap can be accepted on sight, while one displacing a
  /// shipped photo means the matcher put the wrong car on that card and the
  /// rule that produced it is worth a look.
  List<Map<String, dynamic>> photoManifest() {
    final byId = {for (final r in catalog.releases) r.id: r};
    final out = <Map<String, dynamic>>[];
    store.photoOverrides.forEach((id, file) {
      final r = byId[id];
      out.add({
        'releaseId': id,
        'file': 'photos/$file',
        'isCustom': CustomRelease.isCustomId(id),
        if (r != null) ...{
          'name': r.nameEn,
          'year': r.year,
          if (r.code.isNotEmpty) 'code': r.code,
          if (r.collectionType.isNotEmpty) 'line': r.collectionType,
          'replacesCatalogPhoto': r.hasPhoto,
          if (r.hasPhoto) 'catalogPhoto': r.photo,
        },
      });
    });
    return out;
  }

  // --- 4. The maintainer's corrections ------------------------------------

  /// The catalog overlay, written so a human can review it as a diff.
  ///
  /// Each edit carries both the shipped value and the corrected one. The
  /// pipeline only needs the new value, but the file's real audience is a
  /// maintainer reading a pull request, and "nameEn: Rayo McQueen" says
  /// nothing without the string it replaced. `was` is what makes a stale
  /// correction visible: if it no longer matches the catalog, the record was
  /// already fixed upstream and the overlay row can be dropped.
  Map<String, dynamic> editsPayload() {
    final overlay = catalog.overlay;
    final shipped = {for (final r in catalog.shipped) r.id: r};

    Map<String, dynamic> describe(String id) {
      final r = shipped[id];
      return {
        'id': id,
        if (r != null) ...{
          'name': r.nameEn,
          'year': r.year,
          if (r.code.isNotEmpty) 'code': r.code,
          if (r.collectionType.isNotEmpty) 'line': r.collectionType,
        },
      };
    }

    final edits = <Map<String, dynamic>>[];
    overlay.edits.forEach((id, edit) {
      final r = shipped[id];
      final now = edit.toJson();
      edits.add({
        'id': id,
        if (r != null) 'name': r.nameEn,
        'was': r == null
            ? const <String, dynamic>{}
            : {
                for (final key in now.keys)
                  key: switch (key) {
                    'nameEn' => r.nameEn,
                    'nameEs' => r.nameEs,
                    'year' => r.year,
                    'code' => r.code,
                    'collectionType' => r.collectionType,
                    'movie' => r.movie,
                    'rarity' => r.rarity,
                    'castingName' => r.castingName,
                    'blindBagCode' => r.blindBagCode,
                    _ => null,
                  }
              },
        'now': now,
      });
    });

    // Grouped by survivor, because that is the shape of the decision: "these
    // three rows are one product, and this is the one to keep".
    final merges = <Map<String, dynamic>>[];
    final byKeeper = <String, List<String>>{};
    overlay.mergedInto.forEach(
        (loser, keeper) => byKeeper.putIfAbsent(keeper, () => []).add(loser));
    byKeeper.forEach((keeper, losers) {
      losers.sort();
      merges.add({
        'keep': describe(keeper),
        'drop': losers.map(describe).toList(),
      });
    });

    return {
      'format': 'cars-collector-edits',
      'formatVersion': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'appVersion': appVersion,
      'counts': {
        'edited': overlay.edits.length,
        'deleted': overlay.deleted.length,
        'merged': overlay.mergedInto.length,
        'added': store.customs.length,
        'photos': store.photoOverrides.length,
      },
      'edits': edits..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String)),
      'deleted': (overlay.deleted.toList()..sort()).map(describe).toList(),
      'merges': merges,
      'added': store.customs.map((c) => c.toJson()).toList(),
      'photos': photoManifest(),
    };
  }

  /// True when there is a correction worth pushing. Distinct from
  /// [hasAnythingToExport]: owning a car is not a catalog correction, and a
  /// push carrying only "I own 40 cars" would be noise in the repository.
  bool get hasContribution =>
      !catalog.overlay.isEmpty ||
      store.customs.isNotEmpty ||
      store.photoOverrides.isNotEmpty;

  /// One-line summary for the commit message.
  String contributionSummary() {
    final o = catalog.overlay;
    final parts = <String>[
      if (o.edits.isNotEmpty) '${o.edits.length} edited',
      if (o.deleted.isNotEmpty) '${o.deleted.length} deleted',
      if (o.mergedInto.isNotEmpty) '${o.mergedInto.length} merged',
      if (store.customs.isNotEmpty) '${store.customs.length} added',
      if (store.photoOverrides.isNotEmpty)
        '${store.photoOverrides.length} photos',
    ];
    return parts.isEmpty ? 'no changes' : parts.join(', ');
  }

  /// The maintainer bundle: full catalog, the cars added in-app, and the
  /// replaced photos with their bytes.
  Future<ExportResult> writeContributionZip() async {
    const encoder = JsonEncoder.withIndent('  ');
    final archive = Archive();

    void addText(String name, String text) {
      final bytes = utf8.encode(text);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    final catalogRows = await catalogPayload();
    final manifest = photoManifest();

    // Photo bytes first: a missing file must shrink the manifest, not leave a
    // dangling reference in it.
    final included = <Map<String, dynamic>>[];
    for (final entry in manifest) {
      final file = (entry['file'] as String).substring('photos/'.length);
      final bytes = await photos.read(file);
      if (bytes == null) continue;
      archive.addFile(ArchiveFile('photos/$file', bytes.length, bytes));
      included.add(entry);
    }

    addText(
        'manifest.json',
        encoder.convert({
          'format': 'cars-collector-contribution',
          'formatVersion': formatVersion,
          'exportedAt': DateTime.now().toIso8601String(),
          'appVersion': appVersion,
          'counts': {
            'catalogReleases': catalogRows.length,
            'customReleases': store.customs.length,
            'photos': included.length,
            'photosReplacingCatalog': included
                .where((e) => e['replacesCatalogPhoto'] == true)
                .length,
          },
        }));
    addText('catalog_full.json', encoder.convert(catalogRows));
    addText('custom_releases.json',
        encoder.convert(store.customs.map((c) => c.toJson()).toList()));
    addText('photo_overrides.json', encoder.convert(included));
    addText('collection.json', encoder.convert(collectionPayload()));

    final zipped = ZipEncoder().encode(archive);
    final file = File('${tempDir.path}/aportacion-catalogo-$_stamp.zip');
    await file.writeAsBytes(zipped!);

    return ExportResult(
      file: file,
      description: '${catalogRows.length} del catálogo · '
          '${store.customs.length} propios · ${included.length} fotos',
      bytes: await file.length(),
    );
  }
}
