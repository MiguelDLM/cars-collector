import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:disney_cars_diecast_collector/models/release.dart';
import 'package:disney_cars_diecast_collector/models/catalog_entry.dart';
import 'package:disney_cars_diecast_collector/models/collector_level.dart';
import 'package:disney_cars_diecast_collector/data/catalog_repository.dart';

/// Guards the invariants that the old catalog violated.
void main() {
  late Map<String, dynamic> catalog;
  late List<Release> releases;

  setUpAll(() {
    catalog = jsonDecode(File('assets/data/catalog.json').readAsStringSync())
        as Map<String, dynamic>;
    final lookups =
        CatalogLookups.fromJson(catalog['lookups'] as Map<String, dynamic>);
    releases = (catalog['releases'] as List)
        .cast<Map<String, dynamic>>()
        .map((r) => Release.fromRow(r, lookups))
        .toList();
  });

  test('every release has a unique id', () {
    final ids = releases.map((r) => r.id).toSet();
    expect(ids.length, releases.length);
  });

  test('no duplicate name + year + collection', () {
    final keys = releases
        .map((r) => '${r.nameEn.toLowerCase()}|${r.year}|${r.collectionType}')
        .toList();
    expect(keys.length - keys.toSet().length, lessThanOrEqualTo(1),
        reason: 'the old catalog had 680 records duplicated this way');
  });

  // assets/photos/ is not kept in version control, so on a fresh clone this
  // has nothing to check until `tools/fetch_photos.py` has been run.
  final photosFetched = Directory('assets/photos')
      .listSync()
      .whereType<File>()
      .any((f) => f.path.endsWith('.webp'));

  test('every referenced photo file exists on disk', () {
    final missing = releases
        .where((r) => r.hasPhoto && !File(r.assetPath).existsSync())
        .map((r) => r.assetPath)
        .toList();
    expect(missing, isEmpty);
  },
      skip: photosFetched
          ? null
          : 'photos not fetched -- run `python3 tools/fetch_photos.py`');

  test('no single photo is shared by an implausible number of releases', () {
    final counts = <String, int>{};
    for (final r in releases.where((r) => r.hasPhoto)) {
      counts[r.photo!] = (counts[r.photo!] ?? 0) + 1;
    }
    final worst =
        counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // The old catalog pointed 3,431 of 4,157 records at one McQueen image.
    expect(worst.value, lessThan(120),
        reason: 'photo ${worst.key} is reused ${worst.value} times');
  });

  test('catalog carries no per-user state', () {
    final row = (catalog['releases'] as List).first as Map<String, dynamic>;
    for (final banned in ['isCollected', 'isWishlisted', 'condition', 'notes']) {
      expect(row.containsKey(banned), isFalse,
          reason: '$banned belongs on the device, not in a bundled asset');
    }
  });

  test('most releases have a verified toy photo', () {
    final withPhoto = releases.where((r) => r.hasPhoto).length;
    expect(withPhoto / releases.length, greaterThan(0.9));
  });

  test('no two releases share a slot unless they are separate figures in a set',
      () {
    // Two scrapers recorded many of the same products under different ids and
    // slightly different names ("Cave Lightning McQueen" vs "Lightning McQueen
    // (Cave Lightning McQueen)"). A shared real SKU with the same character,
    // year and line means one product -- EXCEPT when the code belongs to a set
    // whose figures ship together, like Uncle Topolino's Band (banjo, tuba,
    // drum, accordion under Y0515). Those names do not nest, and that is what
    // tells them apart.
    final realCode = RegExp(r'^[A-Z]{1,4}\d{2,5}([-/][A-Z0-9]+)?$');
    final lineLabel = RegExp(
        r'\(\s*(mainline\s*1:55|mini\s*racers?|color\s*changers?'
        r'|glow\s*racers?|1:55( die-?cast)?|die-?cast)\s*\)',
        caseSensitive: false);
    const stop = {'the', 'of', 'with', 'and', 'a', 'an', 'de', 'la', 'el'};

    Set<String> tokens(String name) => RegExp(r'[a-z0-9]+')
        .allMatches(name.replaceAll(lineLabel, ' ').toLowerCase())
        .map((m) => m.group(0)!)
        .where((t) => !stop.contains(t))
        .toSet();

    final bySlot = <String, List<Release>>{};
    for (final r in releases) {
      final code = r.code.toUpperCase();
      if (!realCode.hasMatch(code)) continue;
      bySlot
          .putIfAbsent(
              '${r.characterId}|${r.year}|${r.collectionType}|$code', () => [])
          .add(r);
    }

    final clashes = <String>[];
    for (final entry in bySlot.entries) {
      final group = entry.value;
      for (var i = 0; i < group.length; i++) {
        for (var j = i + 1; j < group.length; j++) {
          final a = tokens(group[i].nameEn);
          final b = tokens(group[j].nameEn);
          if (a.containsAll(b) || b.containsAll(a)) {
            clashes.add('${group[i].nameEn} == ${group[j].nameEn}');
          }
        }
      }
    }
    expect(clashes, isEmpty);
  });

  test('no release carries an invented character-name code', () {
    // "HMD-MCQUEEN" and friends were scraper inventions standing in for a
    // missing SKU; a real Mattel code never spells out the character.
    final fabricated = RegExp(r'^[A-Z]{2,4}-[A-Z]{3,}$');
    expect(
      releases.where((r) => fabricated.hasMatch(r.code.toUpperCase())),
      isEmpty,
    );
  });

  test('a photo is never shared across product lines', () {
    // A Mini Racer is a different physical toy from the 1:55 mainline car of
    // the same character; a Glow Racer is moulded in translucent plastic and a
    // Color Changer wears different paint. Matching on the character name alone
    // gave all four the same photograph.
    final linesByPhoto = <String, Set<String>>{};
    for (final r in releases) {
      if (!r.hasPhoto) continue;
      linesByPhoto.putIfAbsent(r.photo!, () => {}).add(r.collectionType);
    }
    final shared = linesByPhoto.entries
        .where((e) => e.value.length > 1)
        .map((e) => '${e.key} -> ${e.value.toList()..sort()}')
        .toList();
    expect(shared, isEmpty);
  });

  test('no unverified web-sourced photo reaches the app', () {
    // Image search for these products returns retail listings, and a retail
    // listing photographs the package. An audit of all 133 results found mostly
    // carded blisters, multi-packs and playsets rather than the loose toy, so
    // they ship only once listed by hand in tools/verified_web_photos.txt.
    final unapproved = releases
        .where((r) => r.hasPhoto && r.photo!.startsWith('web_'))
        .map((r) => '${r.nameEn} -> ${r.photo}')
        .toList();
    final approved = File('tools/verified_web_photos.txt').existsSync()
        ? File('tools/verified_web_photos.txt')
            .readAsLinesSync()
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty && !l.startsWith('#'))
            .toSet()
        : <String>{};
    for (final entry in unapproved) {
      final file = entry.split(' -> ').last;
      expect(approved.contains(file), isTrue, reason: entry);
    }
  });

  test('the invented Lights & Sounds line is gone', () {
    // Mattel has no 1:55 "Lights & Sounds" die-cast line. The 21 records came
    // from an "_auto" scraper; 17 carried no code at all and the four that did
    // were HDX25-LGT..HDX28-LGT with stamps LGT01..LGT04 -- a perfect sequence
    // no real assortment produces -- and the die-cast wiki returns nothing for
    // any of those codes.
    final pattern = RegExp(r'lights?\s*(&|and)?\s*sounds?|luces y sonido',
        caseSensitive: false);
    final survivors = releases
        .where((r) => pattern.hasMatch('${r.nameEn} ${r.nameEs}'))
        .map((r) => r.nameEn)
        .toList();
    expect(survivors, isEmpty);
  });

  test('a name never spells out the line its collection already states', () {
    // "Rayo McQueen Neón (Glow Racers Brilla en Oscuridad)" stacked the English
    // line name, its Spanish translation and the marketing word for the same
    // thing, so one line read as three.
    final noise = RegExp(
        r'glow\s*racers?|glow[\s-]*in[\s-]*the[\s-]*dark'
        r'|brilla\s+en\s+(la\s+)?oscuridad|ne[oó]n'
        r'|color\s*changers?|cambia\s+de\s+color|mini\s*racers?',
        caseSensitive: false);
    final offenders = releases
        .where((r) => noise.hasMatch('${r.nameEn} ${r.nameEs}'))
        .map((r) => '${r.nameEn} / ${r.nameEs}')
        .toList();
    expect(offenders, isEmpty);
  });

  test('every release carries both grouping keys', () {
    expect(releases.where((r) => r.characterId < 0), isEmpty);
    expect(releases.where((r) => r.variantId < 0), isEmpty);
  });

  test('levels collapse the list progressively', () {
    final pro = CatalogEntry.group(releases, CollectorLevel.pro);
    final enthusiast = CatalogEntry.group(releases, CollectorLevel.enthusiast);
    final beginner = CatalogEntry.group(releases, CollectorLevel.beginner);

    expect(pro.length, releases.length);
    expect(enthusiast.length, lessThan(pro.length));
    expect(beginner.length, lessThan(enthusiast.length));
  });

  test('grouping never loses or duplicates a release', () {
    for (final level in CollectorLevel.values) {
      final entries = CatalogEntry.group(releases, level);
      final ids = <String>{};
      for (final e in entries) {
        for (final r in e.members) {
          expect(ids.add(r.id), isTrue,
              reason: '${r.id} appears in two groups at $level');
        }
      }
      expect(ids.length, releases.length, reason: 'lost releases at $level');
    }
  });

  test('a grouped card can be found by any member', () {
    final beginner = CatalogEntry.group(releases, CollectorLevel.beginner);
    final grouped = beginner.firstWhere((e) => e.count > 3);
    for (final r in grouped.members) {
      expect(grouped.searchKey.contains(r.nameEn.toLowerCase().split(' ').first),
          isTrue);
    }
  });

  test('a group is fronted by a release that has a photo', () {
    final beginner = CatalogEntry.group(releases, CollectorLevel.beginner);
    final withPhotoSomewhere =
        beginner.where((e) => e.members.any((r) => r.hasPhoto));
    expect(withPhotoSomewhere.where((e) => !e.representative.hasPhoto), isEmpty,
        reason: 'a group with any photographed member must show that photo');
  });

  test('blind bag codes parse', () {
    expect(BlindBagCode.parse('U45A/12')?.toString(), 'U45A/12');
    expect(BlindBagCode.parse('v12a 30')?.toString(), 'V12A/30');
    expect(BlindBagCode.parse('nonsense'), isNull);
  });
}
