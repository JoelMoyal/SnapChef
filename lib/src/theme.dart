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

  /// App background: a warm cream, just deep enough that white cards lift
  /// off it without needing heavy shadows.
  static const background = Color(0xFFFAF6F0);

  /// Cards and grouped lists sit on the background in plain white.
  static const card = Colors.white;

  /// Quiet surfaces and separators keep the food and next action prominent.
  static const soft = Color(0xFFF1ECE4);
  static const separator = Color(0xFFE8E2D9);

  /// Tinted fills behind orange and green content: badges, step numbers,
  /// the "you have everything" panel.
  static const orangeSoft = Color(0xFFFFEEDD);
  static const greenSoft = Color(0xFFE4F4E8);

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

/// Corner radii and depth shared by cards, so every surface in the app reads
/// as one family.
abstract final class BrandShapes {
  /// Cards, photos and the capture panel.
  static const cardRadius = 22.0;

  /// Small tiles inside cards, such as ingredient avatars and thumbnails.
  static const tileRadius = 14.0;

  /// A soft, low shadow: enough to lift a white card off the cream
  /// background without looking like a floating Material sheet.
  static const cardShadow = [
    BoxShadow(color: Color(0x0F2B1A08), blurRadius: 20, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0A2B1A08), blurRadius: 3, offset: Offset(0, 1)),
  ];

  /// A white rounded card with the shared shadow.
  static BoxDecoration card({double radius = cardRadius}) => BoxDecoration(
    color: BrandColors.card,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: cardShadow,
  );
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

  // Rounded on both platforms: the soft, friendly shape suits a food app
  // better than Material's full pills or sharp corners.
  final OutlinedBorder buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  const buttonLabel = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );
  final linkStyle = ButtonStyle(
    foregroundColor: enabledOnly(BrandColors.orangeText),
    shape: WidgetStatePropertyAll(buttonShape),
    textStyle: const WidgetStatePropertyAll(buttonLabel),
  );
  final fieldRadius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    platform: platform,
    colorScheme: scheme,
    scaffoldBackgroundColor: BrandColors.background,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
        height: 1.12,
      ),
      headlineSmall: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        height: 1.2,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.25,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      bodyLarge: TextStyle(fontSize: 17, height: 1.45),
      bodyMedium: TextStyle(fontSize: 16, height: 1.4),
      bodySmall: TextStyle(fontSize: 13, height: 1.4),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: BrandColors.ink,
            )
          : null,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(buttonShape),
        textStyle: const WidgetStatePropertyAll(buttonLabel),
        minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
        elevation: const WidgetStatePropertyAll(0),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: linkStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: linkStyle.copyWith(
        side: enabledOnly(
          const BorderSide(color: BrandColors.orange, width: 1.5),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
      ),
    ),
    inputDecorationTheme: ios
        ? InputDecorationTheme(
            filled: true,
            fillColor: BrandColors.card,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: fieldRadius,
              borderSide: const BorderSide(color: BrandColors.separator),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: fieldRadius,
              borderSide: const BorderSide(color: BrandColors.separator),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: fieldRadius,
              borderSide: const BorderSide(
                color: BrandColors.orange,
                width: 1.5,
              ),
            ),
          )
        : null,
    cardTheme: CardThemeData(
      color: BrandColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandShapes.cardRadius),
        side: const BorderSide(color: BrandColors.separator, width: 0.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: BrandColors.card,
      selectedColor: BrandColors.orangeSoft,
      checkmarkColor: BrandColors.orangeText,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? BrandColors.lightOrange
              : BrandColors.separator,
        ),
      ),
      labelStyle: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: BrandColors.ink,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      shape: const StadiumBorder(),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: BrandColors.ink,
      actionTextColor: BrandColors.lightOrange,
      contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: BrandColors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: BrandColors.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: BrandColors.orangeSoft,
    ),
    dialogTheme: ios
        ? DialogThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          )
        : null,
    dividerTheme: const DividerThemeData(
      color: BrandColors.separator,
      thickness: 0.5,
      space: 0.5,
    ),
  );
}
