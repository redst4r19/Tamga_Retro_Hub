import 'package:flutter/material.dart';

/// Color tokens for the Tanga Retro Hub dark retro-modern aesthetic.
abstract final class RetroColors {
  static const Color background = Color(0xFF09101E);
  static const Color surface = Color(0xFF111C33);
  static const Color surfaceContainer = Color(0xFF182542);
  static const Color surfaceHighlight = Color(0xFF213257);

  static const Color amberGold = Color(0xFFF59E0B);
  static const Color amberGlow = Color(0xFFFBBF24);
  static const Color neonCyan = Color(0xFF22D3EE);
  static const Color crimsonAlert = Color(0xFFEF4444);
  static const Color emeraldFuel = Color(0xFF10B981);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color borderSubtle = Color(0xFF243559);

  // Convenient aliases for semantic usage across hub and games.
  static const Color primaryAccent = amberGold;
  static const Color secondaryAccent = neonCyan;
  static const Color danger = crimsonAlert;
  static const Color success = emeraldFuel;
}

/// Material 3 dark retro-modern theme configuration for Tanga Retro Hub.
abstract final class RetroTheme {
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: RetroColors.amberGold,
      onPrimary: RetroColors.background,
      primaryContainer: Color(0xFF452A04),
      onPrimaryContainer: RetroColors.amberGlow,
      secondary: RetroColors.neonCyan,
      onSecondary: RetroColors.background,
      secondaryContainer: Color(0xFF083344),
      onSecondaryContainer: Color(0xFFA5F3FC),
      tertiary: RetroColors.emeraldFuel,
      onTertiary: RetroColors.background,
      error: RetroColors.crimsonAlert,
      onError: RetroColors.textPrimary,
      surface: RetroColors.surface,
      onSurface: RetroColors.textPrimary,
      surfaceContainerLowest: RetroColors.background,
      surfaceContainerLow: Color(0xFF0D1629),
      surfaceContainer: RetroColors.surfaceContainer,
      surfaceContainerHigh: RetroColors.surfaceHighlight,
      surfaceContainerHighest: Color(0xFF2A3E6B),
      onSurfaceVariant: RetroColors.textSecondary,
      outline: RetroColors.borderSubtle,
      outlineVariant: Color(0xFF1A2947),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: RetroColors.background,
      canvasColor: RetroColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: RetroColors.background,
        foregroundColor: RetroColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: RetroColors.amberGold,
          foregroundColor: RetroColors.background,
          disabledBackgroundColor: RetroColors.surfaceContainer,
          disabledForegroundColor: RetroColors.textMuted,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: RetroColors.amberGold,
          foregroundColor: RetroColors.background,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: RetroColors.neonCyan,
          side: const BorderSide(color: RetroColors.borderSubtle, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: RetroColors.neonCyan,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return RetroColors.background;
          }
          return RetroColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return RetroColors.amberGold;
          }
          return RetroColors.surfaceContainer;
        }),
        trackOutlineColor: WidgetStateProperty.all(RetroColors.borderSubtle),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: RetroColors.neonCyan,
        inactiveTrackColor: RetroColors.surfaceContainer,
        thumbColor: RetroColors.amberGold,
        overlayColor: Color.fromRGBO(245, 158, 11, 0.18),
        valueIndicatorColor: RetroColors.surfaceHighlight,
        valueIndicatorTextStyle: TextStyle(
          color: RetroColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: RetroColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RetroColors.surfaceContainer,
        contentTextStyle: const TextStyle(
          color: RetroColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: RetroColors.borderSubtle),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 32,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
        headlineMedium: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
        ),
        headlineSmall: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
        titleLarge: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
        titleMedium: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        titleSmall: TextStyle(
          color: RetroColors.textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 15,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          color: RetroColors.textSecondary,
          fontSize: 13,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          color: RetroColors.textMuted,
          fontSize: 12,
          height: 1.35,
        ),
        labelLarge: TextStyle(
          color: RetroColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
        labelMedium: TextStyle(
          color: RetroColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  /// Reusable dark glass/card container decoration for hub panels.
  static BoxDecoration panelDecoration({
    Color? borderColor,
    Color backgroundColor = RetroColors.surface,
    double radius = 18,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? RetroColors.borderSubtle,
        width: 1.2,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.35),
          blurRadius: 16,
          offset: Offset(0, 8),
        ),
      ],
    );
  }
}
