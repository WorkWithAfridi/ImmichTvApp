import 'package:flutter/material.dart';

import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';

/// Maps ZORA's dark roles and TV type scale into Material so stock widgets
/// (text fields, progress, dialogs, buttons) render monochrome without local
/// styling. Feature code reads [ZoraType] and [ZoraColors] directly.
abstract final class ZoraTheme {
  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: ZoraColors.primary,
      onPrimary: ZoraColors.onPrimary,
      primaryContainer: ZoraColors.surfaceStrong,
      onPrimaryContainer: ZoraColors.text,
      secondary: ZoraColors.textSecondary,
      onSecondary: ZoraColors.onPrimary,
      secondaryContainer: ZoraColors.surfaceSubtle,
      onSecondaryContainer: ZoraColors.text,
      tertiary: ZoraColors.textSecondary,
      onTertiary: ZoraColors.onPrimary,
      error: ZoraColors.negativeText,
      onError: ZoraColors.onPrimary,
      errorContainer: ZoraColors.surfaceStrong,
      onErrorContainer: ZoraColors.text,
      surface: ZoraColors.surface,
      onSurface: ZoraColors.text,
      onSurfaceVariant: ZoraColors.textSecondary,
      surfaceContainerLowest: ZoraColors.canvas,
      surfaceContainerLow: ZoraColors.surface,
      surfaceContainer: ZoraColors.surfaceRaised,
      surfaceContainerHigh: ZoraColors.surfaceSubtle,
      surfaceContainerHighest: ZoraColors.surfaceStrong,
      outline: ZoraColors.borderStrong,
      outlineVariant: ZoraColors.borderSubtle,
      inverseSurface: ZoraColors.text,
      onInverseSurface: ZoraColors.canvas,
      inversePrimary: ZoraColors.canvas,
      shadow: ZoraColors.media,
      scrim: ZoraColors.scrim,
      surfaceTint: ZoraColors.transparent,
    );

    const textTheme = TextTheme(
      displayLarge: ZoraType.displayLarge,
      displayMedium: ZoraType.displayLarge,
      displaySmall: ZoraType.h1,
      headlineLarge: ZoraType.h1,
      headlineMedium: ZoraType.h2,
      headlineSmall: ZoraType.h2,
      titleLarge: ZoraType.h3,
      titleMedium: ZoraType.title,
      titleSmall: ZoraType.control,
      bodyLarge: ZoraType.bodyLarge,
      bodyMedium: ZoraType.secondary,
      bodySmall: ZoraType.label,
      labelLarge: ZoraType.control,
      labelMedium: ZoraType.label,
      labelSmall: ZoraType.label,
    );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: ZoraType.body,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      scaffoldBackgroundColor: ZoraColors.canvas,
      canvasColor: ZoraColors.canvas,
      dividerColor: ZoraColors.borderSubtle,
      focusColor: ZoraColors.selection,
      hoverColor: ZoraColors.selection,
      highlightColor: ZoraColors.transparent,
      splashFactory: NoSplash.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      iconTheme: const IconThemeData(
        color: ZoraColors.text,
        size: TvMetrics.iconSize,
      ),
      dividerTheme: const DividerThemeData(
        color: ZoraColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: ZoraColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: const BorderSide(color: ZoraColors.borderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ZoraColors.surfaceRaised,
        surfaceTintColor: ZoraColors.transparent,
        barrierColor: ZoraColors.scrim,
        elevation: 0,
        titleTextStyle: ZoraType.h2,
        contentTextStyle: ZoraType.bodyLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sheet),
          side: const BorderSide(color: ZoraColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZoraColors.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: const BorderSide(color: ZoraColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: const BorderSide(color: ZoraColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: const BorderSide(
            color: ZoraColors.focus,
            width: TvMetrics.focusRing,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: const BorderSide(color: ZoraColors.negativeText),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: const BorderSide(
            color: ZoraColors.negativeText,
            width: TvMetrics.focusRing,
          ),
        ),
        labelStyle: ZoraType.secondary,
        floatingLabelStyle: ZoraType.label.copyWith(color: ZoraColors.text),
        hintStyle: ZoraType.secondary.copyWith(color: ZoraColors.textMuted),
        helperStyle: ZoraType.label,
        errorStyle: ZoraType.label.copyWith(color: ZoraColors.negativeText),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: ZoraColors.text,
        selectionColor: ZoraColors.selection,
        selectionHandleColor: ZoraColors.text,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, TvMetrics.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: Space.s24),
          backgroundColor: ZoraColors.primary,
          foregroundColor: ZoraColors.onPrimary,
          disabledBackgroundColor: ZoraColors.surfaceSubtle,
          disabledForegroundColor: ZoraColors.textDisabled,
          textStyle: ZoraType.control,
          shape: controlShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, TvMetrics.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: Space.s24),
          foregroundColor: ZoraColors.text,
          side: const BorderSide(color: ZoraColors.borderStrong),
          textStyle: ZoraType.control,
          shape: controlShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, TvMetrics.controlHeight),
          foregroundColor: ZoraColors.text,
          textStyle: ZoraType.control,
          shape: controlShape,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: ZoraColors.surface,
          foregroundColor: ZoraColors.textSecondary,
          selectedBackgroundColor: ZoraColors.primary,
          selectedForegroundColor: ZoraColors.onPrimary,
          side: const BorderSide(color: ZoraColors.borderStrong),
          textStyle: ZoraType.control,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? ZoraColors.onPrimary
              : ZoraColors.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? ZoraColors.primary
              : ZoraColors.surfaceStrong,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(
          ZoraColors.borderStrong,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ZoraColors.text,
        linearTrackColor: ZoraColors.surfaceSubtle,
        circularTrackColor: ZoraColors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ZoraColors.text,
        contentTextStyle: ZoraType.secondary.copyWith(
          color: ZoraColors.onPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ZoraColors.surfaceStrong,
          borderRadius: BorderRadius.circular(Radii.compact),
        ),
        textStyle: ZoraType.label.copyWith(color: ZoraColors.text),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
