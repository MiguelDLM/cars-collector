import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import '../models/collection_item.dart';
import '../models/custom_release.dart';

/// Raised when a file is not something this app can restore from.
class ImportException implements Exception {
  final String messageEs;
  final String messageEn;
  const ImportException(this.messageEs, this.messageEn);
  String message(bool es) => es ? messageEs : messageEn;
  @override
  String toString() => messageEs;
}

/// A parsed backup, held before anything is written.
///
/// Reading and applying are deliberately two steps. Restoring replaces
/// everything the collector has, so they are owed a statement of exactly what
/// arrives and what goes -- in counts, from the real file -- before they agree
/// to it. A parse that fails must fail with the old data still intact.
class ImportPreview {
  final Set<String> owned;
  final Set<String> wishlist;
  final Map<String, CollectionItem> items;
  final List<CustomRelease> customs;

  /// Overrides whose image bytes came with the file. Only these can be
  /// restored; see [droppedPhotos].
  final Map<String, String> photos;

  /// Photo bytes keyed by the filename they must be written under.
  final Map<String, List<int>> photoBytes;

  /// Overrides named by the backup whose bytes it did not carry. A plain JSON
  /// backup records filenames only, so its photos cannot come back -- saying
  /// so is better than installing overrides that point at nothing.
  final int droppedPhotos;

  final String? currency;
  final String? level;
  final String sourceName;
  final String? exportedAt;
  final String? appVersion;

  const ImportPreview({
    required this.owned,
    required this.wishlist,
    required this.items,
    required this.customs,
    required this.photos,
    required this.photoBytes,
    required this.droppedPhotos,
    required this.currency,
    required this.level,
    required this.sourceName,
    required this.exportedAt,
    required this.appVersion,
  });

  bool get isEmpty =>
      owned.isEmpty && wishlist.isEmpty && customs.isEmpty && items.isEmpty;

  /// True when the file carried image data, which only the zip bundle does.
  bool get hasPhotos => photoBytes.isNotEmpty;
}

/// Reads a backup produced by [ExportService] and turns it into something the
/// store can install.
///
/// Accepts either of the two files the app writes:
///
/// * `mi-coleccion-*.json` -- the personal backup. Restores everything except
///   photographs, which it never carried in the first place.
/// * `aportacion-catalogo-*.zip` -- the catalog bundle. Carries the same
///   `collection.json` plus the image bytes, so a restore from it is complete.
class ImportService {
  static const supportedFormat = 'cars-collector-collection';
  static const supportedVersion = 1;

  /// Parses [file] without writing anything.
  Future<ImportPreview> read(File file) async {
    final name = file.uri.pathSegments.last;
    final lower = name.toLowerCase();

    if (lower.endsWith('.zip')) return _readZip(file, name);
    if (lower.endsWith('.json')) {
      return _fromCollectionJson(
        await file.readAsString(),
        sourceName: name,
        photoBytes: const {},
      );
    }
    throw const ImportException(
      'Elige un .json o un .zip exportado por esta app.',
      'Pick a .json or .zip exported by this app.',
    );
  }

  Future<ImportPreview> _readZip(File file, String name) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    } catch (_) {
      throw const ImportException(
        'El archivo está dañado o no es un zip.',
        'The file is damaged or is not a zip.',
      );
    }

    final member = archive.findFile('collection.json');
    if (member == null) {
      throw const ImportException(
        'El zip no contiene collection.json.',
        'The zip has no collection.json in it.',
      );
    }

    // Photos are keyed by the bare filename, which is what photo_overrides
    // stores and therefore what the restore has to write them back as.
    final bytes = <String, List<int>>{};
    for (final f in archive.files) {
      if (!f.isFile || !f.name.startsWith('photos/')) continue;
      bytes[f.name.substring('photos/'.length)] = f.content as List<int>;
    }

    return _fromCollectionJson(
      utf8.decode(member.content as List<int>),
      sourceName: name,
      photoBytes: bytes,
    );
  }

  ImportPreview _fromCollectionJson(
    String raw, {
    required String sourceName,
    required Map<String, List<int>> photoBytes,
  }) {
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      throw const ImportException(
        'El archivo no es JSON válido.',
        'The file is not valid JSON.',
      );
    }

    if (json['format'] != supportedFormat) {
      throw const ImportException(
        'Ese archivo no es una copia de esta app.',
        'That file is not a backup from this app.',
      );
    }
    final version = (json['formatVersion'] as num?)?.toInt() ?? 0;
    if (version > supportedVersion) {
      throw ImportException(
        'La copia es de una versión más nueva de la app (formato $version). '
            'Actualiza la app para restaurarla.',
        'The backup is from a newer version of the app (format $version). '
            'Update the app to restore it.',
      );
    }

    // Entries are objects carrying the id plus a readable name; older or
    // hand-edited files may hold bare id strings, which cost nothing to accept.
    Set<String> ids(String key) => ((json[key] as List?) ?? const [])
        .map((e) => e is String ? e : (e as Map<String, dynamic>)['id'] as String)
        .toSet();

    final items = <String, CollectionItem>{};
    ((json['items'] as Map<String, dynamic>?) ?? const {}).forEach((id, v) {
      items[id] = CollectionItem.fromJson(v as Map<String, dynamic>);
    });

    final customs = ((json['customReleases'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(CustomRelease.fromJson)
        .toList();

    // Keep only the overrides whose bytes travelled with the file. The rest
    // would be entries pointing at files this device has never had.
    final declared = ((json['replacedPhotos'] as Map<String, dynamic>?) ??
            const <String, dynamic>{})
        .map((k, v) => MapEntry(k, v as String));
    final restorable = <String, String>{};
    declared.forEach((id, fileName) {
      if (photoBytes.containsKey(fileName)) restorable[id] = fileName;
    });

    return ImportPreview(
      owned: ids('owned'),
      wishlist: ids('wishlist'),
      items: items,
      customs: customs,
      photos: restorable,
      photoBytes: {
        for (final e in photoBytes.entries)
          if (restorable.containsValue(e.key)) e.key: e.value
      },
      droppedPhotos: declared.length - restorable.length,
      currency: json['currency'] as String?,
      level: json['collectorLevel'] as String?,
      sourceName: sourceName,
      exportedAt: json['exportedAt'] as String?,
      appVersion: json['appVersion'] as String?,
    );
  }
}
