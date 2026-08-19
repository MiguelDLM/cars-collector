import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:disney_cars_diecast_collector/ui/theme/app_theme.dart';

/// Contrast ratio per WCAG 2.1, on the colours as drawn.
double contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

/// Guards the button colours against the failure that shipped once already:
/// `ColorScheme.fromSeed(...).copyWith(primary: racingRed)` overrides the
/// background but keeps fromSeed's dark-red `onPrimary`, which drew button
/// labels at 1.05:1 on `surfaceCard` -- text the same colour as its own
/// background.
///
/// FilledButton takes its foreground from `onPrimary` whatever background
/// `styleFrom` sets, so every pair below is a real combination the app draws.
void main() {
  final scheme = AppTheme.dark.colorScheme;

  // 4.5:1 is the WCAG AA floor for body text; these labels are 14-15px.
  const aa = 4.5;
  // 3:1 is the floor for large text and for icon glyphs.
  const aaLarge = 3.0;

  group('button labels are legible', () {
    test('on the neutral card background', () {
      // "Marcar como mía" and the unfilled wishlist heart.
      expect(contrast(scheme.onPrimary, AppTheme.surfaceCard),
          greaterThanOrEqualTo(aa));
    });

    test('on the primary red', () {
      // "Guardar", "Ver N resultados", "Eliminar", the wishlisted heart.
      expect(contrast(scheme.onPrimary, AppTheme.racingRed),
          greaterThanOrEqualTo(aa));
    });

    test('on the owned green', () {
      expect(contrast(scheme.onPrimary, AppTheme.ownedGreen),
          greaterThanOrEqualTo(aaLarge));
    });

    test('on the raised surface behind the sheets', () {
      expect(contrast(scheme.onSurface, AppTheme.surfaceRaised),
          greaterThanOrEqualTo(aa));
    });
  });

  group('collection accents stay distinguishable', () {
    test('every line accent reads against the card it sits on', () {
      for (final line in const [
        'Mainline 1:55',
        'Mini Racers',
        'Color Changers',
        'Glow Racers',
        'Personalizados',
      ]) {
        final accent = AppTheme.forCollection(line);
        expect(contrast(accent, AppTheme.surfaceCard), greaterThanOrEqualTo(aaLarge),
            reason: '$line accent is too close to the card background');
      }
    });

    test('no two lines share an accent', () {
      final accents = [
        'Mainline 1:55',
        'Mini Racers',
        'Color Changers',
        'Glow Racers',
        'Personalizados',
      ].map(AppTheme.forCollection).toList();

      expect(accents.toSet(), hasLength(accents.length));
    });
  });
}
