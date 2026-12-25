import 'package:flutter/material.dart';

/// Paleta y tema visual global del consultorio odontológico (Claro y Oscuro).
///
/// Usa los métodos auxiliares `*Of(context)` para que cualquier pantalla o
/// tarjeta mantenga excelente contraste tanto en modo claro como en modo oscuro.
class AppTheme {
  // Paleta Clara (alto contraste)
  static const Color primaryTeal = Color(0xFF0D7C7B);
  static const Color primaryTealDark = Color(0xFF095958);
  static const Color primaryTealSoft = Color(0xFFE6F4F3);
  static const Color surfaceBackground = Color(0xFFF6F9FA);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFCBD5E1);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color warningAmber = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningText = Color(0xFF78350F);

  // Paleta Oscura (alto contraste)
  static const Color darkSurfaceBackground = Color(0xFF0B1215);
  static const Color darkCardSurface = Color(0xFF131E22);
  static const Color darkInputFill = Color(0xFF18262B);
  static const Color darkCardBorder = Color(0xFF263840);
  static const Color darkPrimaryTeal = Color(0xFF2DD4BF);
  static const Color darkPrimaryTealButton = Color(0xFF0F766E);
  static const Color darkPrimaryTealSoft = Color(0xFF123236);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkWarningBg = Color(0xFF3B2809);
  static const Color darkWarningText = Color(0xFFFDE68A);

  // Colores de marca / estado compartidos
  static const Color whatsAppGreen = Color(0xFF25D366);
  static const Color whatsAppDark = Color(0xFF128C7E);
  static const Color dangerRed = Color(0xFFDC2626);

  // Helpers dinámicos sensibles al tema actual
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurfaceBackground : surfaceBackground;

  static Color cardOf(BuildContext context) =>
      isDark(context) ? darkCardSurface : cardSurface;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkCardBorder : cardBorder;

  static Color tealOf(BuildContext context) =>
      isDark(context) ? darkPrimaryTeal : primaryTeal;

  static Color tealStrongOf(BuildContext context) =>
      isDark(context) ? darkPrimaryTeal : primaryTealDark;

  static Color tealSoftOf(BuildContext context) =>
      isDark(context) ? darkPrimaryTealSoft : primaryTealSoft;

  static Color warningBgOf(BuildContext context) =>
      isDark(context) ? darkWarningBg : warningBg;

  static Color warningTextOf(BuildContext context) =>
      isDark(context) ? darkWarningText : warningText;

  static Color whatsAppBubbleBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F3A2B) : const Color(0xFFDCF8C6);

  static Color whatsAppBannerBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0D2B24) : const Color(0xFFECFDF5);

  static Color whatsAppBannerTitleOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFA7F3D0) : const Color(0xFF064E3B);

  static Color whatsAppBannerSubtitleOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF6EE7B7) : const Color(0xFF065F46);

  static Color successBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F3424) : const Color(0xFFDCFCE7);

  static Color successTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF86EFAC) : const Color(0xFF15803D);

  static Color errorBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF3E1818) : const Color(0xFFFEE2E2);

  static Color errorTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);

  static Color infoBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0E2F44) : const Color(0xFFE0F2FE);

  static Color infoTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryTeal,
      brightness: Brightness.light,
      primary: primaryTeal,
      onPrimary: Colors.white,
      surface: cardSurface,
      onSurface: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBackground,
      dividerTheme: const DividerThemeData(color: cardBorder),
      appBarTheme: const AppBarTheme(
        backgroundColor: cardSurface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: cardBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryTeal, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: dangerRed),
        ),
        labelStyle: const TextStyle(color: textSecondary),
        hintStyle: const TextStyle(color: Color(0xFF64748B)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryTealDark,
          side: const BorderSide(color: primaryTeal),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardSurface,
        indicatorColor: primaryTealSoft,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: primaryTealDark,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            );
          }
          return const TextStyle(
            color: textSecondary,
            fontWeight: FontWeight.w500,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryTealDark);
          }
          return const IconThemeData(color: textSecondary);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardSurface,
        disabledColor: const Color(0xFFF1F5F9),
        selectedColor: primaryTealSoft,
        checkmarkColor: primaryTealDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: primaryTeal, width: 1.2);
          }
          return const BorderSide(color: cardBorder);
        }),
        labelStyle: const TextStyle(
          fontSize: 13,
          color: textPrimary,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          color: primaryTealDark,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryTeal,
      brightness: Brightness.dark,
      primary: darkPrimaryTeal,
      onPrimary: const Color(0xFF042F2E),
      surface: darkCardSurface,
      onSurface: darkTextPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkSurfaceBackground,
      dividerTheme: const DividerThemeData(color: darkCardBorder),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCardSurface,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: darkTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkCardBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkInputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkCardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkCardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkPrimaryTeal, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFF87171)),
        ),
        labelStyle: const TextStyle(color: darkTextSecondary),
        hintStyle: const TextStyle(color: Color(0xFF64748B)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkPrimaryTealButton,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkPrimaryTeal,
          side: const BorderSide(color: darkPrimaryTeal),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkCardSurface,
        indicatorColor: darkPrimaryTealSoft,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: darkPrimaryTeal,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            );
          }
          return const TextStyle(
            color: darkTextSecondary,
            fontWeight: FontWeight.w500,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: darkPrimaryTeal);
          }
          return const IconThemeData(color: darkTextSecondary);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkCardSurface,
        disabledColor: const Color(0xFF1E293B),
        selectedColor: darkPrimaryTealSoft,
        checkmarkColor: darkPrimaryTeal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: darkPrimaryTeal, width: 1.2);
          }
          return const BorderSide(color: darkCardBorder);
        }),
        labelStyle: const TextStyle(
          fontSize: 13,
          color: darkTextPrimary,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          color: Color(0xFFCCFBF1),
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}

/// Formatea un monto en dólares de forma limpia (`$35` o `$35.50`).
String formatUsd(double amount) {
  final isWhole = amount == amount.roundToDouble();
  return isWhole
      ? '\$${amount.toStringAsFixed(0)}'
      : '\$${amount.toStringAsFixed(2)}';
}
