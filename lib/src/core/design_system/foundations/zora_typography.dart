import 'package:flutter/painting.dart';

import 'zora_colors.dart';

/// ZORA's TV type scale on the 1280 × 720 TV canvas (docs/design/tokens.json
/// → `tv.typography`). Manrope sets headings, Inter sets body and controls.
/// Both are bundled under `assets/fonts/`; nothing is fetched at runtime.
abstract final class ZoraType {
  static const display = 'Manrope';
  static const body = 'Inter';
  static const fallback = <String>['Noto Sans', 'Roboto', 'sans-serif'];

  /// The one headline over Home's full-screen photo.
  static const hero = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 52,
    height: 60 / 52,
    fontWeight: FontWeight.w800,
    letterSpacing: -1,
    color: ZoraColors.onMedia,
  );
  static const displayLarge = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 40,
    height: 48 / 40,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: ZoraColors.text,
  );
  static const h1 = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 30,
    height: 38 / 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: ZoraColors.text,
  );
  static const h2 = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: ZoraColors.text,
  );
  static const h3 = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
    color: ZoraColors.text,
  );
  static const title = TextStyle(
    fontFamily: display,
    fontFamilyFallback: fallback,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w700,
    color: ZoraColors.text,
  );
  static const bodyLarge = TextStyle(
    fontFamily: body,
    fontFamilyFallback: fallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    color: ZoraColors.text,
  );
  static const secondary = TextStyle(
    fontFamily: body,
    fontFamilyFallback: fallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: ZoraColors.textSecondary,
  );
  static const control = TextStyle(
    fontFamily: body,
    fontFamilyFallback: fallback,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    color: ZoraColors.text,
  );
  static const label = TextStyle(
    fontFamily: body,
    fontFamilyFallback: fallback,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.12,
    color: ZoraColors.textSecondary,
  );

  /// Uppercase group labels such as rail sections.
  static const overline = TextStyle(
    fontFamily: body,
    fontFamilyFallback: fallback,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    color: ZoraColors.textMuted,
  );

  /// Figures that update or are compared (counts, durations, clocks).
  static const figures = <FontFeature>[FontFeature.tabularFigures()];
}
