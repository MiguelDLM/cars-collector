import '../models/release.dart';

/// Why a set of records looks like one product.
///
/// Ordered strongest first; the list the maintainer reviews is sorted by this
/// so the obvious merges are dispatched before the judgement calls.
enum DuplicateReason {
  /// Same manufacturer SKU and same character. Mattel does not issue one code
  /// for two products, so this is as close to proof as the data gets.
  sameCode,

  /// Identical names once batch suffixes and punctuation are stripped, in the
  /// same year. The classic "(Mainline 1:55)" pair.
  sameNameAndYear,

  /// The pipeline already decided these are one product in one line, and they
  /// share a year -- so the only thing separating them is packaging noise.
  sameVariantAndYear,
}

extension DuplicateReasonLabel on DuplicateReason {
  String labelFor(String lang) {
    final es = lang == 'es';
    switch (this) {
      case DuplicateReason.sameCode:
        return es ? 'Mismo código y personaje' : 'Same code and character';
      case DuplicateReason.sameNameAndYear:
        return es ? 'Mismo nombre y año' : 'Same name and year';
      case DuplicateReason.sameVariantAndYear:
        return es ? 'Misma variante y año' : 'Same variant and year';
    }
  }
}

/// Records that look like one product, with the reason they were grouped.
class DuplicateGroup {
  final DuplicateReason reason;
  final List<Release> members;

  const DuplicateGroup({required this.reason, required this.members});

  Release get suggestedKeeper => DuplicateFinder.preferredKeeper(members);

  /// A stable identity for the group, so a "dismissed" mark survives a rescan
  /// even though the groups are rebuilt from scratch each time.
  String get key {
    final ids = members.map((r) => r.id).toList()..sort();
    return '${reason.name}:${ids.join('|')}';
  }
}

/// Finds records that are probably one product entered twice.
///
/// The Python pipeline already collapses the duplicates it can prove -- exact
/// name matches, shared SKUs, fabricated codes. What is left needs a human
/// looking at two rows and deciding, which is exactly what this surfaces. It
/// proposes; it never merges on its own.
class DuplicateFinder {
  /// A Mattel SKU: letters then digits, optionally suffixed. The same shape
  /// `tools/clean_catalog.py` accepts, so the app and the pipeline agree on
  /// what counts as a real code rather than a placeholder.
  static final _realCode = RegExp(r'^[A-Z]{1,4}\d{2,5}([-/][A-Z0-9]+)?$');

  static bool hasRealCode(String code) =>
      _realCode.hasMatch(code.trim().toUpperCase());

  /// The record a merge should keep by default: the one with a photo, then the
  /// one with a real code, then the mainline, then the oldest -- the oldest
  /// because a re-release is the copy and the first printing is the original.
  ///
  /// Lives here rather than on [DuplicateGroup] because a merge no longer
  /// needs a detected group: any selection the maintainer makes by hand gets
  /// the same default, and one rule in one place is what keeps the two routes
  /// from drifting apart.
  static Release preferredKeeper(List<Release> members) {
    final sorted = [...members]..sort((a, b) {
        if (a.hasPhoto != b.hasPhoto) return a.hasPhoto ? -1 : 1;
        final ac = hasRealCode(a.code);
        final bc = hasRealCode(b.code);
        if (ac != bc) return ac ? -1 : 1;
        final am = a.collectionType == 'Mainline 1:55';
        final bm = b.collectionType == 'Mainline 1:55';
        if (am != bm) return am ? -1 : 1;
        if (a.year != b.year) return a.year.compareTo(b.year);
        return a.id.compareTo(b.id);
      });
    return sorted.first;
  }

  /// Name with the bits that vary between duplicate entries removed:
  /// parenthesised batch and line suffixes, punctuation, and case.
  static String normalizeName(String name) => name
      .replaceAll(RegExp(r'\(.*?\)'), ' ')
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Scans [releases] and returns the candidate groups, strongest first.
  ///
  /// Each record lands in at most one group. Without that a "(Mainline 1:55)"
  /// pair sharing a code would be reported three times over, and merging it
  /// once would leave two stale rows in the list.
  static List<DuplicateGroup> scan(List<Release> releases) {
    final claimed = <String>{};
    final groups = <DuplicateGroup>[];

    void collect(
      DuplicateReason reason,
      String? Function(Release) keyOf,
    ) {
      final buckets = <String, List<Release>>{};
      for (final r in releases) {
        // Customs are the collector's own rows, not catalog records; merging
        // one into a catalog release would delete data they typed by hand.
        if (r.isCustom || claimed.contains(r.id)) continue;
        final key = keyOf(r);
        if (key == null) continue;
        buckets.putIfAbsent(key, () => []).add(r);
      }
      for (final members in buckets.values) {
        if (members.length < 2) continue;
        for (final r in members) {
          claimed.add(r.id);
        }
        groups.add(DuplicateGroup(reason: reason, members: members));
      }
    }

    collect(DuplicateReason.sameCode, (r) {
      final code = r.code.trim().toUpperCase();
      if (!hasRealCode(code) || r.characterId < 0) return null;
      return '$code#${r.characterId}';
    });

    collect(DuplicateReason.sameNameAndYear, (r) {
      final name = normalizeName(r.nameEn);
      if (name.isEmpty) return null;
      return '$name#${r.year}';
    });

    collect(DuplicateReason.sameVariantAndYear, (r) {
      if (r.variantId < 0) return null;
      return '${r.variantId}#${r.year}#${r.collectionType}';
    });

    // Within a reason, biggest groups first: collapsing a run of five is worth
    // more attention than a pair, and it is the one most likely to be a
    // systematic pipeline fault rather than a one-off.
    groups.sort((a, b) {
      final byReason = a.reason.index.compareTo(b.reason.index);
      if (byReason != 0) return byReason;
      final bySize = b.members.length.compareTo(a.members.length);
      if (bySize != 0) return bySize;
      return a.members.first.nameEn.compareTo(b.members.first.nameEn);
    });
    return groups;
  }
}
