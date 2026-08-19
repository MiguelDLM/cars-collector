import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/catalog_entry.dart';
import '../models/collector_level.dart';
import '../models/release.dart';
import 'catalog_repository.dart';
import 'collection_store.dart';

enum OwnershipFilter { all, owned, wishlist, missing }

/// Single source of truth for the UI.
class AppState extends ChangeNotifier {
  final CatalogRepository _catalog = CatalogRepository();
  final CollectionStore _store = CollectionStore();

  bool _loading = true;
  String _lang = 'es';
  String _query = '';
  String? _collectionType;
  int? _year;
  OwnershipFilter _ownership = OwnershipFilter.all;
  CollectorLevel _level = CollectorLevel.beginner;
  bool _levelChosen = false;
  List<CatalogEntry> _entries = const [];
  List<CatalogEntry> _results = const [];
  Timer? _debounce;

  bool get isLoading => _loading;
  String get lang => _lang;
  bool get isEs => _lang == 'es';
  String get query => _query;
  String? get collectionType => _collectionType;
  int? get year => _year;
  OwnershipFilter get ownership => _ownership;
  CollectorLevel get level => _level;

  /// False until a level has been picked, which is what shows the first-run
  /// chooser. Changing the level later never returns this to false.
  bool get levelChosen => _levelChosen;

  List<CatalogEntry> get results => _results;
  List<CatalogEntry> get entries => _entries;
  List<Release> get all => _catalog.releases;
  CatalogRepository get catalog => _catalog;

  int get ownedCount => _store.owned.length;
  int get wishlistCount => _store.wishlist.length;
  bool isOwned(String id) => _store.isOwned(id);
  bool isWishlisted(String id) => _store.isWishlisted(id);
  String noteFor(String id) => _store.noteFor(id);

  bool get hasActiveFilter =>
      _query.isNotEmpty ||
      _collectionType != null ||
      _year != null ||
      _ownership != OwnershipFilter.all;

  Future<void> init() async {
    await Future.wait([_catalog.load(), _store.load()]);
    final storedLevel = _store.level;
    _levelChosen = storedLevel != null;
    _level = CollectorLevel.fromName(storedLevel);
    _lang = _store.language ?? _lang;
    _regroup();
    _loading = false;
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    if (_lang == lang) return;
    _lang = lang;
    await _store.setLanguage(lang);
    notifyListeners();
  }

  Future<void> setLevel(CollectorLevel level) async {
    _level = level;
    _levelChosen = true;
    await _store.setLevel(level.name);
    _regroup();
    notifyListeners();
  }

  void _regroup() {
    _entries = CatalogEntry.group(_catalog.releases, _level);
    _apply();
  }

  /// Debounced so a fast typist does not trigger a full scan per keystroke.
  void setQuery(String q) {
    _query = q;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      _apply();
      notifyListeners();
    });
  }

  void setCollectionType(String? t) {
    _collectionType = t;
    _apply();
    notifyListeners();
  }

  void setYear(int? y) {
    _year = y;
    _apply();
    notifyListeners();
  }

  void setOwnership(OwnershipFilter f) {
    _ownership = f;
    _apply();
    notifyListeners();
  }

  void clearFilters() {
    _query = '';
    _collectionType = null;
    _year = null;
    _ownership = OwnershipFilter.all;
    _apply();
    notifyListeners();
  }

  Future<void> toggleOwned(String id) async {
    await _store.toggleOwned(id);
    if (_ownership != OwnershipFilter.all) _apply();
    notifyListeners();
  }

  Future<void> toggleWishlisted(String id) async {
    await _store.toggleWishlisted(id);
    if (_ownership != OwnershipFilter.all) _apply();
    notifyListeners();
  }

  /// How many of a group's members are owned, for the card's progress badge.
  int ownedIn(CatalogEntry entry) =>
      entry.members.where((r) => _store.isOwned(r.id)).length;

  /// Cards a level would show, so the chooser can state the trade-off in
  /// numbers instead of adjectives. Cheap enough to compute on demand: it is
  /// a distinct-count over ids the catalog already carries.
  int cardCountFor(CollectorLevel level) {
    switch (level) {
      case CollectorLevel.pro:
        return _catalog.releases.length;
      case CollectorLevel.beginner:
        return _catalog.releases.map((r) => r.characterId).toSet().length;
      case CollectorLevel.enthusiast:
        return _catalog.releases.map((r) => r.variantId).toSet().length;
    }
  }

  Future<void> setNote(String id, String note) async {
    await _store.setNote(id, note);
    notifyListeners();
  }

  Future<ReleaseDetail?> detail(String id) => _catalog.detail(id);

  /// Releases matching a blind-bag stamp such as `U45A/12`.
  List<Release> decode(String raw) {
    final clean = raw.trim().toUpperCase().replaceAll(RegExp(r'[\s_-]'), '');
    if (clean.isEmpty) return const [];

    final exact = _catalog.releases
        .where((r) =>
            r.blindBagCode.isNotEmpty &&
            r.blindBagCode.toUpperCase().replaceAll(RegExp(r'[\s_-]'), '') ==
                clean)
        .toList();
    if (exact.isNotEmpty) return exact;

    final parsed = BlindBagCode.parse(raw);
    if (parsed == null) return const [];
    return _catalog.releases.where((r) {
      final b = r.blindBagCode.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
      return b.startsWith(parsed.batchPrefix) && b.endsWith(parsed.number);
    }).toList();
  }

  void _apply() {
    final tokens = _query
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    _results = _entries.where((e) {
      // A group matches a facet when ANY of its members does, so filtering by
      // "Color Changers" at Beginner level still surfaces the characters that
      // have one rather than emptying the list.
      if (_collectionType != null &&
          !e.members.any((r) => r.collectionType == _collectionType)) {
        return false;
      }
      if (_year != null && !e.members.any((r) => r.year == _year)) return false;
      switch (_ownership) {
        case OwnershipFilter.owned:
          if (!e.members.any((r) => _store.isOwned(r.id))) return false;
          break;
        case OwnershipFilter.wishlist:
          if (!e.members.any((r) => _store.isWishlisted(r.id))) return false;
          break;
        case OwnershipFilter.missing:
          if (e.members.every((r) => _store.isOwned(r.id))) return false;
          break;
        case OwnershipFilter.all:
          break;
      }
      // searchKey is the union of the members', precomputed at group time.
      for (final t in tokens) {
        if (!e.searchKey.contains(t)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Map<String, int> statsByCollection() {
    final m = <String, int>{};
    for (final r in _catalog.releases) {
      if (_store.isOwned(r.id)) {
        m[r.collectionType] = (m[r.collectionType] ?? 0) + 1;
      }
    }
    return m;
  }

  Map<String, int> totalByCollection() {
    final m = <String, int>{};
    for (final r in _catalog.releases) {
      m[r.collectionType] = (m[r.collectionType] ?? 0) + 1;
    }
    return m;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
