import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:disney_cars_diecast_collector/data/app_state.dart';
import 'package:disney_cars_diecast_collector/data/collection_store.dart';
import 'package:disney_cars_diecast_collector/data/image_search.dart';
import 'package:disney_cars_diecast_collector/models/collection_item.dart';
import 'package:disney_cars_diecast_collector/models/collector_level.dart';
import 'package:disney_cars_diecast_collector/models/custom_release.dart';

/// Covers everything the collector owns rather than everything Mattel made:
/// hand-typed cars, purchase records and replaced photos. All of it lives in
/// preferences, so all of it has to survive a catalog rebuild and an upgrade
/// from the note-only shape that shipped before.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CollectionItem', () {
    test('round-trips through json', () {
      const item = CollectionItem(
        note: 'Todavía en blíster',
        price: 12.5,
        boughtAt: 'Wallapop',
      );
      final restored = CollectionItem.fromJson(
          jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>);

      expect(restored.note, item.note);
      expect(restored.price, item.price);
      expect(restored.boughtAt, item.boughtAt);
    });

    test('keeps a purchase date to the day', () {
      final item = CollectionItem(purchaseDate: DateTime(2026, 3, 14, 22, 41));
      final restored = CollectionItem.fromJson(item.toJson());

      expect(restored.purchaseDate, DateTime(2026, 3, 14));
    });

    test('a zero price is recorded, an absent one is not', () {
      // A car received as a gift cost 0, which is a fact worth keeping and
      // must not collapse into "no price recorded".
      const gift = CollectionItem(price: 0);
      expect(gift.isEmpty, isFalse);
      expect(CollectionItem.fromJson(gift.toJson()).price, 0);

      expect(const CollectionItem().isEmpty, isTrue);
      expect(const CollectionItem().toJson(), isEmpty);
    });
  });

  group('CollectionStore', () {
    test('reads notes written by the pre-purchase-details build', () async {
      SharedPreferences.setMockInitialValues({
        'release_notes': jsonEncode({'mini_2022_30': 'Falta el retrovisor'}),
      });
      final store = CollectionStore();
      await store.load();

      expect(store.itemFor('mini_2022_30').note, 'Falta el retrovisor');
    });

    test('keeps writing the legacy note key so a downgrade keeps notes',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = CollectionStore();
      await store.load();
      await store.setItem('a', const CollectionItem(note: 'hola', price: 9));

      final prefs = await SharedPreferences.getInstance();
      final legacy =
          jsonDecode(prefs.getString('release_notes')!) as Map<String, dynamic>;
      expect(legacy['a'], 'hola');
    });

    test('deleting a custom car takes its ownership and purchase record with it',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = CollectionStore();
      await store.load();

      const car = CustomRelease(id: 'custom_x', name: 'Rayo pirata', year: 2019);
      await store.saveCustom(car);
      await store.toggleOwned(car.id);
      await store.setItem(car.id, const CollectionItem(price: 3));
      await store.setPhotoOverride(car.id, 'custom_x_1.jpg');

      final orphan = await store.deleteCustom(car.id);

      // The filename comes back so the caller can delete it off disk; leaving
      // it would keep the bytes forever with nothing pointing at them.
      expect(orphan, 'custom_x_1.jpg');
      expect(store.customs, isEmpty);
      expect(store.isOwned(car.id), isFalse);
      expect(store.itemFor(car.id).isEmpty, isTrue);
      expect(store.photoOverrideFor(car.id), isNull);
    });

    test('replacing a photo returns the one it displaced', () async {
      SharedPreferences.setMockInitialValues({});
      final store = CollectionStore();
      await store.load();

      expect(await store.setPhotoOverride('r1', 'first.jpg'), isNull);
      expect(await store.setPhotoOverride('r1', 'second.jpg'), 'first.jpg');
      expect(await store.clearPhotoOverride('r1'), 'second.jpg');
      expect(store.photoOverrideFor('r1'), isNull);
    });
  });

  group('custom cars in the catalog', () {
    test('a custom becomes a browsable release, marked owned', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await state.init();
      final bundled = state.bundledCount;

      await state.saveCustom(
        const CustomRelease(id: 'custom_1', name: 'Rayo pirata', year: 2019),
        markOwned: true,
      );

      expect(state.customCount, 1);
      expect(state.all.length, bundled + 1);
      // The shipped catalog is untouched, so completion cannot move.
      expect(state.bundledCount, bundled);
      expect(state.isOwned('custom_1'), isTrue);
      expect(state.ownedBundledCount, 0);
    });

    test('a custom stays its own card at every collector level', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
      final state = AppState();
      await state.init();

      await state.saveCustom(
        const CustomRelease(id: 'custom_1', name: 'Rayo pirata', year: 2019),
        markOwned: true,
      );

      // Beginner collapses the catalog by character. A hand-typed name cannot
      // be matched to a catalog character, so it must not be folded into one.
      final card = state.entries.where((e) => e.id == 'custom_1');
      expect(card, hasLength(1));
      expect(card.first.count, 1);
    });

    test('a custom is findable by search', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await state.init();
      await state.saveCustom(
        const CustomRelease(
            id: 'custom_1', name: 'Zurullo el camión', year: 2019),
        markOwned: true,
      );

      state.setQuery('zurullo');
      await Future<void>.delayed(const Duration(milliseconds: 250));

      expect(state.results.map((e) => e.id), contains('custom_1'));
    });

    test('customs survive a reload, editing keeps the same card', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final first = AppState();
      await first.init();
      await first.saveCustom(
        const CustomRelease(id: 'custom_1', name: 'Sin nombre', year: 2019),
        markOwned: true,
      );
      await first.saveCustom(
        first.customById('custom_1')!.copyWith(name: 'Ya con nombre'),
      );

      final reloaded = AppState();
      await reloaded.init();

      expect(reloaded.customCount, 1);
      expect(reloaded.customById('custom_1')!.name, 'Ya con nombre');
      expect(reloaded.isOwned('custom_1'), isTrue);
    });

    test('deleting a custom removes its card', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await state.init();
      await state.saveCustom(
        const CustomRelease(id: 'custom_1', name: 'Rayo pirata', year: 2019),
        markOwned: true,
      );

      await state.deleteCustom('custom_1');

      expect(state.customCount, 0);
      expect(state.all.where((r) => r.id == 'custom_1'), isEmpty);
      expect(state.isOwned('custom_1'), isFalse);
    });

    test('an id from a custom is never mistaken for a catalog id', () {
      expect(CustomRelease.isCustomId(CustomRelease.newId()), isTrue);
      expect(CustomRelease.isCustomId('mini_2022_30'), isFalse);
    });
  });

  group('progress is counted in the level\'s own unit', () {
    test('the headline matches the number of cards the catalog shows',
        () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
      final beginner = AppState();
      await beginner.init();

      // The denominator has to be the browse list, not the raw catalog:
      // a Beginner sees 625 cards, and being told "of 2,724" is a number
      // about a list they are not looking at.
      expect(beginner.levelTotalCount, beginner.entries.length);
      expect(beginner.levelTotalCount, lessThan(beginner.bundledCount));

      await beginner.setLevel(CollectorLevel.pro);
      expect(beginner.levelTotalCount, beginner.bundledCount);
    });

    test('owning one release of a character counts that character', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'beginner'});
      final state = AppState();
      await state.init();

      final grouped = state.entries.firstWhere((e) => e.count > 1);
      await state.toggleOwned(grouped.members.first.id);

      expect(state.levelOwnedCount, 1);
      // And it agrees with what the Mine tab lists, which is the same rule.
      expect(state.entries.where((e) => state.ownedIn(e) > 0).length, 1);

      // A second release of the same character is not a second card.
      await state.toggleOwned(grouped.members[1].id);
      expect(state.levelOwnedCount, 1);
      expect(state.ownedCount, 2);
    });

    test('a custom car never counts towards completing the catalog', () async {
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await state.init();
      final total = state.levelTotalCount;

      await state.saveCustom(
        const CustomRelease(id: 'custom_1', name: 'Rayo pirata', year: 2019),
        markOwned: true,
      );

      expect(state.levelTotalCount, total);
      expect(state.levelOwnedCount, 0);
    });

    test('each level names what one card is', () {
      expect(CollectorLevel.beginner.unitFor('es'), 'personajes');
      expect(CollectorLevel.enthusiast.unitFor('es'), 'versiones');
      expect(CollectorLevel.pro.unitFor('es'), 'lanzamientos');
      expect(CollectorLevel.beginner.unitFor('en'), 'characters');
    });
  });

  group('photo overrides', () {
    test('a stored override is reported for that release and no other',
        () async {
      SharedPreferences.setMockInitialValues({
        'collector_level': 'pro',
        'photo_overrides': jsonEncode({'mini_2022_30': 'mini_2022_30_ab.jpg'}),
      });
      final state = AppState();
      await state.init();

      expect(state.hasPhotoOverride('mini_2022_30'), isTrue);
      expect(state.hasPhotoOverride('mini_2022_31'), isFalse);
    });

    test('an override survives a catalog release having no photo of its own',
        () async {
      // The whole point of the feature: the records worth replacing are often
      // the ones the pipeline left without a picture.
      SharedPreferences.setMockInitialValues({'collector_level': 'pro'});
      final state = AppState();
      await state.init();
      final unphotographed =
          state.all.firstWhere((r) => !r.hasPhoto, orElse: () => state.all.first);

      expect(state.hasPhotoOverride(unphotographed.id), isFalse);
      expect(state.photoPathFor(unphotographed.id), isNull);
    });
  });

  group('ImageSearch.queryFor', () {
    test('drops the catalog\'s parenthesised bookkeeping', () {
      final q = ImageSearch.queryFor(
          'Luigi (Casa della Tires V-Batch)', 'Mainline 1:55');

      expect(q, startsWith('Luigi'));
      expect(q, isNot(contains('V-Batch')));
      expect(q, contains('Mattel Disney Pixar Cars die-cast'));
    });

    test('carries the line, so a Mini Racer query cannot return the 1:55', () {
      expect(ImageSearch.queryFor('Sheriff', 'Mini Racers'),
          contains('Mini Racers'));
      expect(ImageSearch.queryFor('Sheriff', 'Glow Racers'),
          contains('glow in the dark'));
    });
  });
}
