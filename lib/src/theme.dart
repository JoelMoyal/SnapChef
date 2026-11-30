import 'package:flutter/material.dart';

/// SnapChef brand palette, from the brand sheet.
abstract final class BrandColors {
  /// Main orange: buttons, selected states, the app icon.
  static const orange = Color(0xFFFF7A00);

  /// Lighter orange for highlights and containers.
  static const lightOrange = Color(0xFFFFA24D);

  /// Leaf green, for success and accents.
  static const green = Color(0xFF34C759);

  /// App background.
  static const background = Color(0xFFFAFAFA);

  /// Text and the wordmark.
  static const ink = Color(0xFF1A1A1A);

  /// Orange for text links and outlined buttons. The main orange is too light
  /// to read as text on the background, so this is the same hue, darker.
  static const orangeText = Color(0xFFB85000);
}

final _scheme =
    ColorScheme.fromSeed(
      seedColor: BrandColors.orange,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    ).copyWith(
      primary: BrandColors.orange,
      onPrimary: Colors.white,
      secondary: BrandColors.lightOrange,
      onSecondary: BrandColors.ink,
      tertiary: BrandColors.green,
      onTertiary: Colors.white,
      surface: BrandColors.background,
      onSurface: BrandColors.ink,
    );

final _textButtonStyle = ButtonStyle(
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.disabled) ? null : BrandColors.orangeText,
  ),
);

/// Shared app theme. Keep visual choices here so every screen looks consistent.
final ThemeData snapChefTheme = ThemeData(
  useMaterial3: true,
  colorScheme: _scheme,
  scaffoldBackgroundColor: BrandColors.background,
  appBarTheme: const AppBarTheme(
    backgroundColor: BrandColors.background,
    foregroundColor: BrandColors.ink,
  ),
  textButtonTheme: TextButtonThemeData(style: _textButtonStyle),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: _textButtonStyle.copyWith(
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? null
            : const BorderSide(color: BrandColors.orange),
      ),
    ),
  ),
);
