import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Photographs the collector supplied, on disk.
///
/// Two features share this: replacing a wrong catalog photo, and giving a
/// custom car a picture. Both are "the user's photo for release X", so both
/// land here keyed by release id.
///
/// Only the *filename* is ever persisted in preferences, never the full path.
/// iOS rewrites an app's container path between installs and OS upgrades, so a
/// stored absolute path silently rots into a broken image; resolving the
/// directory fresh each launch does not.
class UserPhotoStore {
  static const _dirName = 'user_photos';

  Directory? _dir;

  /// Cached so widgets can build a file path synchronously inside `build`.
  String? get dirPath => _dir?.path;

  /// True once a directory is available. False means user photos are
  /// unavailable this run -- the catalog still works, it just cannot show or
  /// accept the collector's own pictures.
  bool get isReady => _dir != null;

  /// Resolves the storage directory, degrading instead of throwing.
  ///
  /// This runs inside the app's startup `Future.wait`, so an exception here
  /// used to take the whole boot with it and leave the catalog empty. A
  /// missing platform channel should cost the photo feature, not the app.
  Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/$_dirName');
      if (!await dir.exists()) await dir.create(recursive: true);
      _dir = dir;
    } catch (e) {
      debugPrint('UserPhotoStore unavailable, user photos disabled: $e');
    }
  }

  /// Absolute path for a stored filename, or null before [init] has run.
  String? pathFor(String fileName) =>
      _dir == null ? null : '${_dir!.path}/$fileName';

  /// Writes [bytes] as the photo for [releaseId] and returns the filename.
  ///
  /// The name carries a timestamp rather than being just the release id: the
  /// widget tree caches decoded images by path, so reusing the path after a
  /// replacement would keep showing the old picture until the app restarts.
  Future<String> save(String releaseId, List<int> bytes,
      {String extension = 'jpg'}) async {
    final dir = _dir;
    if (dir == null) throw StateError('UserPhotoStore.init() not called');
    final safeId = releaseId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final name = '${safeId}_$stamp.$extension';
    await File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
    return name;
  }

  /// Copies a file the picker handed us into our own directory, so the photo
  /// survives the OS clearing its shared cache.
  Future<String> saveFrom(String releaseId, String sourcePath) async {
    final bytes = await File(sourcePath).readAsBytes();
    final ext = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'jpg';
    return save(releaseId, bytes,
        extension: ext.length <= 4 ? ext : 'jpg');
  }

  /// Reads a stored photo back, for bundling into an export. Null when the
  /// file is gone -- an export should skip it, not fail.
  Future<List<int>?> read(String fileName) async {
    final path = pathFor(fileName);
    if (path == null) return null;
    final f = File(path);
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  /// Writes bytes under an exact filename, for a restore.
  ///
  /// Unlike [save] this does not mint a new name: the backup's
  /// `photo_overrides` map already points at these filenames, and renaming
  /// them here would break every reference it carries.
  Future<void> writeNamed(String fileName, List<int> bytes) async {
    final dir = _dir;
    if (dir == null) throw StateError('UserPhotoStore.init() not called');
    await File('${dir.path}/$fileName').writeAsBytes(bytes, flush: true);
  }

  Future<void> delete(String? fileName) async {
    if (fileName == null || _dir == null) return;
    final f = File('${_dir!.path}/$fileName');
    if (await f.exists()) await f.delete();
  }

  /// Removes every stored photo. Used by a restore, which replaces the whole
  /// collection: photos the backup does not mention have nothing left to
  /// belong to, and leaving them would quietly grow the app's storage with
  /// files no card can reach.
  Future<int> deleteAll() async {
    final dir = _dir;
    if (dir == null) return 0;
    var removed = 0;
    await for (final entity in dir.list()) {
      if (entity is File) {
        await entity.delete();
        removed++;
      }
    }
    return removed;
  }
}
