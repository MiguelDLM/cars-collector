/// Corrections a maintainer made to the shipped catalog, from inside the app.
///
/// The catalog is a read-only asset rebuilt by the Python pipeline, so nothing
/// here rewrites it. These are recorded as an *overlay*: a small set of
/// deltas kept on the device, applied over the asset every time it loads, and
/// pushed to the repository so the next rebuild folds them in for everyone.
///
/// That indirection is what makes the feature safe. A wrong edit costs one
/// undo rather than a corrupted asset, the shipped file stays byte-identical
/// to what the pipeline produced, and the diff a maintainer reviews on GitHub
/// is the list of corrections rather than 2,672 unchanged records.
library;

/// Field-level corrections to one release. A null field means "leave the
/// catalog's value alone", which is why every field is nullable rather than
/// defaulting to the empty string -- clearing a code and not touching it are
/// different intentions.
class CatalogEdit {
  final String? nameEn;
  final String? nameEs;
  final int? year;
  final String? code;
  final String? collectionType;
  final String? movie;
  final String? rarity;
  final String? castingName;
  final String? blindBagCode;

  const CatalogEdit({
    this.nameEn,
    this.nameEs,
    this.year,
    this.code,
    this.collectionType,
    this.movie,
    this.rarity,
    this.castingName,
    this.blindBagCode,
  });

  static const empty = CatalogEdit();

  /// True when this carries no correction at all. An empty edit is the absence
  /// of an edit, and storing one would put a row in the overlay -- and a line
  /// in the pushed diff -- that says nothing.
  bool get isEmpty =>
      nameEn == null &&
      nameEs == null &&
      year == null &&
      code == null &&
      collectionType == null &&
      movie == null &&
      rarity == null &&
      castingName == null &&
      blindBagCode == null;

  /// Fields this edit actually changes, for the "3 campos" label in the UI.
  int get fieldCount => [
        nameEn,
        nameEs,
        year,
        code,
        collectionType,
        movie,
        rarity,
        castingName,
        blindBagCode
      ].where((v) => v != null).length;

  Map<String, dynamic> toJson() => {
        if (nameEn != null) 'nameEn': nameEn,
        if (nameEs != null) 'nameEs': nameEs,
        if (year != null) 'year': year,
        if (code != null) 'code': code,
        if (collectionType != null) 'collectionType': collectionType,
        if (movie != null) 'movie': movie,
        if (rarity != null) 'rarity': rarity,
        if (castingName != null) 'castingName': castingName,
        if (blindBagCode != null) 'blindBagCode': blindBagCode,
      };

  factory CatalogEdit.fromJson(Map<String, dynamic> j) => CatalogEdit(
        nameEn: j['nameEn'] as String?,
        nameEs: j['nameEs'] as String?,
        year: (j['year'] as num?)?.toInt(),
        code: j['code'] as String?,
        collectionType: j['collectionType'] as String?,
        movie: j['movie'] as String?,
        rarity: j['rarity'] as String?,
        castingName: j['castingName'] as String?,
        blindBagCode: j['blindBagCode'] as String?,
      );
}

/// Every correction on the device, in one value.
///
/// Deletions and merges are kept apart even though both make a record vanish
/// from the grid. A deletion says the record should never have existed -- a
/// scraper invention, a product nobody can find. A merge says it exists but is
/// the same object as another row, and names which row survives. The pipeline
/// treats them differently, and so does anyone reading the diff.
class CatalogOverlay {
  final Map<String, CatalogEdit> edits;
  final Set<String> deleted;

  /// Losing release id -> the id that absorbs it.
  final Map<String, String> mergedInto;

  const CatalogOverlay({
    this.edits = const {},
    this.deleted = const {},
    this.mergedInto = const {},
  });

  static const empty = CatalogOverlay();

  bool get isEmpty => edits.isEmpty && deleted.isEmpty && mergedInto.isEmpty;
  int get changeCount => edits.length + deleted.length + mergedInto.length;

  /// True when [id] should not appear in the catalog at all.
  bool hides(String id) => deleted.contains(id) || mergedInto.containsKey(id);

  /// Ids merged into [keeper], so the detail sheet can say what it absorbed.
  List<String> absorbedBy(String keeper) => mergedInto.entries
      .where((e) => e.value == keeper)
      .map((e) => e.key)
      .toList();

  CatalogOverlay copyWith({
    Map<String, CatalogEdit>? edits,
    Set<String>? deleted,
    Map<String, String>? mergedInto,
  }) =>
      CatalogOverlay(
        edits: edits ?? this.edits,
        deleted: deleted ?? this.deleted,
        mergedInto: mergedInto ?? this.mergedInto,
      );

  Map<String, dynamic> toJson() => {
        'edits': {for (final e in edits.entries) e.key: e.value.toJson()},
        'deleted': deleted.toList()..sort(),
        'mergedInto': mergedInto,
      };

  factory CatalogOverlay.fromJson(Map<String, dynamic> j) => CatalogOverlay(
        edits: ((j['edits'] as Map?) ?? const {}).map((k, v) => MapEntry(
            k as String, CatalogEdit.fromJson((v as Map).cast<String, dynamic>()))),
        deleted: ((j['deleted'] as List?) ?? const []).cast<String>().toSet(),
        mergedInto: ((j['mergedInto'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, v as String)),
      );
}
