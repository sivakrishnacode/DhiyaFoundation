import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// The same colours as the web app (apps/web/app/globals.css).
abstract final class AppColors {
  static const canvas = Color(0xFFF3F5F9);
  static const line = Color(0xFFDCE2EC);
  static const ink = Color(0xFF121C2E);
  static const muted = Color(0xFF55617A);
  static const brand = Color(0xFF164FA4);
  static const brandDeep = Color(0xFF0D2F66);
  static const brandSoft = Color(0xFFE6EEF9);
  static const credit = Color(0xFF0F7A4D);
  static const creditSoft = Color(0xFFE3F4EB);
  static const debit = Color(0xFFB93A26);
  static const debitSoft = Color(0xFFFBEAE6);
  static const warn = Color(0xFF8F5A00);
  static const warnSoft = Color(0xFFFCF1DA);

  static Color balance(num value) => value > 0
      ? debit
      : value < 0
      ? credit
      : muted;
}

const tabularFigures = [FontFeature.tabularFigures()];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    primary: AppColors.brand,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    error: AppColors.debit,
    outlineVariant: AppColors.line,
  );
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const button = TextStyle(fontFamily: 'Figtree', fontSize: 15, fontWeight: FontWeight.w600);
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: AppColors.canvas,
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.canvas,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Figtree', fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(AppColors.line),
      enabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.brand, 2),
      errorBorder: border(AppColors.debit),
      focusedErrorBorder: border(AppColors.debit, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: shape, textStyle: button),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: shape,
        textStyle: button,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: button)),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.brand,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      showCheckmark: false,
      // Chips resolve a state colour inside a plain style, not a state text style.
      labelStyle: TextStyle(
        fontFamily: 'Figtree',
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.muted,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.brand,
      foregroundColor: Colors.white,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.brandSoft,
      // Small enough for five names side by side.
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontFamily: 'Figtree', fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.ink)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.brand,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.brand,
      dividerColor: AppColors.line,
      labelStyle: button,
      unselectedLabelStyle: button,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: AppColors.brandDeep),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
