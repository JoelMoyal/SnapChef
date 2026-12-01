import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// SnapChef brand palette, from the brand sheet.
abstract final class BrandColors {
  /// Main orange: buttons, selected states, the app icon.
  static const orange = Color(0xFFFF7A00);

  /// Lighter orange for highlights and containers.
  static const lightOrange = Color(0xFFFFA24D);

  /// Leaf green, for success and accents. Also iOS's system green.
  static const green = Color(0xFF34C759);

  /// App background.
  static const background = Color(0xFFFFFDF9);

  /// Quiet surfaces and separators keep the food and next action prominent.
  static const soft = Color(0xFFF3F0EA);
  static const separator = Color(0xFFE5E0D8);

  /// Text and the wordmark.
  static const ink = Color(0xFF1A1A1A);

  /// Orange for text links and outlined buttons. The main orange is too light
  /// to read as text on the background, so this is the same hue, darker.
  static const orangeText = Color(0xFFB85000);

  /// Green for text such as "You have everything". The leaf green is too
  /// light to read; this is 5.2:1 on white.
  static const greenText = Color(0xFF1E7D34);

  /// iOS's fill for text fields and other controls on a light background.
  static const iosFill = soft;

  /// iOS's hairline separator color.
  static const iosSeparator = separator;
}

/// Whether [platform] gets iOS-style controls and layout.
bool isCupertino(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

/// The app theme for the current platform.
ThemeData get snapChefTheme => buildSnapChefTheme(defaultTargetPlatform);

/// Brand colors on both platforms. On iOS the shapes follow Apple's Human
/// Interface Guidelines: rounded-rectangle buttons, filled text fields,
/// flat grouped cards and a flat navigation bar.
ThemeData buildSnapChefTheme(TargetPlatform platform) {
  final ios = isCupertino(platform);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: BrandColors.orange,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).copyWith(
        primary: BrandColors.orange,
        // White on this orange is 2.6:1, below the 4.5:1 that text needs.
        // Dark ink is 6.7:1.
        onPrimary: BrandColors.ink,
        secondary: BrandColors.lightOrange,
        onSecondary: BrandColors.ink,
        tertiary: BrandColors.green,
        onTertiary: Colors.white,
        surface: BrandColors.background,
        onSurface: BrandColors.ink,
        onSurfaceVariant: const Color(0xFF66625B),
        surfaceContainerHighest: BrandColors.soft,
        outlineVariant: BrandColors.separator,
      );

  WidgetStateProperty<T?> enabledOnly<T>(T value) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? null : value,
      );

  final OutlinedBorder? buttonShape = ios
      ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
      : null;
  final buttonLabel = ios
      ? const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)
      : null;
  final linkStyle = ButtonStyle(
    foregroundColor: enabledOnly(BrandColors.orangeText),
    shape: WidgetStatePropertyAll(buttonShape),
    textStyle: WidgetStatePropertyAll(buttonLabel),
  );

  return ThemeData(
    useMaterial3: true,
    platform: platform,
    colorScheme: scheme,
    scaffoldBackgroundColor: BrandColors.background,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.15,
      ),
      headlineSmall: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.6,
        height: 1.2,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      bodyLarge: TextStyle(fontSize: 17, height: 1.45),
      bodyMedium: TextStyle(fontSize: 16, height: 1.4),
      bodySmall: TextStyle(fontSize: 13, height: 1.4),
    ),
    cupertinoOverrideTheme: const CupertinoThemeData(
      primaryColor: BrandColors.orange,
      scaffoldBackgroundColor: BrandColors.background,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: BrandColors.background,
      foregroundColor: BrandColors.ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: ios ? 0 : null,
      centerTitle: ios ? true : null,
      titleTextStyle: ios
          ? const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: BrandColors.ink,
            )
          : null,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(buttonShape),
        textStyle: WidgetStatePropertyAll(buttonLabel),
        minimumSize: ios ? const WidgetStatePropertyAll(Size(64, 50)) : null,
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: linkStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: linkStyle.copyWith(
        side: enabledOnly(const BorderSide(color: BrandColors.orange)),
        minimumSize: ios ? const WidgetStatePropertyAll(Size(64, 50)) : null,
      ),
    ),
    inputDecorationTheme: ios
        ? InputDecorationTheme(
            filled: true,
            fillColor: BrandColors.iosFill,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: BrandColors.orange,
                width: 1.5,
              ),
            ),
          )
        : null,
    cardTheme: ios
        ? CardThemeData(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          )
        : null,
    chipTheme: ios
        ? ChipThemeData(
            backgroundColor: BrandColors.soft,
            selectedColor: const Color(0xFFFFE2C7),
            checkmarkColor: BrandColors.orangeText,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          )
        : null,
    dialogTheme: ios
        ? DialogThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          )
        : null,
    dividerTheme: ios
        ? const DividerThemeData(
            color: BrandColors.iosSeparator,
            thickness: 0.5,
            space: 0.5,
          )
        : null,
  );
}
