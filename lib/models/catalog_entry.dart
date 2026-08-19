import 'collector_level.dart';
import 'release.dart';

/// One card in the browse list.
///
/// At Pro level an entry wraps a single release. At the other levels it wraps a
/// whole group -- every release of a character, or every year re-release of one
/// product -- fronted by one representative. Nothing is hidden: [members]
/// carries the rest, and the detail sheet lists them.
class CatalogEntry {
  final Release representative;
  final List<Release> members;

  /// Union of the members' search keys, so searching "dinoco" still finds the
  /// McQueen card at Beginner level even though the representative is not the
  /// Dinoco deco.
  final String searchKey;

  CatalogEntry({required this.representative, required this.members})
      : searchKey = members.map((r) => r.searchKey).join(' ');

  String get id => representative.id;
  bool get isGroup => members.length > 1;
  int get count => members.length;

  /// Lines this group spans, for the subtitle on a grouped card.
  List<String> get collectionTypes {
    final seen = <String>{};
    for (final r in members) {
      if (r.collectionType.isNotEmpty) seen.add(r.collectionType);
    }
    return seen.toList()..sort();
  }

  int get earliestYear =>
      members.map((r) => r.year).reduce((a, b) => a < b ? a : b);
  int get latestYear =>
      members.map((r) => r.year).reduce((a, b) => a > b ? a : b);

  /// Builds the browse list for [level] out of [releases].
  ///
  /// Grouping runs once at load time rather than per keystroke; over ~3,500
  /// records that is a few milliseconds, and it keeps filtering afterwards a
  /// flat scan.
  static List<CatalogEntry> group(List<Release> releases, CollectorLevel level) {
    if (level == CollectorLevel.pro) {
      return releases
          .map((r) => CatalogEntry(representative: r, members: [r]))
          .toList(growable: false);
    }

    final buckets = <int, List<Release>>{};
    for (final r in releases) {
      final key = level == CollectorLevel.beginner ? r.characterId : r.variantId;
      // A record with no key (-1) would otherwise collapse into one giant
      // bucket, so give it a private one.
      final bucket = key < 0 ? -r.id.hashCode.abs() - 1 : key;
      buckets.putIfAbsent(bucket, () => []).add(r);
    }

    final entries = <CatalogEntry>[];
    for (final group in buckets.values) {
      group.sort(_representativeFirst);
      entries.add(CatalogEntry(representative: group.first, members: group));
    }
    // Preserve the catalog's original ordering by where each group's
    // representative sat, so the list does not reshuffle between levels.
    final position = {
      for (var i = 0; i < releases.length; i++) releases[i].id: i
    };
    entries.sort((a, b) =>
        position[a.representative.id]!.compareTo(position[b.representative.id]!));
    return entries;
  }

  /// A group is fronted by the card that shows best: one with a photo first,
  /// then the mainline release, then the newest.
  static int _representativeFirst(Release a, Release b) {
    if (a.hasPhoto != b.hasPhoto) return a.hasPhoto ? -1 : 1;
    final aMain = a.collectionType == 'Mainline 1:55';
    final bMain = b.collectionType == 'Mainline 1:55';
    if (aMain != bMain) return aMain ? -1 : 1;
    if (a.year != b.year) return b.year.compareTo(a.year);
    return a.id.compareTo(b.id);
  }
}
