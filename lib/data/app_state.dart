import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/catalog_edit.dart';
import '../models/catalog_entry.dart';
import '../models/collection_item.dart';
import '../models/collector_level.dart';
import '../models/custom_release.dart';
import '../models/release.dart';
import 'app_info.dart';
import 'catalog_repository.dart';
import 'collection_store.dart';
import 'dev_settings.dart';
import 'export_service.dart';
import 'import_service.dart';
import 'user_photo_store.dart';

enum OwnershipFilter { all, owned, wishlist, missing }

/// Single source of truth for the UI.
class AppState extends ChangeNotifier {
  final CatalogRepository _catalog = CatalogRepository();
  final CollectionStore _store = CollectionStore();
  final UserPhotoStore _photos = UserPhotoStore();
  final CatalogOverlayStore _overlayStore = CatalogOverlayStore();
  final DevSettings _dev = DevSettings();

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

  /// Developer-only settings and the GitHub target. Held here rather than
  /// provided separately so every screen that already has [AppState] can reach
  /// them without a second provider in the tree.
  DevSettings get dev => _dev;

  UserPhotoStore get userPhotos => _photos;

  /// The maintainer's corrections to the shipped catalog.
  CatalogOverlay get overlay => _catalog.overlay;

  int get ownedCount => _store.owned.length;
  int get wishlistCount => _store.wishlist.length;
  bool isOwned(String id) => _store.isOwned(id);
  bool isWishlisted(String id) => _store.isWishlisted(id);
  String noteFor(String id) => _store.noteFor(id);
  CollectionItem itemFor(String id) => _store.itemFor(id);

  /// Currency symbol prices are shown in. A bare number on a purchase record
  /// is ambiguous the moment the collector buys anything abroad.
  String get currency => _store.currency ?? '€';

  int get customCount => _catalog.custom.length;

  /// Owned records that came from the shipped catalog. Pairs with
  /// [bundledCount] so the completion bar compares like with like.
  int get ownedBundledCount =>
      _store.owned.where((id) => !CustomRelease.isCustomId(id)).length;

  /// How many releases the shipped catalog holds. Progress is measured against
  /// this rather than [all] so adding a custom car cannot push the percentage
  /// down.
  int get bundledCount => _catalog.bundled.length;

  /// Absolute path to the collector's own photo for [id], or null if they have
  /// not supplied one. Used for both replaced catalog photos and custom cars.
  String? photoPathFor(String id) {
    final file = _store.photoOverrideFor(id);
    return file == null ? null : _photos.pathFor(file);
  }

  bool hasPhotoOverride(String id) => _store.photoOverrideFor(id) != null;

  bool get hasActiveFilter =>
      _query.isNotEmpty ||
      _collectionType != null ||
      _year != null ||
      _ownership != OwnershipFilter.all;

  Future<void> init() async {
    await Future.wait([
      _catalog.load(),
      _store.load(),
      _photos.init(),
      _overlayStore.load(),
      _dev.load(),
      AppInfo.load(),
    ]);
    // Corrections before customs: both feed _rebuild, and applying the overlay
    // first means the combined list is computed once rather than twice.
    _catalog.setOverlay(_overlayStore.overlay);
    _dev.addListener(notifyListeners);
    _catalog.setCustom(_store.customs.map((c) => c.toRelease()).toList());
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

  Future<void> setItem(String id, CollectionItem item) async {
    await _store.setItem(id, item);
    notifyListeners();
  }

  Future<void> setCurrency(String symbol) async {
    await _store.setCurrency(symbol);
    notifyListeners();
  }

  // --- Custom cars ---------------------------------------------------------

  /// Looks up the editable record behind a custom card. Null for a catalog
  /// release, which is what the UI checks before offering "edit".
  CustomRelease? customById(String id) {
    for (final c in _store.customs) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Adds or updates a hand-typed car. New ones are marked owned: a collector
  /// types in a car because it is on their shelf, and making them tick it
  /// afterwards is a step that serves nothing.
  Future<void> saveCustom(CustomRelease car, {bool markOwned = false}) async {
    await _store.saveCustom(car);
    if (markOwned && !_store.isOwned(car.id)) await _store.toggleOwned(car.id);
    _syncCustoms();
    notifyListeners();
  }

  Future<void> deleteCustom(String id) async {
    final orphanedPhoto = await _store.deleteCustom(id);
    await _photos.delete(orphanedPhoto);
    _syncCustoms();
    notifyListeners();
  }

  void _syncCustoms() {
    _catalog.setCustom(_store.customs.map((c) => c.toRelease()).toList());
    _regroup();
  }

  // --- Exports -------------------------------------------------------------

  /// Builds an exporter over the live stores.
  ///
  /// Made on demand rather than held as a field: it owns no state, and the
  /// temporary directory is only worth resolving when something is actually
  /// being exported.
  Future<ExportService> exporter() async => ExportService(
        catalog: _catalog,
        store: _store,
        photos: _photos,
        tempDir: await getTemporaryDirectory(),
      );

  /// True when there is anything worth exporting, so the UI can explain the
  /// emptiness instead of handing over a file with no rows in it.
  bool get hasAnythingToExport =>
      _store.owned.isNotEmpty ||
      _store.wishlist.isNotEmpty ||
      _store.customs.isNotEmpty ||
      _store.photoOverrides.isNotEmpty;

  int get replacedPhotoCount => _store.photoOverrides.length;

  // --- Restore -------------------------------------------------------------

  /// What restoring [preview] would displace, so the confirmation can put a
  /// number on what is about to be lost rather than saying "your data".
  Map<String, int> get currentTotals => {
        'owned': _store.owned.length,
        'wishlist': _store.wishlist.length,
        'custom': _store.customs.length,
        'items': _store.items.length,
        'photos': _store.photoOverrides.length,
      };

  /// Replaces the entire collection with a backup's contents.
  ///
  /// Photos first, then the store: a photo file written for an override that
  /// never lands is a stray file, while an override pointing at a file that
  /// was never written is a broken card. The cheaper failure goes first.
  Future<void> restore(ImportPreview preview) async {
    await _photos.deleteAll();
    for (final e in preview.photoBytes.entries) {
      await _photos.writeNamed(e.key, e.value);
    }

    await _store.replaceAll(
      owned: preview.owned,
      wishlist: preview.wishlist,
      items: preview.items,
      customs: preview.customs,
      photos: preview.photos,
      currency: preview.currency,
      level: preview.level,
    );

    _level = CollectorLevel.fromName(_store.level);
    _levelChosen = _store.level != null;
    _syncCustoms();
    notifyListeners();
  }

  // --- Photos --------------------------------------------------------------

  /// Stores [bytes] as the photo for [id], replacing any previous one.
  ///
  /// Used for a catalog record whose shipped photo is wrong and for a custom
  /// car that has none; from here down they are the same operation.
  Future<void> setPhotoBytes(String id, List<int> bytes,
      {String extension = 'jpg'}) async {
    final name = await _photos.save(id, bytes, extension: extension);
    final previous = await _store.setPhotoOverride(id, name);
    await _photos.delete(previous);
    notifyListeners();
  }

  Future<void> setPhotoFromFile(String id, String sourcePath) async {
    final name = await _photos.saveFrom(id, sourcePath);
    final previous = await _store.setPhotoOverride(id, name);
    await _photos.delete(previous);
    notifyListeners();
  }

  /// Drops the collector's photo, revealing the catalog's again.
  Future<void> clearPhotoOverride(String id) async {
    final previous = await _store.clearPhotoOverride(id);
    await _photos.delete(previous);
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

  // --- Progress, in the unit the current level browses in -------------------

  /// Cards from the shipped catalog at the current level. A custom car is the
  /// collector's own addition, so it never counts towards completing the
  /// catalog -- adding one must not make the bar fall.
  Iterable<CatalogEntry> get _bundledEntries =>
      _entries.where((e) => !e.representative.isCustom);

  /// Cards the collector has at least one of.
  ///
  /// "At least one" rather than "all", because that is what the Mine tab
  /// lists and the two numbers have to agree. At Beginner level owning any
  /// Luigi is owning Luigi.
  int get levelOwnedCount =>
      _bundledEntries.where((e) => ownedIn(e) > 0).length;

  int get levelTotalCount => _bundledEntries.length;

  /// Owned cards per collection line, at the current level.
  ///
  /// A grouped card is counted against every line its members span: at
  /// Beginner level a character with both a Mini Racer and a mainline is
  /// progress on both lines. The per-line totals therefore sum to more than
  /// [levelTotalCount], which is correct -- they answer "how much of this
  /// line do I have", not "how do the lines partition the catalog".
  Map<String, int> statsByCollection() => _byCollection(ownedOnly: true);

  Map<String, int> totalByCollection() => _byCollection(ownedOnly: false);

  Map<String, int> _byCollection({required bool ownedOnly}) {
    final m = <String, int>{};
    for (final e in _entries) {
      final lines = <String>{};
      for (final r in e.members) {
        if (r.collectionType.isEmpty) continue;
        if (ownedOnly && !_store.isOwned(r.id)) continue;
        lines.add(r.collectionType);
      }
      for (final line in lines) {
        m[line] = (m[line] ?? 0) + 1;
      }
    }
    return m;
  }

  // --- Developer corrections to the catalog --------------------------------

  /// Applies field-level corrections to a shipped record.
  ///
  /// An edit that changes nothing removes the overlay row instead of storing an
  /// empty one, which is how a maintainer undoes a correction: reopen the form,
  /// put the original values back, save.
  Future<void> editRelease(String id, CatalogEdit edit) async {
    final edits = {..._catalog.overlay.edits};
    edit.isEmpty ? edits.remove(id) : edits[id] = edit;
    await _applyOverlay(_catalog.overlay.copyWith(edits: edits));
  }

  /// The correction currently applied to [id], for pre-filling the editor.
  CatalogEdit editFor(String id) =>
      _catalog.overlay.edits[id] ?? CatalogEdit.empty;

  /// Marks a shipped record as one that should not exist.
  ///
  /// The collector's own flags for it go too. Leaving an ownership tick behind
  /// would keep the record in the counts with no card to reach it from -- the
  /// same reason [deleteCustom] clears them.
  Future<void> deleteRelease(String id) async {
    final deleted = {..._catalog.overlay.deleted, id};
    await _photos.delete(await _store.forget(id));
    await _applyOverlay(_catalog.overlay.copyWith(deleted: deleted));
  }

  /// Puts a deleted or merged-away record back in the catalog.
  Future<void> restoreRelease(String id) async {
    final deleted = {..._catalog.overlay.deleted}..remove(id);
    final merged = {..._catalog.overlay.mergedInto}..remove(id);
    await _applyOverlay(_catalog.overlay
        .copyWith(deleted: deleted, mergedInto: merged));
  }

  /// Folds [losers] into [keeper].
  ///
  /// Ownership transfers rather than disappearing: the collector ticked a box
  /// because the toy is on their shelf, and deciding two rows were one product
  /// does not take it off. Notes and purchase details move too, but only into
  /// an empty slot -- the keeper's own record wins where both have one, since
  /// overwriting a price somebody typed is not a merge, it is a loss.
  Future<void> mergeReleases({
    required String keeper,
    required List<String> losers,
  }) async {
    final merged = {..._catalog.overlay.mergedInto};
    for (final id in losers) {
      if (id == keeper) continue;
      if (_store.isOwned(id)) await _store.setOwned(keeper, true);
      if (_store.isWishlisted(id) && !_store.isOwned(keeper)) {
        await _store.setWishlisted(keeper, true);
      }
      final from = _store.itemFor(id);
      if (!from.isEmpty && _store.itemFor(keeper).isEmpty) {
        await _store.setItem(keeper, from);
      }
      final photo = _store.photoOverrideFor(id);
      if (photo != null && _store.photoOverrideFor(keeper) == null) {
        await _store.setPhotoOverride(keeper, photo);
        await _store.clearPhotoOverride(id);
      }
      // Whatever is left after the transfer above is a file nothing points at.
      await _photos.delete(await _store.forget(id));
      // A record already merged into this one follows it, so a chain never
      // forms: every loser points at a keeper that is still in the catalog.
      merged.updateAll((k, v) => v == id ? keeper : v);
      merged[id] = keeper;
    }
    await _applyOverlay(_catalog.overlay.copyWith(mergedInto: merged));
  }

  /// Drops every correction, restoring the catalog exactly as it shipped.
  Future<void> clearOverlay() async {
    await _overlayStore.clear();
    _catalog.setOverlay(CatalogOverlay.empty);
    _regroup();
    notifyListeners();
  }

  Future<void> _applyOverlay(CatalogOverlay overlay) async {
    await _overlayStore.save(overlay);
    _catalog.setOverlay(overlay);
    _regroup();
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _dev.removeListener(notifyListeners);
    super.dispose();
  }
}
