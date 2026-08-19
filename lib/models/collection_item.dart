/// What the collector knows about their own copy of a release.
///
/// Deliberately separate from [Release]: that describes the product Mattel
/// made, this describes the one sitting on the shelf. A release with no
/// [CollectionItem] is simply one the collector has not annotated.
class CollectionItem {
  /// Free-text note. Carried over from the old `release_notes` preference.
  final String note;

  /// What it cost. Null means "not recorded", which is different from 0 --
  /// a car received as a gift is legitimately worth recording at 0.
  final double? price;

  /// Where it was bought: a shop, a marketplace, a swap meet, a person.
  final String boughtAt;

  /// Date of purchase, stored to the day. Time of day is noise here.
  final DateTime? purchaseDate;

  const CollectionItem({
    this.note = '',
    this.price,
    this.boughtAt = '',
    this.purchaseDate,
  });

  static const empty = CollectionItem();

  /// True when there is nothing worth persisting, so the store can drop the
  /// entry instead of keeping an empty object per release.
  bool get isEmpty =>
      note.isEmpty && price == null && boughtAt.isEmpty && purchaseDate == null;

  bool get hasPurchaseInfo =>
      price != null || boughtAt.isNotEmpty || purchaseDate != null;

  CollectionItem copyWith({
    String? note,
    double? price,
    String? boughtAt,
    DateTime? purchaseDate,
    bool clearPrice = false,
    bool clearDate = false,
  }) =>
      CollectionItem(
        note: note ?? this.note,
        price: clearPrice ? null : (price ?? this.price),
        boughtAt: boughtAt ?? this.boughtAt,
        purchaseDate: clearDate ? null : (purchaseDate ?? this.purchaseDate),
      );

  Map<String, dynamic> toJson() => {
        if (note.isNotEmpty) 'n': note,
        if (price != null) 'p': price,
        if (boughtAt.isNotEmpty) 'b': boughtAt,
        // Day precision, so the value stays readable in the prefs blob.
        if (purchaseDate != null)
          'd': purchaseDate!.toIso8601String().substring(0, 10),
      };

  factory CollectionItem.fromJson(Map<String, dynamic> j) => CollectionItem(
        note: (j['n'] as String?) ?? '',
        price: (j['p'] as num?)?.toDouble(),
        boughtAt: (j['b'] as String?) ?? '',
        purchaseDate: j['d'] == null ? null : DateTime.tryParse(j['d'] as String),
      );

  /// Reads the pre-2.1 shape, where the store held a bare note string per id.
  factory CollectionItem.fromLegacyNote(String note) =>
      CollectionItem(note: note);
}
