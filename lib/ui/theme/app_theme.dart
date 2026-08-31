import 'package:flutter/material.dart';

/// Mobile-first theme.
///
/// Touch targets are sized for thumbs (44dp minimum), and the palette is dark
/// by default because a photo grid of glossy die-cast toys reads better against
/// a dark ground than the previous white background.
class AppTheme {
  static const racingRed = Color(0xFFD32F2F);
  static const pistonGold = Color(0xFFFFC107);
  static const surface = Color(0xFF16171B);
  static const surfaceRaised = Color(0xFF212329);
  static const surfaceCard = Color(0xFF2A2D35);

  /// Cars the collector added themselves. A distinct hue so a shelf of
  /// customs is visibly not part of the shipped catalog.
  static const customAccent = Color(0xFFBA68C8);

  /// "You own this". Named rather than reached for as `Colors.green.shade600`
  /// at each call site, so the one place that decides it is also the place a
  /// contrast test can check.
  static const ownedGreen = Color(0xFF2E7D32);

  /// The same state where it is a glyph or a label rather than a fill, and so
  /// needs to read against a dark card instead of carrying white text.
  static const ownedGreenBright = Color(0xFF66BB6A);

  /// Mainline's accent, lighter than [racingRed].
  ///
  /// Accents are drawn as 11px text and hairline borders straight onto
  /// `surfaceCard`, where the brand red manages only 2.77:1. This clears 3:1.
  /// The full-strength red stays for fills, which carry white text at 4.98:1.
  static const mainlineAccent = Color(0xFFEF5350);

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: racingRed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: racingRed,
      // fromSeed pairs its own light-toned primary with a dark red onPrimary.
      // Overriding primary alone left that dark red in place, so every filled
      // button drew dark red text: 1.05:1 against surfaceCard, invisible, and
      // 2.63:1 even on racingRed itself. White clears 4.5:1 on both.
      onPrimary: Colors.white,
      secondary: pistonGold,
      onSecondary: Colors.black,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceRaised,
        indicatorColor: racingRed.withValues(alpha: 0.22),
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceRaised,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: racingRed, width: 1.6),
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: surfaceRaised,
        selectedColor: racingRed,
        showCheckmark: false,
        side: BorderSide.none,
        labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceCard,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Accent colour per collection, so a card's line is identifiable at a glance.
  static Color forCollection(String type) {
    switch (type) {
      case 'Mini Racers':
        return const Color(0xFF42A5F5);
      case 'Color Changers':
        return const Color(0xFF26A69A);
      case 'Glow Racers':
        return const Color(0xFF9CCC65);
      case 'Light Up':
        return const Color(0xFFFFD54F);
      case 'Neon Racers':
        return const Color(0xFFE040FB);
      case 'Ice Racers':
        return const Color(0xFF80DEEA);
      case 'Holiday':
        return const Color(0xFF66BB6A);
      case 'Personalizados':
        return customAccent;
      default:
        return mainlineAccent;
    }
  }

  static Color forRarity(String rarity) {
    switch (rarity) {
      case 'Chase':
        return pistonGold;
      case 'Exclusive':
        return const Color(0xFFAB47BC);
      default:
        return Colors.transparent;
    }
  }
}
