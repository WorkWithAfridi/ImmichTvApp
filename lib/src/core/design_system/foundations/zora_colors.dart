import 'dart:ui';

/// ZORA's dark (Obsidian) color roles: the only palette Immich TV renders.
///
/// The values mirror `StudioPalette.dark` in `../tokens/studio_tokens.dart`,
/// generated from `docs/design/tokens.json`. They are repeated here as
/// literals so widgets can stay `const`; `zora_colors_test.dart` fails if the
/// two drift. Every role is an equal-channel gray. Photos and video keep their
/// own colors inside their content regions only.
abstract final class ZoraColors {
  static const canvas = Color(0xFF080808);
  static const surface = Color(0xFF121212);
  static const surfaceRaised = Color(0xFF181818);
  static const surfaceSubtle = Color(0xFF242424);
  static const surfaceStrong = Color(0xFF2E2E2E);
  static const text = Color(0xFFF5F5F5);
  static const textSecondary = Color(0xFFB8B8B8);
  static const textMuted = Color(0xFFA3A3A3);
  static const textDisabled = Color(0xFF707070);
  static const borderSubtle = Color(0xFF292929);
  static const borderStrong = Color(0xFF7D7D7D);
  static const primary = Color(0xFFF5F5F5);
  static const primaryHover = Color(0xFFFFFFFF);
  static const onPrimary = Color(0xFF080808);
  static const focus = Color(0xFFF5F5F5);
  static const selection = Color(0x29F5F5F5);
  static const scrim = Color(0x9E000000);
  static const onMedia = Color(0xFFFFFFFF);
  static const skeleton = Color(0xFF242424);
  static const positiveFill = Color(0xFFB8B8B8);
  static const positiveText = Color(0xFFF5F5F5);
  static const positiveSoft = Color(0x20F5F5F5);
  static const negativeFill = Color(0xFFB8B8B8);
  static const negativeText = Color(0xFFF5F5F5);
  static const negativeSoft = Color(0x20F5F5F5);
  static const warningFill = Color(0xFFB8B8B8);
  static const warningText = Color(0xFFF5F5F5);
  static const warningSoft = Color(0x20F5F5F5);
  static const infoFill = Color(0xFFB8B8B8);
  static const infoText = Color(0xFFF5F5F5);
  static const infoSoft = Color(0x20F5F5F5);

  // Product roles (docs/design/DESIGN_SYSTEM.md). All grayscale.

  /// Behind photos and video: true black so letterboxing disappears on TVs.
  static const media = Color(0xFF000000);

  /// Scrim for controls drawn over photos and video.
  static const mediaScrim = Color(0xB3000000);

  /// A soft halo outside the focus ring so it reads on light artwork.
  static const focusHalo = Color(0x66000000);

  static const transparent = Color(0x00000000);
}
