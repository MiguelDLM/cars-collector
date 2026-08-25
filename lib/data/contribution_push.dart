import 'dart:convert';
import 'dev_settings.dart';
import 'export_service.dart';
import 'github_service.dart';
import 'user_photo_store.dart';

/// Turns the device's corrections into the files a push commits.
///
/// Kept apart from both [ExportService] and [GitHubService]: one knows how to
/// shape the data and the other how to talk to the API, and the decision about
/// *which files a contribution consists of* belongs to neither. It is also the
/// piece most likely to change -- the day the pipeline wants the photos
/// somewhere else, only this changes.
class ContributionPush {
  final ExportService exporter;
  final UserPhotoStore photos;
  final GitHubTarget target;

  const ContributionPush({
    required this.exporter,
    required this.photos,
    required this.target,
  });

  /// Photo filenames are the device's, minted by [UserPhotoStore] with a
  /// timestamp. Prefixing with the release id keeps them sorted next to the
  /// record they belong to in a repository listing, and stops two devices'
  /// files from colliding on the same name.
  static String repoPhotoName(String releaseId, String fileName) {
    final ext = fileName.contains('.') ? fileName.split('.').last : 'jpg';
    final safeId = releaseId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$safeId.${ext.toLowerCase()}';
  }

  /// Assembles the commit's files.
  ///
  /// [includePhotos] is a choice the maintainer makes, because it is the
  /// difference between a 4 KB push and a 40 MB one over a phone connection.
  /// The edits file always goes: it is what the pipeline reads.
  Future<List<RepoFile>> files({bool includePhotos = true}) async {
    const encoder = JsonEncoder.withIndent('  ');
    final payload = exporter.editsPayload();
    final out = <RepoFile>[];

    if (includePhotos) {
      // Photos first so the manifest can be narrowed to what actually made it
      // into the commit -- a manifest entry pointing at a file that was never
      // uploaded is worse than a missing photo, because it fails silently on
      // the pipeline side.
      final manifest = (payload['photos'] as List).cast<Map<String, dynamic>>();
      final kept = <Map<String, dynamic>>[];
      for (final entry in manifest) {
        final id = entry['releaseId'] as String;
        final file = (entry['file'] as String).substring('photos/'.length);
        final bytes = await photos.read(file);
        if (bytes == null) continue;
        final name = repoPhotoName(id, file);
        out.add(RepoFile('${target.photoDir}/$name', bytes));
        kept.add({...entry, 'file': '${target.photoDir}/$name'});
      }
      payload['photos'] = kept;
      (payload['counts'] as Map<String, dynamic>)['photos'] = kept.length;
    } else {
      payload['photos'] = const [];
      (payload['counts'] as Map<String, dynamic>)['photos'] = 0;
    }

    // The edits file goes last in the list but is the point of the commit;
    // order here only affects upload sequence, and finishing with the small
    // JSON means a push that dies mid-photo never wrote a manifest at all.
    out.add(RepoFile.text(target.path, encoder.convert(payload)));
    return out;
  }

  String commitMessage() =>
      'Catalog corrections from the app: ${exporter.contributionSummary()}';
}
