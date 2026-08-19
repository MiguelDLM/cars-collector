import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Who this app says it is.
///
/// Read from the built artifact rather than written down here, because the
/// same three facts already live in `pubspec.yaml` and `build.gradle.kts` and
/// a fourth hand-maintained copy is a copy that goes stale. The export
/// manifests stamp the same values, so a bundle always names the build that
/// produced it.
class AppInfo {
  /// Display name. Fixed rather than read from the platform label, which is
  /// localised and truncated by launchers.
  static const displayName = 'Cars collector';

  static String _version = '';
  static String _build = '';
  static String _packageId = '';

  static String get version => _version;
  static String get build => _build;
  static String get packageId => _packageId;

  /// `2.1.0 (3)`, or just the version when the build number adds nothing.
  static String get versionLabel =>
      _build.isEmpty || _build == _version ? _version : '$_version ($_build)';

  /// True once [load] has produced something worth showing. The footer hides
  /// itself rather than rendering an empty version when the platform channel
  /// is unavailable, as it is under `flutter test`.
  static bool get isLoaded => _version.isNotEmpty;

  static Future<void> load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      _version = info.version;
      _build = info.buildNumber;
      _packageId = info.packageName;
    } catch (e) {
      debugPrint('AppInfo unavailable: $e');
    }
  }
}
