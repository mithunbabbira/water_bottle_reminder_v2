import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class HydrateColors {
  static const primary = Color(0xFF0EA5E9);
  static const primaryDark = Color(0xFF0284C7);
  static const secondary = Color(0xFF006C49);
  static const accent = Color(0xFF38BDF8);
  static const surface = Color(0xFFFFFFFF);
  static const background = Color(0xFFF8FAFC);
  static const muted = Color(0xFFF1F5F9);
  static const text = Color(0xFF0F172A);
  static const textMuted = Color(0xFF475569);
  static const textFaint = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
  static const error = Color(0xFFEF4444);
  static const success = Color(0xFF10B981);
}

ThemeData hydrateTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: HydrateColors.background,
    colorScheme: const ColorScheme.light(
      primary: HydrateColors.primary,
      onPrimary: Colors.white,
      secondary: HydrateColors.secondary,
      onSecondary: Colors.white,
      surface: HydrateColors.surface,
      onSurface: HydrateColors.text,
      error: HydrateColors.error,
      outline: HydrateColors.border,
    ),
    dividerColor: HydrateColors.border,
    splashColor: HydrateColors.accent.withValues(alpha: 0.12),
  );
  final text = GoogleFonts.interTextTheme(base.textTheme).copyWith(
    headlineLarge: GoogleFonts.plusJakartaSans(
      textStyle: base.textTheme.headlineLarge,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: HydrateColors.text,
    ),
    headlineMedium: GoogleFonts.plusJakartaSans(
      textStyle: base.textTheme.headlineMedium,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: HydrateColors.text,
    ),
    titleLarge: GoogleFonts.plusJakartaSans(
      textStyle: base.textTheme.titleLarge,
      fontWeight: FontWeight.w700,
      color: HydrateColors.text,
    ),
    titleMedium: GoogleFonts.plusJakartaSans(
      textStyle: base.textTheme.titleMedium,
      fontWeight: FontWeight.w700,
      color: HydrateColors.text,
    ),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: HydrateColors.background,
      foregroundColor: HydrateColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: HydrateColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: HydrateColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: HydrateColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        textStyle: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HydrateColors.text,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: HydrateColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: HydrateColors.surface,
      indicatorColor: HydrateColors.accent.withValues(alpha: 0.2),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return GoogleFonts.inter(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? HydrateColors.primary : HydrateColors.textFaint,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: HydrateColors.muted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: HydrateColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: HydrateColors.border),
      ),
    ),
  );
}
