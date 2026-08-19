import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/release.dart';

/// Loads and queries the bundled catalog.
///
/// The catalog is split by access pattern: `catalog.json` holds the few fields
/// the grid and search need and is parsed at startup, while `details.json`
/// holds the long descriptions and packaging codes that only the detail sheet
/// reads and is parsed the first time a detail sheet opens.
class CatalogRepository {
  List<Release> _bundled = const [];
  List<Release> _custom = const [];
  List<Release> _releases = const [];
  Map<String, ReleaseDetail>? _details;

  /// Everything browsable: the shipped catalog plus the collector's own cars.
  List<Release> get releases => _releases;

  /// Only what shipped in the app. The progress bars measure against this --
  /// adding a custom car should not make the catalog look less complete.
  List<Release> get bundled => _bundled;

  List<Release> get custom => _custom;

  Future<void> load() async {
    if (_bundled.isNotEmpty) return;
    final raw = await rootBundle.loadString('assets/data/catalog.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final lookups =
        CatalogLookups.fromJson(json['lookups'] as Map<String, dynamic>);
    _bundled = (json['releases'] as List)
        .cast<Map<String, dynamic>>()
        .map((row) => Release.fromRow(row, lookups))
        .toList(growable: false);
    _rebuild();
  }

  /// Replaces the custom cars and recomputes the combined list.
  ///
  /// Customs go first so a newly added car lands at the top of the grid rather
  /// than 3,000 cards down, where the collector would never see that it saved.
  void setCustom(List<Release> custom) {
    _custom = custom;
    _rebuild();
  }

  void _rebuild() =>
      _releases = [..._custom, ..._bundled].toList(growable: false);

  Release? byId(String id) {
    for (final r in _releases) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<ReleaseDetail?> detail(String id) async {
    if (_details == null) {
      final raw = await rootBundle.loadString('assets/data/details.json');
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _details = {
        for (final e in json.entries)
          e.key: ReleaseDetail.fromJson(e.value as Map<String, dynamic>)
      };
    }
    return _details![id];
  }

  // --- Facets, computed once from the loaded catalog -----------------------

  List<String> get collectionTypes {
    final s = _releases.map((r) => r.collectionType).toSet().toList()..sort();
    return s;
  }

  List<int> get years {
    final s = _releases.map((r) => r.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return s;
  }

  List<String> get movies {
    final s = _releases
        .map((r) => r.movie)
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return s;
  }

  /// Every release sharing a physical casting mold with [release].
  List<Release> sameCasting(Release release) {
    if (release.castingName.isEmpty) return const [];
    return _releases
        .where((r) => r.castingName == release.castingName && r.id != release.id)
        .toList();
  }
}

/// Blind-bag stamp code, e.g. `U45A/12` or `V12A/30`.
///
/// Mini Racers ship in opaque bags; the stamp pressed into the seam is the only
/// way to know what is inside before opening it, which is what the decoder
/// screen exists for.
class BlindBagCode {
  final String batchPrefix;
  final String number;

  const BlindBagCode(this.batchPrefix, this.number);

  static final _pattern = RegExp(r'^([A-Z]{1,2}\d{1,2}[A-Z]?)[\s/_-]*(\d{1,3})$');

  static BlindBagCode? parse(String raw) {
    final clean = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    final m = _pattern.firstMatch(clean);
    if (m != null) return BlindBagCode(m.group(1)!, m.group(2)!);
    return null;
  }

  @override
  String toString() => '$batchPrefix/$number';
}
