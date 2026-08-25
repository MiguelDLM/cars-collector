import 'catalog_edit.dart';

/// A single die-cast release.
///
/// Fields are read from the interned `catalog.json` schema: repeated strings
/// (collection type, movie, rarity, casting name, photo file) are stored once
/// in lookup tables and referenced by index, so this object holds the resolved
/// values while the on-disk payload stays small.
class Release {
  final String id;
  final String nameEn;
  final String nameEs;
  final int year;
  final String code;
  final String collectionType;
  final String movie;
  final String rarity;
  final String castingName;
  final String blindBagCode;

  /// Index into the catalog's character table. Every release of the same
  /// character shares it, whatever the deco, line or year.
  final int characterId;

  /// Group id for a distinct product: character + deco + line, ignoring year
  /// and packaging re-releases.
  final int variantId;

  /// Filename inside `assets/photos/`, or null when no verified toy
  /// photograph exists for this release yet.
  final String? photo;

  /// True for a car the collector typed in themselves. Customs live only on
  /// the device, are never grouped with catalog records, and are the only
  /// releases that can be edited or deleted outright.
  final bool isCustom;

  /// Lowercased haystack precomputed once at load time. Searching 3,400
  /// records per keystroke against freshly lowercased strings was the main
  /// source of input lag, so the cost is paid once here instead.
  final String searchKey;

  Release({
    required this.id,
    required this.nameEn,
    required this.nameEs,
    required this.year,
    required this.code,
    required this.collectionType,
    required this.movie,
    required this.rarity,
    required this.castingName,
    required this.blindBagCode,
    required this.photo,
    required this.characterId,
    required this.variantId,
    this.isCustom = false,
  }) : searchKey = [
          nameEn,
          nameEs,
          code,
          blindBagCode,
          castingName,
          collectionType,
          movie,
          '$year',
        ].join(' ').toLowerCase();

  /// This release with a maintainer's corrections laid over it.
  ///
  /// Returns the same instance when [edit] changes nothing, so applying an
  /// empty overlay over 2,672 records allocates nothing and the catalog list
  /// is untouched.
  Release withEdit(CatalogEdit? edit) {
    if (edit == null || edit.isEmpty) return this;
    return Release(
      id: id,
      nameEn: edit.nameEn ?? nameEn,
      // An English edit carries into Spanish only when the two were the same
      // string to begin with -- i.e. the record never had a translation. Where
      // one exists it is the name the app actually shows, and silently
      // replacing it with English would be a regression dressed as a fix.
      nameEs: edit.nameEs ??
          (nameEs == nameEn ? (edit.nameEn ?? nameEs) : nameEs),
      year: edit.year ?? year,
      code: edit.code ?? code,
      collectionType: edit.collectionType ?? collectionType,
      movie: edit.movie ?? movie,
      rarity: edit.rarity ?? rarity,
      castingName: edit.castingName ?? castingName,
      blindBagCode: edit.blindBagCode ?? blindBagCode,
      photo: photo,
      characterId: characterId,
      variantId: variantId,
      isCustom: isCustom,
    );
  }

  String get assetPath =>
      photo == null ? '' : 'assets/photos/$photo';

  bool get hasPhoto => photo != null;

  String name(String lang) => lang == 'es' && nameEs.isNotEmpty ? nameEs : nameEn;

  factory Release.fromRow(Map<String, dynamic> r, CatalogLookups l) {
    final nameEn = r['n'] as String;
    return Release(
      id: r['i'] as String,
      nameEn: nameEn,
      nameEs: (r['s'] as String?) ?? nameEn,
      year: r['y'] as int,
      code: (r['c'] as String?) ?? '',
      collectionType: l.collectionType(r['t'] as int? ?? -1),
      movie: l.movie(r['m'] as int? ?? -1),
      rarity: l.rarity(r['r'] as int? ?? -1),
      castingName: l.casting(r['k'] as int? ?? -1),
      blindBagCode: (r['b'] as String?) ?? '',
      photo: l.photo(r['p'] as int? ?? -1),
      characterId: r['ch'] as int? ?? -1,
      variantId: r['vr'] as int? ?? -1,
    );
  }
}

/// Index-addressed string tables shared by every release.
class CatalogLookups {
  final List<String> collectionTypes;
  final List<String> movies;
  final List<String> rarities;
  final List<String> castings;
  final List<String> photos;
  final List<String> characters;

  const CatalogLookups({
    required this.collectionTypes,
    required this.movies,
    required this.rarities,
    required this.castings,
    required this.photos,
    required this.characters,
  });

  static String _at(List<String> table, int i) =>
      (i < 0 || i >= table.length) ? '' : table[i];

  String collectionType(int i) => _at(collectionTypes, i);
  String movie(int i) => _at(movies, i);
  String rarity(int i) => _at(rarities, i);
  String casting(int i) => _at(castings, i);
  String? photo(int i) => (i < 0 || i >= photos.length) ? null : photos[i];
  String character(int i) => _at(characters, i);

  factory CatalogLookups.fromJson(Map<String, dynamic> j) {
    List<String> list(String k) =>
        ((j[k] as List?) ?? const []).cast<String>();
    return CatalogLookups(
      collectionTypes: list('collectionType'),
      movies: list('movie'),
      rarities: list('rarity'),
      castings: list('casting'),
      photos: list('photo'),
      characters: list('character'),
    );
  }
}

/// Fields only the detail sheet reads. Loaded from `details.json` on demand so
/// they stay out of the startup payload.
class ReleaseDetail {
  final String descriptionEn;
  final String descriptionEs;
  final String seriesNumber;
  final String releaseDate;
  final String packagingCode;
  final String stampCode;
  final String castingId;

  const ReleaseDetail({
    this.descriptionEn = '',
    this.descriptionEs = '',
    this.seriesNumber = '',
    this.releaseDate = '',
    this.packagingCode = '',
    this.stampCode = '',
    this.castingId = '',
  });

  String description(String lang) =>
      lang == 'es' && descriptionEs.isNotEmpty ? descriptionEs : descriptionEn;

  factory ReleaseDetail.fromJson(Map<String, dynamic> j) => ReleaseDetail(
        descriptionEn: (j['de'] as String?) ?? '',
        descriptionEs: (j['ds'] as String?) ?? '',
        seriesNumber: (j['sn'] as String?) ?? '',
        releaseDate: (j['rd'] as String?) ?? '',
        packagingCode: (j['pk'] as String?) ?? '',
        stampCode: (j['st'] as String?) ?? '',
        castingId: (j['ci'] as String?) ?? '',
      );
}
