import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/catalog_edit.dart';

/// Where a catalog contribution is pushed.
///
/// The default is this project's own repository, because that is where the
/// maintainer's edits belong. It is editable because anybody else running the
/// app has no write access to it and would push to their own fork instead --
/// a hard-coded owner would make the whole feature theirs alone.
class GitHubTarget {
  final String owner;
  final String repo;
  final String branch;
  final String path;

  const GitHubTarget({
    this.owner = 'MiguelDLM',
    this.repo = 'cars-collector',
    this.branch = 'main',
    this.path = 'tools/source/app_edits.json',
  });

  static const defaults = GitHubTarget();

  String get slug => '$owner/$repo';
  String get label => '$owner/$repo@$branch';

  /// Directory the contributed photos go beside the edits file, derived rather
  /// than configured: two settings that must agree are one setting.
  String get photoDir {
    final i = path.lastIndexOf('/');
    return '${i < 0 ? '' : path.substring(0, i + 1)}app_photos';
  }

  bool get isComplete =>
      owner.trim().isNotEmpty &&
      repo.trim().isNotEmpty &&
      branch.trim().isNotEmpty &&
      path.trim().isNotEmpty;

  GitHubTarget copyWith({
    String? owner,
    String? repo,
    String? branch,
    String? path,
  }) =>
      GitHubTarget(
        owner: (owner ?? this.owner).trim(),
        repo: (repo ?? this.repo).trim(),
        branch: (branch ?? this.branch).trim(),
        path: (path ?? this.path).trim(),
      );

  Map<String, dynamic> toJson() =>
      {'owner': owner, 'repo': repo, 'branch': branch, 'path': path};

  factory GitHubTarget.fromJson(Map<String, dynamic> j) => GitHubTarget(
        owner: (j['owner'] as String?) ?? defaults.owner,
        repo: (j['repo'] as String?) ?? defaults.repo,
        branch: (j['branch'] as String?) ?? defaults.branch,
        path: (j['path'] as String?) ?? defaults.path,
      );

  /// Accepts what a maintainer is most likely to have on their clipboard: the
  /// repository's web URL, its clone URL, or a bare `owner/repo`. Typing four
  /// fields by hand on a phone is where this feature would be abandoned.
  static GitHubTarget? parse(String raw, {String branch = 'main'}) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final m = RegExp(
            r'^(?:https?://(?:www\.)?github\.com/|git@github\.com:)?'
            r'([A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)/([A-Za-z0-9._-]+?)'
            r'(?:\.git)?/?$')
        .firstMatch(text);
    if (m == null) return null;
    return GitHubTarget(owner: m.group(1)!, repo: m.group(2)!, branch: branch);
  }
}

/// Settings that exist only once the developer menu has been unlocked.
///
/// Kept apart from [CollectionStore] deliberately: that class is the
/// collector's own data, backed up and restored wholesale, and a maintainer's
/// access token must never travel inside a backup somebody shares.
class DevSettings extends ChangeNotifier {
  static const _kUnlocked = 'dev_mode_unlocked';
  static const _kTarget = 'dev_github_target';
  static const _kCropOnImport = 'dev_crop_on_import';
  static const _kLastPush = 'dev_last_push';
  static const _kDismissed = 'dev_dismissed_duplicates';
  static const _tokenKey = 'dev_github_token';

  /// Taps on the profile mark that open the menu. Seven is long enough that
  /// nobody reaches it by accident and short enough to be a known gesture --
  /// it is the same count Android uses to unlock its own developer options.
  static const unlockTaps = 7;

  final FlutterSecureStorage _secure;
  SharedPreferences? _prefs;

  bool _unlocked = false;
  GitHubTarget _target = GitHubTarget.defaults;
  bool _cropOnImport = true;
  String? _token;
  String? _lastPush;
  Set<String> _dismissedDuplicates = {};

  /// True when the secure store answered. False means the platform has no
  /// keystore available this run, and the token field says so rather than
  /// pretending a typed token was saved.
  bool _secureAvailable = true;

  DevSettings({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  bool get unlocked => _unlocked;
  GitHubTarget get target => _target;

  /// Whether a picked or downloaded photo goes through the cropper first.
  bool get cropOnImport => _cropOnImport;

  bool get hasToken => (_token ?? '').isNotEmpty;
  bool get secureStorageAvailable => _secureAvailable;

  /// Duplicate groups the maintainer looked at and judged to be two real
  /// products. Persisted, because the detector re-runs from scratch every
  /// launch and a list that keeps re-proposing the same twenty false positives
  /// is a list nobody finishes.
  Set<String> get dismissedDuplicates => _dismissedDuplicates;

  /// ISO timestamp of the last successful push, or null. Shown so a maintainer
  /// can tell "I already pushed this" from "I meant to".
  String? get lastPush => _lastPush;

  /// Last four characters of the stored token, which is enough to tell two
  /// tokens apart without ever putting the secret on screen.
  String get tokenHint {
    final t = _token ?? '';
    return t.length <= 4 ? '••••' : '••••${t.substring(t.length - 4)}';
  }

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    _unlocked = p.getBool(_kUnlocked) ?? false;
    _cropOnImport = p.getBool(_kCropOnImport) ?? true;
    _lastPush = p.getString(_kLastPush);
    _dismissedDuplicates = (p.getStringList(_kDismissed) ?? const []).toSet();
    final raw = p.getString(_kTarget);
    if (raw != null) {
      try {
        _target = GitHubTarget.fromJson(
            jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _target = GitHubTarget.defaults;
      }
    }
    // Only reached once unlocked: an app that never opens the menu should not
    // touch the keystore at all.
    if (_unlocked) await _readToken();
  }

  Future<void> _readToken() async {
    try {
      _token = await _secure.read(key: _tokenKey);
      _secureAvailable = true;
    } catch (e) {
      // A missing platform channel costs the push feature, not the app --
      // the same degradation rule UserPhotoStore follows.
      _secureAvailable = false;
      debugPrint('secure storage unavailable, token not read: $e');
    }
  }

  Future<void> setUnlocked(bool value) async {
    if (_unlocked == value) return;
    _unlocked = value;
    await _prefs?.setBool(_kUnlocked, value);
    if (value) {
      await _readToken();
    } else {
      // Locking clears the token but keeps the overlay: the edits are work
      // product, the credential is not.
      _token = null;
      try {
        await _secure.delete(key: _tokenKey);
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> setTarget(GitHubTarget target) async {
    _target = target;
    await _prefs?.setString(_kTarget, jsonEncode(target.toJson()));
    notifyListeners();
  }

  Future<void> setCropOnImport(bool value) async {
    _cropOnImport = value;
    await _prefs?.setBool(_kCropOnImport, value);
    notifyListeners();
  }

  /// Stores the maintainer's access token in the platform keystore.
  ///
  /// Never in [SharedPreferences]: that file is world-readable on a rooted
  /// device and, more to the point, is what the backup export walks.
  /// Returns false when there is no keystore to put it in.
  Future<bool> setToken(String token) async {
    final value = token.trim();
    try {
      if (value.isEmpty) {
        await _secure.delete(key: _tokenKey);
      } else {
        await _secure.write(key: _tokenKey, value: value);
      }
      _token = value.isEmpty ? null : value;
      _secureAvailable = true;
      notifyListeners();
      return true;
    } catch (e) {
      _secureAvailable = false;
      debugPrint('secure storage unavailable, token not saved: $e');
      notifyListeners();
      return false;
    }
  }

  String? get token => _token;

  Future<void> dismissDuplicate(String key) async {
    if (!_dismissedDuplicates.add(key)) return;
    await _prefs?.setStringList(_kDismissed, _dismissedDuplicates.toList());
    notifyListeners();
  }

  Future<void> clearDismissedDuplicates() async {
    _dismissedDuplicates = {};
    await _prefs?.remove(_kDismissed);
    notifyListeners();
  }

  Future<void> markPushed() async {
    _lastPush = DateTime.now().toIso8601String();
    await _prefs?.setString(_kLastPush, _lastPush!);
    notifyListeners();
  }
}

/// Persists the catalog overlay.
///
/// Its own preferences key rather than a field on [CollectionStore], for the
/// same reason the settings are separate: a restore replaces the collector's
/// data wholesale, and it must not be able to resurrect corrections that were
/// already accepted upstream and removed here.
class CatalogOverlayStore {
  static const _key = 'catalog_overlay';

  SharedPreferences? _prefs;
  CatalogOverlay _overlay = CatalogOverlay.empty;

  CatalogOverlay get overlay => _overlay;

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      _overlay = CatalogOverlay.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('catalog overlay unreadable, starting empty: $e');
      _overlay = CatalogOverlay.empty;
    }
  }

  Future<void> save(CatalogOverlay overlay) async {
    _overlay = overlay;
    await _prefs?.setString(_key, jsonEncode(overlay.toJson()));
  }

  Future<void> clear() => save(CatalogOverlay.empty);
}
