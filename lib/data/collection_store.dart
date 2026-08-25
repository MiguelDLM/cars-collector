import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/collection_item.dart';
import '../models/custom_release.dart';

/// Per-user collection state.
///
/// This was previously carried inside the bundled `cars_database.json` as the
/// `isCollected`, `isWishlisted`, `condition` and `notes` fields -- 9.3% of the
/// file, with exactly one distinct value each, because a read-only asset can
/// never actually hold a user's data. It lives on the device now.
///
/// Everything the collector creates lives here too: the cars they typed in
/// themselves and the photos they supplied. That is what makes a catalog
/// rebuild safe -- it replaces an asset, and none of this is in it.
class CollectionStore {
  static const _kOwned = 'owned_ids';
  static const _kWish = 'wishlist_ids';
  static const _kNotes = 'release_notes';
  static const _kItems = 'collection_items';
  static const _kCustom = 'custom_releases';
  static const _kPhotos = 'photo_overrides';
  static const _kLevel = 'collector_level';
  static const _kLang = 'language';
  static const _kCurrency = 'currency';

  SharedPreferences? _prefs;
  Set<String> _owned = {};
  Set<String> _wishlist = {};
  Map<String, CollectionItem> _items = {};
  Map<String, CustomRelease> _customs = {};

  /// release id -> filename inside [UserPhotoStore]'s directory.
  Map<String, String> _photos = {};

  String? _level;
  String? _lang;
  String? _currency;

  Set<String> get owned => _owned;
  Set<String> get wishlist => _wishlist;
  List<CustomRelease> get customs => _customs.values.toList();
  Map<String, String> get photoOverrides => _photos;

  /// Every annotated release. Exports need the whole map; the UI only ever
  /// asks for one at a time through [itemFor].
  Map<String, CollectionItem> get items => Map.unmodifiable(_items);

  /// Null until the collector has picked a level, which is what the first-run
  /// chooser keys off.
  String? get level => _level;
  String? get language => _lang;
  String? get currency => _currency;

  bool isOwned(String id) => _owned.contains(id);
  bool isWishlisted(String id) => _wishlist.contains(id);
  CollectionItem itemFor(String id) => _items[id] ?? CollectionItem.empty;
  String noteFor(String id) => itemFor(id).note;
  String? photoOverrideFor(String id) => _photos[id];

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    _owned = (p.getStringList(_kOwned) ?? const []).toSet();
    _wishlist = (p.getStringList(_kWish) ?? const []).toSet();
    _level = p.getString(_kLevel);
    _lang = p.getString(_kLang);
    _currency = p.getString(_kCurrency);
    _items = _readItems(p);
    _customs = {
      for (final c in _decodeList(p.getString(_kCustom))
          .map((j) => CustomRelease.fromJson(j)))
        c.id: c
    };
    _photos = _decodeMap(p.getString(_kPhotos));
  }

  /// Reads the richer per-release record, falling back to the note-only shape
  /// written before purchase details existed. An upgrade must not silently
  /// drop notes somebody typed.
  Map<String, CollectionItem> _readItems(SharedPreferences p) {
    final raw = p.getString(_kItems);
    if (raw != null) {
      return (jsonDecode(raw) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, CollectionItem.fromJson(v as Map<String, dynamic>)));
    }
    final legacy = p.getString(_kNotes);
    if (legacy == null) return {};
    return (jsonDecode(legacy) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, CollectionItem.fromLegacyNote(v as String)));
  }

  static List<Map<String, dynamic>> _decodeList(String? raw) => raw == null
      ? const []
      : (jsonDecode(raw) as List).cast<Map<String, dynamic>>();

  static Map<String, String> _decodeMap(String? raw) => raw == null
      ? {}
      : (jsonDecode(raw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v as String));

  Future<void> toggleOwned(String id) async {
    _owned.contains(id) ? _owned.remove(id) : _owned.add(id);
    // Owning something supersedes wanting it.
    if (_owned.contains(id)) _wishlist.remove(id);
    await _flush();
  }

  Future<void> toggleWishlisted(String id) async {
    _wishlist.contains(id) ? _wishlist.remove(id) : _wishlist.add(id);
    if (_wishlist.contains(id)) _owned.remove(id);
    await _flush();
  }

  /// Sets ownership outright rather than flipping it, for a merge -- which
  /// has to make the keeper owned whether or not it already was, and must not
  /// un-own it by toggling something that was already true.
  Future<void> setOwned(String id, bool value) async {
    if (_owned.contains(id) == value) return;
    await toggleOwned(id);
  }

  Future<void> setWishlisted(String id, bool value) async {
    if (_wishlist.contains(id) == value) return;
    await toggleWishlisted(id);
  }

  /// Drops every trace of a release the catalog no longer carries.
  ///
  /// Used when a maintainer deletes a record or merges it away. Returns the
  /// photo filename left with nothing pointing at it, if any, so the caller can
  /// delete it off disk -- the same contract as [deleteCustom].
  Future<String?> forget(String id) async {
    _owned.remove(id);
    _wishlist.remove(id);
    _items.remove(id);
    final orphanedPhoto = _photos.remove(id);
    await _flush();
    return orphanedPhoto;
  }

  Future<void> setLevel(String level) async {
    _level = level;
    await (_prefs)?.setString(_kLevel, level);
  }

  Future<void> setLanguage(String lang) async {
    _lang = lang;
    await (_prefs)?.setString(_kLang, lang);
  }

  Future<void> setCurrency(String symbol) async {
    _currency = symbol;
    await (_prefs)?.setString(_kCurrency, symbol);
  }

  Future<void> setNote(String id, String note) async =>
      setItem(id, itemFor(id).copyWith(note: note.trim()));

  Future<void> setItem(String id, CollectionItem item) async {
    // An empty record is the absence of a record; storing it would grow the
    // blob with rows that say nothing.
    item.isEmpty ? _items.remove(id) : _items[id] = item;
    await _flush();
  }

  // --- Custom cars ---------------------------------------------------------

  Future<void> saveCustom(CustomRelease car) async {
    _customs[car.id] = car;
    await _flush();
  }

  /// Removes the car and everything hanging off it. Leaving an ownership flag
  /// or a purchase record behind would keep it in the counts forever with no
  /// card to reach it from.
  Future<String?> deleteCustom(String id) async {
    _customs.remove(id);
    _owned.remove(id);
    _wishlist.remove(id);
    _items.remove(id);
    final orphanedPhoto = _photos.remove(id);
    await _flush();
    return orphanedPhoto;
  }

  // --- Photo overrides -----------------------------------------------------

  /// Points [id] at a user-supplied photo, returning the filename it replaced
  /// so the caller can delete it off disk.
  Future<String?> setPhotoOverride(String id, String fileName) async {
    final previous = _photos[id];
    _photos[id] = fileName;
    await _flush();
    return previous;
  }

  Future<String?> clearPhotoOverride(String id) async {
    final previous = _photos.remove(id);
    await _flush();
    return previous;
  }

  // --- Wholesale replacement ----------------------------------------------

  /// Discards everything the collector has and installs the arguments in
  /// its place, returning the photo filenames left with nothing pointing at
  /// them so the caller can delete them off disk.
  ///
  /// Destructive by design: a restore is "make this device look like that
  /// backup", and merging would silently keep records the backup does not have
  /// -- leaving a device that matches neither state. The warning that this
  /// wipes things belongs in the UI, before the call.
  ///
  /// One flush at the end rather than one per collection, so a crash midway
  /// cannot leave half the old state beside half the new.
  Future<List<String>> replaceAll({
    required Set<String> owned,
    required Set<String> wishlist,
    required Map<String, CollectionItem> items,
    required List<CustomRelease> customs,
    required Map<String, String> photos,
    String? currency,
    String? level,
  }) async {
    final orphaned = _photos.values.toSet()..removeAll(photos.values);

    _owned = {...owned};
    _wishlist = {...wishlist};
    _items = {...items};
    _customs = {for (final c in customs) c.id: c};
    _photos = {...photos};

    final p = _prefs;
    if (currency != null) {
      _currency = currency;
      await p?.setString(_kCurrency, currency);
    }
    if (level != null) {
      _level = level;
      await p?.setString(_kLevel, level);
    }
    await _flush();
    return orphaned.toList();
  }

  Future<void> _flush() async {
    final p = _prefs;
    if (p == null) return;
    await p.setStringList(_kOwned, _owned.toList());
    await p.setStringList(_kWish, _wishlist.toList());
    await p.setString(
        _kItems, jsonEncode(_items.map((k, v) => MapEntry(k, v.toJson()))));
    await p.setString(_kCustom,
        jsonEncode(_customs.values.map((c) => c.toJson()).toList()));
    await p.setString(_kPhotos, jsonEncode(_photos));
    // The note-only key is what an older build reads. Keep it in step so a
    // downgrade degrades to "notes survive" instead of "notes vanish".
    await p.setString(
        _kNotes,
        jsonEncode({
          for (final e in _items.entries)
            if (e.value.note.isNotEmpty) e.key: e.value.note
        }));
  }
}
