import 'package:flutter/material.dart';

import 'design_tokens.dart';

ThemeData buildCobaltClarityTheme({bool highContrast = false}) {
  final outlineColor = highContrast
      ? DesignTokens.inkSecondary
      : DesignTokens.spatialGlassBorderSoft;
  final cardBg = highContrast
      ? DesignTokens.surface
      : DesignTokens.spatialGlassFill;
  const scaffoldBg = DesignTokens.canvas;

  final colorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: DesignTokens.primary,
    onPrimary: Colors.white,
    primaryContainer: DesignTokens.softSurface,
    onPrimaryContainer: DesignTokens.primaryPressed,
    secondary: DesignTokens.highlight,
    onSecondary: Colors.white,
    secondaryContainer: DesignTokens.surfaceAlt,
    onSecondaryContainer: DesignTokens.inkPrimary,
    tertiary: DesignTokens.success,
    onTertiary: Colors.white,
    error: DesignTokens.danger,
    onError: Colors.white,
    surface: DesignTokens.surface,
    onSurface: DesignTokens.inkPrimary,
    onSurfaceVariant: highContrast
        ? DesignTokens.inkPrimary
        : DesignTokens.inkSecondary,
    outline: highContrast ? DesignTokens.inkSecondary : DesignTokens.border,
    outlineVariant: DesignTokens.border,
    surfaceContainerLowest: DesignTokens.canvas,
    surfaceContainerLow: DesignTokens.surfaceAlt,
    surfaceContainer: DesignTokens.surfaceAlt,
    surfaceContainerHigh: const Color(0xFF24334D),
    surfaceContainerHighest: const Color(0xFF2B3D5B),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: scaffoldBg,
    canvasColor: DesignTokens.surface,
    fontFamily: DesignTokens.fontFamily,
    appBarTheme: AppBarTheme(
      backgroundColor: highContrast
          ? DesignTokens.surface
          : const Color(0xAD0D1525),
      surfaceTintColor: Colors.transparent,
      foregroundColor: DesignTokens.inkPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontFamily: DesignTokens.fontFamily,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: DesignTokens.inkPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.spatialPanelRadius),
        side: BorderSide(color: outlineColor, width: highContrast ? 1.5 : 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: DesignTokens.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.spatialPanelRadius),
        side: BorderSide(color: outlineColor),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: DesignTokens.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: DesignTokens.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: outlineColor),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(DesignTokens.surface),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: DesignTokens.surfaceAlt,
      contentTextStyle: const TextStyle(
        fontFamily: DesignTokens.fontFamily,
        color: DesignTokens.inkPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: DesignTokens.spatialGlassBorder),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: DesignTokens.inkPrimary,
      unselectedLabelColor: DesignTokens.inkMuted,
      indicatorColor: DesignTokens.primary,
      dividerColor: DesignTokens.border,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: DesignTokens.surfaceAlt,
      hintStyle: const TextStyle(color: DesignTokens.inkMuted),
      labelStyle: const TextStyle(color: DesignTokens.inkSecondary),
      prefixIconColor: DesignTokens.inkSecondary,
      suffixIconColor: DesignTokens.inkSecondary,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: const BorderSide(color: DesignTokens.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: BorderSide(color: outlineColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: const BorderSide(color: DesignTokens.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: const BorderSide(color: DesignTokens.danger, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: DesignTokens.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
        textStyle: const TextStyle(
          fontFamily: DesignTokens.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DesignTokens.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
        textStyle: const TextStyle(
          fontFamily: DesignTokens.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: DesignTokens.primary,
      foregroundColor: Colors.white,
      elevation: 4,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: DesignTokens.inkPrimary,
        backgroundColor: const Color(0x3D1E2B42),
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: outlineColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: DesignTokens.primary),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: DesignTokens.surfaceAlt,
      selectedColor: const Color(0x332563EB),
      secondarySelectedColor: const Color(0x332563EB),
      labelStyle: const TextStyle(
        fontFamily: DesignTokens.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: DesignTokens.inkPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusChip),
        side: BorderSide(color: outlineColor),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return DesignTokens.inkSecondary;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return DesignTokens.primary;
        return DesignTokens.spatialTrack;
      }),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: DesignTokens.inkPrimary,
        letterSpacing: -0.4,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: DesignTokens.inkPrimary,
        letterSpacing: -0.2,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: DesignTokens.inkPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: DesignTokens.inkPrimary,
      ),
      bodyLarge: TextStyle(fontSize: 15, color: DesignTokens.inkPrimary),
      bodyMedium: TextStyle(fontSize: 14, color: DesignTokens.inkSecondary),
      bodySmall: TextStyle(fontSize: 12, color: DesignTokens.inkMuted),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 360),
      showDuration: Duration(seconds: 2),
    ),
    dividerTheme: const DividerThemeData(
      color: DesignTokens.border,
      thickness: 1,
    ),
  );
}

ThemeData buildCobaltLightTheme({bool highContrast = false}) {
  const lightCanvas = Color(0xFFF1F5F9);
  const lightSurface = Color(0xFFFFFFFF);
  const lightSurfaceAlt = Color(0xFFF8FAFC);
  const darkInk = Color(0xFF0F172A);
  const mutedInk = Color(0xFF475569);
  final outlineColor = highContrast ? darkInk : const Color(0xFFCBD5E1);

  final colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: DesignTokens.primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFDBEAFE),
    onPrimaryContainer: const Color(0xFF1E3A8A),
    secondary: DesignTokens.highlight,
    onSecondary: Colors.white,
    secondaryContainer: lightSurfaceAlt,
    onSecondaryContainer: darkInk,
    tertiary: DesignTokens.success,
    onTertiary: Colors.white,
    error: DesignTokens.danger,
    onError: Colors.white,
    surface: lightSurface,
    onSurface: darkInk,
    onSurfaceVariant: highContrast ? darkInk : mutedInk,
    outline: outlineColor,
    outlineVariant: const Color(0xFFE2E8F0),
    surfaceContainerLowest: lightSurface,
    surfaceContainerLow: lightSurfaceAlt,
    surfaceContainer: lightCanvas,
    surfaceContainerHigh: const Color(0xFFE2E8F0),
    surfaceContainerHighest: const Color(0xFFCBD5E1),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: lightCanvas,
    canvasColor: lightSurface,
    fontFamily: DesignTokens.fontFamily,
    appBarTheme: const AppBarTheme(
      backgroundColor: lightSurface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: darkInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: DesignTokens.fontFamily,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: darkInk,
      ),
    ),
    cardTheme: CardThemeData(
      color: lightSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.spatialPanelRadius),
        side: BorderSide(color: outlineColor, width: highContrast ? 1.5 : 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: lightSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.spatialPanelRadius),
        side: BorderSide(color: outlineColor),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: lightSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: lightSurface,
      surfaceTintColor: Colors.transparent,
      textStyle: const TextStyle(color: darkInk),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: outlineColor),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(lightSurface),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: darkInk,
      unselectedLabelColor: mutedInk,
      indicatorColor: DesignTokens.primary,
      dividerColor: Color(0xFFE2E8F0),
    ),
    iconTheme: const IconThemeData(color: darkInk),
    listTileTheme: const ListTileThemeData(
      iconColor: mutedInk,
      textColor: darkInk,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: lightSurfaceAlt,
      labelStyle: const TextStyle(color: mutedInk),
      hintStyle: const TextStyle(color: Color(0xFF64748B)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: BorderSide(color: outlineColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: BorderSide(color: outlineColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusInput),
        borderSide: const BorderSide(color: DesignTokens.primary, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: DesignTokens.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
        textStyle: const TextStyle(
          fontFamily: DesignTokens.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DesignTokens.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
        textStyle: const TextStyle(
          fontFamily: DesignTokens.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: DesignTokens.primary,
      foregroundColor: Colors.white,
      elevation: 4,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: darkInk,
        backgroundColor: lightSurface,
        minimumSize: const Size(
          DesignTokens.minTouchTarget,
          DesignTokens.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: outlineColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: DesignTokens.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: lightSurfaceAlt,
      selectedColor: const Color(0xFFDBEAFE),
      secondarySelectedColor: const Color(0xFFDBEAFE),
      secondaryLabelStyle: const TextStyle(
        fontFamily: DesignTokens.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Color(0xFF1E3A8A),
      ),
      labelStyle: const TextStyle(
        fontFamily: DesignTokens.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: darkInk,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusChip),
        side: BorderSide(color: outlineColor),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return mutedInk;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return DesignTokens.primary;
        return const Color(0xFFCBD5E1);
      }),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: darkInk,
        letterSpacing: -0.4,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: darkInk,
        letterSpacing: -0.2,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: darkInk,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: darkInk,
      ),
      bodyLarge: TextStyle(fontSize: 15, color: darkInk),
      bodyMedium: TextStyle(fontSize: 14, color: mutedInk),
      bodySmall: TextStyle(fontSize: 12, color: mutedInk),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 360),
      showDuration: Duration(seconds: 2),
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE2E8F0),
      thickness: 1,
    ),
  );
}
