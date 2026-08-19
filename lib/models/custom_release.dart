import 'release.dart';

/// A car the collector added by hand.
///
/// The catalog covers Mattel's mainline lines, but a shelf holds more than
/// that: regional exclusives, older Disney Store castings, knock-offs, a car
/// nobody has catalogued yet. Rather than bolt a parallel list onto the UI,
/// a custom converts into a [Release] and travels through the same grid,
/// search, filters and detail sheet as everything else.
///
/// Unlike catalog records these are mutable and live wholly in
/// `SharedPreferences`, so a catalog update never touches them.
class CustomRelease {
  final String id;
  final String name;
  final int year;
  final String code;
  final String collectionType;
  final String movie;
  final String rarity;
  final String castingName;

  const CustomRelease({
    required this.id,
    required this.name,
    required this.year,
    this.code = '',
    this.collectionType = '',
    this.movie = '',
    this.rarity = 'Standard',
    this.castingName = '',
  });

  /// Ids are prefixed so nothing can collide with a catalog id, and so a
  /// glance at a stored id says where the record came from.
  static const idPrefix = 'custom_';

  static bool isCustomId(String id) => id.startsWith(idPrefix);

  static String newId() =>
      '$idPrefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  /// The label shown where the catalog would show a line name.
  static const defaultCollectionType = 'Personalizados';

  CustomRelease copyWith({
    String? name,
    int? year,
    String? code,
    String? collectionType,
    String? movie,
    String? rarity,
    String? castingName,
  }) =>
      CustomRelease(
        id: id,
        name: name ?? this.name,
        year: year ?? this.year,
        code: code ?? this.code,
        collectionType: collectionType ?? this.collectionType,
        movie: movie ?? this.movie,
        rarity: rarity ?? this.rarity,
        castingName: castingName ?? this.castingName,
      );

  /// A custom carries no photo filename: its picture, if any, is a user photo
  /// resolved by id the same way an override on a catalog record is. That is
  /// what lets one code path serve both.
  ///
  /// [characterId] and [variantId] are -1 so grouping gives each custom its own
  /// bucket at every collector level -- there is no reliable way to tell that
  /// a hand-typed "Rayo McQueen" is the catalog's Lightning McQueen.
  Release toRelease() => Release(
        id: id,
        nameEn: name,
        nameEs: name,
        year: year,
        code: code,
        collectionType:
            collectionType.isEmpty ? defaultCollectionType : collectionType,
        movie: movie,
        rarity: rarity.isEmpty ? 'Standard' : rarity,
        castingName: castingName,
        blindBagCode: '',
        photo: null,
        characterId: -1,
        variantId: -1,
        isCustom: true,
      );

  Map<String, dynamic> toJson() => {
        'i': id,
        'n': name,
        'y': year,
        if (code.isNotEmpty) 'c': code,
        if (collectionType.isNotEmpty) 't': collectionType,
        if (movie.isNotEmpty) 'm': movie,
        if (rarity.isNotEmpty && rarity != 'Standard') 'r': rarity,
        if (castingName.isNotEmpty) 'k': castingName,
      };

  factory CustomRelease.fromJson(Map<String, dynamic> j) => CustomRelease(
        id: j['i'] as String,
        name: (j['n'] as String?) ?? '',
        year: (j['y'] as num?)?.toInt() ?? DateTime.now().year,
        code: (j['c'] as String?) ?? '',
        collectionType: (j['t'] as String?) ?? '',
        movie: (j['m'] as String?) ?? '',
        rarity: (j['r'] as String?) ?? 'Standard',
        castingName: (j['k'] as String?) ?? '',
      );
}
