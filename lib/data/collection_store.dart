import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-user collection state.
///
/// This was previously carried inside the bundled `cars_database.json` as the
/// `isCollected`, `isWishlisted`, `condition` and `notes` fields -- 9.3% of the
/// file, with exactly one distinct value each, because a read-only asset can
/// never actually hold a user's data. It lives on the device now.
class CollectionStore {
  static const _kOwned = 'owned_ids';
  static const _kWish = 'wishlist_ids';
  static const _kNotes = 'release_notes';
  static const _kLevel = 'collector_level';
  static const _kLang = 'language';

  SharedPreferences? _prefs;
  Set<String> _owned = {};
  Set<String> _wishlist = {};
  Map<String, String> _notes = {};

  String? _level;
  String? _lang;

  Set<String> get owned => _owned;
  Set<String> get wishlist => _wishlist;

  /// Null until the collector has picked a level, which is what the first-run
  /// chooser keys off.
  String? get level => _level;
  String? get language => _lang;

  bool isOwned(String id) => _owned.contains(id);
  bool isWishlisted(String id) => _wishlist.contains(id);
  String noteFor(String id) => _notes[id] ?? '';

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    _owned = (p.getStringList(_kOwned) ?? const []).toSet();
    _wishlist = (p.getStringList(_kWish) ?? const []).toSet();
    _level = p.getString(_kLevel);
    _lang = p.getString(_kLang);
    final rawNotes = p.getString(_kNotes);
    _notes = rawNotes == null
        ? {}
        : (jsonDecode(rawNotes) as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, v as String));
  }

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

  Future<void> setLevel(String level) async {
    _level = level;
    await (_prefs)?.setString(_kLevel, level);
  }

  Future<void> setLanguage(String lang) async {
    _lang = lang;
    await (_prefs)?.setString(_kLang, lang);
  }

  Future<void> setNote(String id, String note) async {
    note.trim().isEmpty ? _notes.remove(id) : _notes[id] = note.trim();
    await _flush();
  }

  Future<void> _flush() async {
    final p = _prefs;
    if (p == null) return;
    await p.setStringList(_kOwned, _owned.toList());
    await p.setStringList(_kWish, _wishlist.toList());
    await p.setString(_kNotes, jsonEncode(_notes));
  }
}
