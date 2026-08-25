import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/data/dev_settings.dart';
import 'package:disney_cars_diecast_collector/data/duplicate_finder.dart';
import 'package:disney_cars_diecast_collector/data/image_crop.dart';
import 'package:disney_cars_diecast_collector/models/catalog_edit.dart';
import 'package:disney_cars_diecast_collector/models/release.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';
import 'package:disney_cars_diecast_collector/ui/screens/dev_records_screen.dart';
import 'package:disney_cars_diecast_collector/ui/screens/dev_tools_screen.dart';
import 'package:disney_cars_diecast_collector/ui/screens/profile_screen.dart';
import 'package:disney_cars_diecast_collector/ui/widgets/release_photo.dart';

/// The developer tools can delete catalog records and push to a public
/// repository, so what they must NOT do is as important as what they do. These
/// pin both.
void main() {
  late List<Release> releases;

  setUpAll(() {
    final catalog =
        jsonDecode(File('assets/data/catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    final lookups =
        CatalogLookups.fromJson(catalog['lookups'] as Map<String, dynamic>);
    releases = (catalog['releases'] as List)
        .cast<Map<String, dynamic>>()
        .map((r) => Release.fromRow(r, lookups))
        .toList();
  });

  Release sample({
    String id = 'r1',
    String nameEn = 'Lightning McQueen',
    String? nameEs,
    int year = 2021,
    String code = 'GBV52',
    String line = 'Mainline 1:55',
    String? photo,
    int characterId = 1,
    int variantId = 2,
    bool isCustom = false,
  }) =>
      Release(
        id: id,
        nameEn: nameEn,
        nameEs: nameEs ?? nameEn,
        year: year,
        code: code,
        collectionType: line,
        movie: 'Cars',
        rarity: 'Standard',
        castingName: 'Lightning McQueen',
        blindBagCode: '',
        photo: photo,
        characterId: characterId,
        variantId: variantId,
        isCustom: isCustom,
      );

  group('catalog edits', () {
    test('an edit with no fields set is the absence of an edit', () {
      expect(const CatalogEdit().isEmpty, isTrue);
      expect(const CatalogEdit(year: 2020).isEmpty, isFalse);
    });

    test('only the fields an edit names are changed', () {
      final edited = sample().withEdit(const CatalogEdit(year: 2019));
      expect(edited.year, 2019);
      expect(edited.nameEn, 'Lightning McQueen');
      expect(edited.code, 'GBV52');
    });

    test('an empty edit returns the same instance, so applying costs nothing',
        () {
      final r = sample();
      expect(identical(r.withEdit(null), r), isTrue);
      expect(identical(r.withEdit(CatalogEdit.empty), r), isTrue);
    });

    test('an English correction carries into Spanish only when untranslated',
        () {
      final untranslated =
          sample(nameEn: 'Sheriff', nameEs: 'Sheriff').withEdit(
        const CatalogEdit(nameEn: 'Sheriff (Radiator Springs)'),
      );
      expect(untranslated.nameEs, 'Sheriff (Radiator Springs)');

      // Where a real translation exists it is the name the app shows, and an
      // English edit must not quietly replace it.
      final translated =
          sample(nameEn: 'Lightning McQueen', nameEs: 'Rayo McQueen')
              .withEdit(const CatalogEdit(nameEn: 'Lightning McQueen #95'));
      expect(translated.nameEs, 'Rayo McQueen');
    });

    test('the overlay round-trips through JSON', () {
      const overlay = CatalogOverlay(
        edits: {'a': CatalogEdit(nameEn: 'X', year: 2020)},
        deleted: {'b'},
        mergedInto: {'c': 'd'},
      );
      final back = CatalogOverlay.fromJson(
          jsonDecode(jsonEncode(overlay.toJson())) as Map<String, dynamic>);
      expect(back.edits['a']!.nameEn, 'X');
      expect(back.edits['a']!.year, 2020);
      expect(back.deleted, {'b'});
      expect(back.mergedInto, {'c': 'd'});
      expect(back.changeCount, 3);
    });

    test('deleted and merged records are both hidden', () {
      const overlay =
          CatalogOverlay(deleted: {'b'}, mergedInto: {'c': 'd'});
      expect(overlay.hides('b'), isTrue);
      expect(overlay.hides('c'), isTrue);
      expect(overlay.hides('d'), isFalse);
      expect(overlay.absorbedBy('d'), ['c']);
    });
  });

  group('the overlay over the real catalog', () {
    testWidgets('deleting a record removes it and lowers the total',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final before = state.catalog.bundled.length;
      final victim = state.catalog.bundled.first.id;
      await tester.runAsync(() => state.deleteRelease(victim));

      expect(state.catalog.bundled.length, before - 1);
      expect(state.catalog.byId(victim), isNull);
      // The asset itself is untouched, which is what makes this reversible.
      expect(state.catalog.shipped.length, before);

      await tester.runAsync(() => state.clearOverlay());
      expect(state.catalog.bundled.length, before);
    });

    testWidgets('merging moves ownership to the record that survives',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final keeper = state.catalog.bundled[0].id;
      final loser = state.catalog.bundled[1].id;
      await tester.runAsync(() => state.toggleOwned(loser));
      expect(state.isOwned(loser), isTrue);

      await tester.runAsync(
          () => state.mergeReleases(keeper: keeper, losers: [loser]));

      expect(state.catalog.byId(loser), isNull);
      expect(state.isOwned(keeper), isTrue,
          reason: 'deciding two rows are one product does not take the toy '
              'off the collector\'s shelf');
      expect(state.isOwned(loser), isFalse);
      expect(state.overlay.mergedInto[loser], keeper);
    });

    testWidgets('merging a record that already absorbed others never chains',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final a = state.catalog.bundled[0].id;
      final b = state.catalog.bundled[1].id;
      final c = state.catalog.bundled[2].id;

      await tester.runAsync(() => state.mergeReleases(keeper: b, losers: [c]));
      await tester.runAsync(() => state.mergeReleases(keeper: a, losers: [b]));

      // c pointed at b, and b is now gone; following the chain would leave a
      // dangling reference in the file pushed to the repository.
      expect(state.overlay.mergedInto[c], a);
      expect(state.overlay.mergedInto[b], a);
    });

    testWidgets('a deletion is reversible on its own, not only wholesale',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final a = state.catalog.bundled[0].id;
      final b = state.catalog.bundled[1].id;
      await tester.runAsync(() => state.deleteRelease(a));
      await tester.runAsync(() => state.deleteRelease(b));
      expect(state.catalog.byId(a), isNull);

      await tester.runAsync(() => state.restoreRelease(a));
      expect(state.catalog.byId(a), isNotNull);
      expect(state.catalog.byId(b), isNull,
          reason: 'restoring one must not undo the other');
    });

    testWidgets('re-entering the original values withdraws the correction',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final id = state.catalog.bundled.first.id;
      await tester
          .runAsync(() => state.editRelease(id, const CatalogEdit(year: 1999)));
      expect(state.catalog.byId(id)!.year, 1999);
      expect(state.overlay.edits.containsKey(id), isTrue);

      await tester
          .runAsync(() => state.editRelease(id, CatalogEdit.empty));
      expect(state.overlay.edits.containsKey(id), isFalse);
      expect(state.catalog.byId(id)!.year,
          state.catalog.shippedById(id)!.year);
    });
  });

  group('duplicate detection', () {
    test('records differing only by a batch suffix are grouped', () {
      final groups = DuplicateFinder.scan([
        sample(id: 'a', nameEn: 'Cruz Ramirez', code: 'FLM20'),
        sample(id: 'b', nameEn: 'Cruz Ramirez (Mainline 1:55)', code: ''),
        sample(id: 'c', nameEn: 'Jackson Storm', code: 'DXV29', characterId: 9),
      ]);
      expect(groups, hasLength(1));
      expect(groups.first.members.map((r) => r.id), containsAll(['a', 'b']));
    });

    test('a record is claimed by at most one group', () {
      // Same code AND same normalised name AND same variant: all three rules
      // fire, and reporting it three times would leave two stale rows behind
      // after the first merge.
      final groups = DuplicateFinder.scan([
        sample(id: 'a'),
        sample(id: 'b'),
      ]);
      expect(groups, hasLength(1));
      expect(groups.first.reason, DuplicateReason.sameCode);
    });

    test("the collector's own cars are never proposed for a merge", () {
      final groups = DuplicateFinder.scan([
        sample(id: 'custom_1', isCustom: true),
        sample(id: 'custom_2', isCustom: true),
      ]);
      expect(groups, isEmpty);
    });

    test('a placeholder code does not group unrelated records', () {
      final groups = DuplicateFinder.scan([
        sample(id: 'a', nameEn: 'Mater', code: 'N/A', characterId: 3,
            variantId: 30),
        sample(id: 'b', nameEn: 'Sarge', code: 'N/A', characterId: 4,
            variantId: 40),
      ]);
      expect(groups, isEmpty,
          reason: 'clean_catalog.py treats these as junk codes too');
    });

    test('the suggested keeper is the one with a photo and a real code', () {
      final group = DuplicateFinder.scan([
        sample(id: 'bare', code: ''),
        sample(id: 'rich', photo: 'x.webp'),
      ]).single;
      expect(group.suggestedKeeper.id, 'rich');
    });

    test('the whole shipped catalog scans without claiming a record twice', () {
      final groups = DuplicateFinder.scan(releases);
      final ids = groups.expand((g) => g.members).map((r) => r.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final g in groups) {
        expect(g.members.length, greaterThan(1));
        expect(g.members.map((r) => r.id), contains(g.suggestedKeeper.id));
      }
    });
  });

  group('the push target', () {
    test('accepts a slug, a web url and a clone url', () {
      for (final input in const [
        'MiguelDLM/cars-collector',
        'https://github.com/MiguelDLM/cars-collector',
        'https://github.com/MiguelDLM/cars-collector.git',
        'git@github.com:MiguelDLM/cars-collector.git',
        '  https://www.github.com/MiguelDLM/cars-collector/  ',
      ]) {
        final t = GitHubTarget.parse(input);
        expect(t, isNotNull, reason: input);
        expect(t!.slug, 'MiguelDLM/cars-collector', reason: input);
      }
    });

    test('rejects something that is not a repository', () {
      expect(GitHubTarget.parse(''), isNull);
      expect(GitHubTarget.parse('not a repo at all'), isNull);
      expect(GitHubTarget.parse('https://example.com/a/b/c'), isNull);
    });

    test('the photo directory follows the edits file', () {
      const t = GitHubTarget();
      expect(t.path, 'tools/source/app_edits.json');
      expect(t.photoDir, 'tools/source/app_photos');
      expect(t.copyWith(path: 'data/edits.json').photoDir, 'data/app_photos');
      expect(t.copyWith(path: 'edits.json').photoDir, 'app_photos');
    });

    test('this project is the default, but the owner is editable', () {
      expect(GitHubTarget.defaults.slug, 'MiguelDLM/cars-collector');
      expect(GitHubTarget.parse('someoneelse/fork')!.slug, 'someoneelse/fork');
    });
  });

  group('crop geometry', () {
    test('a full-frame selection is recognised and skipped', () {
      expect(CropRect.full.isFull, isTrue);
      expect(
          const CropRect(left: 0.1, top: 0, width: 0.9, height: 1).isFull,
          isFalse);
    });

    test('a selection is clamped inside the image', () {
      final r = const CropRect(left: -0.5, top: 0.9, width: 2, height: 0.5)
          .clamped();
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(1.0001));
      expect(r.bottom, lessThanOrEqualTo(1.0001));
    });

    test('a square preset on a wide image is a centred square', () {
      // 2:1 image, 1:1 crop -> half the width, full height, centred.
      final r = CropRect.centred(1, 2);
      expect(r.width, closeTo(0.5, 1e-9));
      expect(r.height, closeTo(1, 1e-9));
      expect(r.left, closeTo(0.25, 1e-9));
    });

    test('a square preset on a tall image is a centred square', () {
      final r = CropRect.centred(1, 0.5);
      expect(r.width, closeTo(1, 1e-9));
      expect(r.height, closeTo(0.5, 1e-9));
      expect(r.top, closeTo(0.25, 1e-9));
    });
  });

  group('the hidden unlock', () {
    testWidgets('the tools stay hidden until the mark is tapped seven times',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());
      expect(state.dev.unlocked, isFalse);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: AppTheme.dark, home: const ProfileScreen()),
        ),
      );
      await tester.pump();

      // Not on the profile screen before the gesture.
      expect(find.text('Herramientas de desarrollo'), findsNothing);

      await tester.drag(find.byType(ListView), const Offset(0, -6000));
      await tester.pump();

      final mark = find.byType(Image);
      expect(mark, findsOneWidget);

      for (var i = 0; i < DevSettings.unlockTaps - 1; i++) {
        await tester.tap(mark);
        await tester.pump();
      }
      expect(state.dev.unlocked, isFalse,
          reason: 'six taps must not be enough');

      // Real async for the last one: unlocking writes a preference through a
      // platform channel, and the navigation that follows waits on it. The
      // pause lets that chain finish before the fake clock takes over again.
      await tester.runAsync(() async {
        await tester.tap(mark);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(state.dev.unlocked, isTrue);
      expect(find.byType(DevToolsScreen), findsOneWidget);
    });

    testWidgets('taps spread out over time do not accumulate', (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: AppTheme.dark, home: const ProfileScreen()),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -6000));
      await tester.pump();

      final mark = find.byType(Image);
      for (var i = 0; i < 12; i++) {
        await tester.tap(mark);
        // Longer than the two-second window the counter allows.
        await tester.pump(const Duration(seconds: 3));
      }
      expect(state.dev.unlocked, isFalse);
    });
  });

  group('the record editor', () {
    Future<AppState> open(
      WidgetTester tester, {
      String query = '',
      List<String> selection = const [],
    }) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: DevRecordsScreen(
            initialQuery: query,
            initialSelection: selection,
          ),
        ),
      ));
      await tester.pump();
      return state;
    }

    testWidgets('it browses with photographs, one cell per release',
        (tester) async {
      final state = await open(tester, query: 'mcqueen');
      // The catalog groups by character or variant depending on level; the
      // editor never does, because a correction applies to a row.
      expect(find.byType(ReleasePhoto), findsWidgets);
      expect(find.text('Editor de registros'), findsOneWidget);
      expect(state.catalog.bundled, isNotEmpty);
    });

    testWidgets('nothing is capped away from a search', (tester) async {
      final state = await open(tester);
      expect(
        find.text('${state.catalog.bundled.length} registros'),
        findsOneWidget,
        reason: 'the old list stopped at 200 and quietly hid the rest',
      );
    });

    testWidgets('long-press starts a selection, and two of them merge',
        (tester) async {
      final state = await open(tester, query: 'mcqueen');
      final before = state.catalog.bundled.length;
      final cards = find.byType(Card);
      expect(cards, findsAtLeast(2));

      await tester.longPress(cards.first);
      await tester.pump();
      expect(find.text('1 seleccionados'), findsOneWidget);
      expect(find.text('Selecciona al menos dos para fusionar'), findsOneWidget);

      // A single tap now toggles rather than opening the editor.
      await tester.tap(find.byType(Card).at(1));
      await tester.pump();
      expect(find.text('2 seleccionados'), findsOneWidget);
      expect(find.text('Se conservará uno de los 2'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Fusionar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Cuál se conserva?'), findsOneWidget);

      await tester.tap(find.text('Fusionar 2 en 1'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      expect(state.catalog.bundled.length, before - 1);
      expect(state.overlay.mergedInto, hasLength(1));
    });

    testWidgets('a tap outside selection mode opens the editor',
        (tester) async {
      await open(tester, query: 'mcqueen');
      await tester.tap(find.byType(Card).first);
      await tester.pumpAndSettle();
      expect(find.byType(DevRecordForm), findsOneWidget);
      // The picture and the way to replace it are in the form, because
      // updating a photo is a catalog correction like any other.
      expect(find.text('Cambiar foto'), findsOneWidget);
    });

    testWidgets('the duplicate finder can hand a group over pre-ticked',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final probe = AppState();
      await tester.runAsync(() => probe.init());
      final ids = probe.catalog.bundled.take(3).map((r) => r.id).toList();

      await open(tester, selection: ids);
      expect(find.text('3 seleccionados'), findsOneWidget);
      expect(find.text('Se conservará uno de los 3'), findsOneWidget);
    });

    testWidgets('one record alone cannot be merged', (tester) async {
      await open(tester, query: 'mcqueen');
      await tester.longPress(find.byType(Card).first);
      await tester.pump();

      final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Fusionar'));
      expect(button.onPressed, isNull);
    });
  });

  group('what a push carries', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('cars-dev-push-test');
      // path_provider has no implementation under `flutter test`; the exporter
      // needs a real directory to write into.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tempRoot.path,
      );
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'), null);
      if (tempRoot.existsSync()) await tempRoot.delete(recursive: true);
    });

    testWidgets('nothing is offered for push until something was corrected',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final exporter = await tester.runAsync(() => state.exporter());
      expect(exporter!.hasContribution, isFalse,
          reason: 'a fresh install has nothing to contribute, and a commit '
              'saying so would be noise in the repository');

      final id = state.catalog.bundled.first.id;
      await tester.runAsync(
          () => state.editRelease(id, const CatalogEdit(nameEn: 'Corrected')));

      final after = await tester.runAsync(() => state.exporter());
      expect(after!.hasContribution, isTrue);

      final payload = after.editsPayload();
      expect(payload['format'], 'cars-collector-edits');
      final edits = (payload['edits'] as List).cast<Map<String, dynamic>>();
      expect(edits, hasLength(1));
      expect(edits.first['id'], id);
      expect((edits.first['now'] as Map)['nameEn'], 'Corrected');
      // `was` is what lets the pipeline refuse a correction whose premise no
      // longer holds.
      expect((edits.first['was'] as Map)['nameEn'],
          state.catalog.shippedById(id)!.nameEn);
    });

    testWidgets('a merge is described by which record survives',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final keeper = state.catalog.bundled[0].id;
      final loser = state.catalog.bundled[1].id;
      await tester.runAsync(
          () => state.mergeReleases(keeper: keeper, losers: [loser]));

      final exporter = await tester.runAsync(() => state.exporter());
      final merges =
          (exporter!.editsPayload()['merges'] as List).cast<Map<String, dynamic>>();
      expect(merges, hasLength(1));
      expect((merges.first['keep'] as Map)['id'], keeper);
      expect(
          (merges.first['drop'] as List)
              .cast<Map<String, dynamic>>()
              .map((d) => d['id']),
          [loser]);
    });

    testWidgets('no access token can reach an export or a backup',
        (tester) async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await tester.runAsync(() => state.init());

      final exporter = await tester.runAsync(() => state.exporter());
      final text = jsonEncode({
        'collection': exporter!.collectionPayload(),
        'edits': exporter.editsPayload(),
      }).toLowerCase();

      for (final forbidden in const ['token', 'ghp_', 'github_pat']) {
        expect(text.contains(forbidden), isFalse,
            reason: 'a credential must never travel inside something the '
                'collector shares');
      }
    });
  });
}
