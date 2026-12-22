import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color primary = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFFCCFBF1);
  static const Color sidebarBg = Color(0xFF0F172A);
  static const Color sidebarActive = Color(0xFF1E293B);
  static const Color canvasBg = Color(0xFFF1F5F9);
  static const Color cardBg = Colors.white;
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color codeTagBg = Color(0xFFFEF3C7);
  static const Color codeTagBorder = Color(0xFFF59E0B);
  static const Color codeTagText = Color(0xFF92400E);

  // Semantic status tokens
  static const Color success = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0369A1);
  static const Color infoBg = Color(0xFFE0F2FE);

  static const String _fontFamily = 'Segoe UI';
  static const List<String> _fontFallback = [
    'Segoe UI Variable',
    'Segoe UI',
    'Inter',
    'Roboto',
    'sans-serif',
  ];

  static TextStyle _style({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _fontFamily,
      fontFamilyFallback: _fontFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: _fontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        surface: cardBg,
      ),
      scaffoldBackgroundColor: canvasBg,
    );

    final textTheme = base.textTheme
        .copyWith(
          displaySmall: _style(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: textPrimary,
            letterSpacing: -0.6,
          ),
          headlineMedium: _style(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: textPrimary,
            letterSpacing: -0.4,
          ),
          headlineSmall: _style(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.3,
          ),
          titleLarge: _style(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.2,
          ),
          titleMedium: _style(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textPrimary,
            letterSpacing: -0.15,
          ),
          titleSmall: _style(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: textPrimary,
            letterSpacing: -0.1,
          ),
          bodyLarge: _style(
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
            color: textPrimary,
            height: 1.4,
          ),
          bodyMedium: _style(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: textPrimary,
            height: 1.38,
          ),
          bodySmall: _style(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textSecondary,
            height: 1.35,
          ),
          labelLarge: _style(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.05,
          ),
          labelMedium: _style(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: _style(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textSecondary,
          ),
        )
        .apply(
          fontFamily: _fontFamily,
          fontFamilyFallback: _fontFallback,
        );

    return base.copyWith(
      visualDensity: VisualDensity.compact,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: _style(
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.25,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: _style(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: textSecondary,
        ),
        hintStyle: _style(
          fontSize: 13,
          color: const Color(0xFF94A3B8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          textStyle: _style(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderSubtle),
          textStyle: _style(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: _style(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        contentTextStyle: _style(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}
