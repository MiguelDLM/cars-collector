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

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: racingRed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: racingRed,
      secondary: pistonGold,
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
      default:
        return racingRed;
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
