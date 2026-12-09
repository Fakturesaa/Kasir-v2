import 'package:flutter/material.dart';

class AppTheme {
  static const primary = Color(0xFF667085);
  static const primaryDark = Color(0xFF344054);
  static const accent = Color(0xFF667085);
  static const canvas = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE4E7EC);
  static const ink = Color(0xFF17251C);
  static const muted = Color(0xFF667085);
  static const softGreen = Color(0xFFF2F4F7);
  static const softGold = Color(0xFFFFF4E1);

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: softGreen,
      onPrimaryContainer: primaryDark,
      secondary: accent,
      onSecondary: ink,
      secondaryContainer: softGold,
      onSecondaryContainer: Color(0xFF65420C),
      surface: surface,
      onSurface: ink,
      surfaceContainerLowest: surface,
      surfaceContainerLow: Color(0xFFFAFBF9),
      surfaceContainer: Color(0xFFF0F3EF),
      error: Color(0xFFB3261E),
      onError: Colors.white,
      outline: Color(0xFF87948B),
      outlineVariant: border,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      dividerColor: border,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.8,
          height: 1.1,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.6,
          height: 1.15,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.4,
          height: 1.2,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.25,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        bodyLarge: TextStyle(fontSize: 15, color: ink, height: 1.45),
        bodyMedium: TextStyle(fontSize: 14, color: ink, height: 1.4),
        bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.35),
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      cardTheme: const CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: border),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        minLeadingWidth: 36,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: muted,
        textColor: ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFFFAFBF9),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFB3261E)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFB3261E), width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryDark,
          minimumSize: const Size(44, 44),
          side: const BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryDark,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary,
        secondarySelectedColor: primary,
        disabledColor: const Color(0xFFE9EDE9),
        labelStyle: const TextStyle(color: ink, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        showCheckmark: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: primaryDark,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 68,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        shape: Border(bottom: BorderSide(color: border)),
      ),
    );
  }

  static ThemeData dark() {
    const canvasDark = Color(0xFF101713);
    const surfaceDark = Color(0xFF19221C);
    const surfaceRaised = Color(0xFF222D26);
    const darkBorder = Color(0xFF344239);
    const lightInk = Color(0xFFE7EEE9);
    const mutedInk = Color(0xFFA5B3AA);
    const primaryBright = Color(0xFF77C99C);
    const softGreenDark = Color(0xFF254434);
    const softGoldDark = Color(0xFF49391E);
    const scheme = ColorScheme.dark(
      primary: primaryBright,
      onPrimary: Color(0xFF102016),
      primaryContainer: softGreenDark,
      onPrimaryContainer: Color(0xFFD9F4E2),
      secondary: Color(0xFFF2B858),
      onSecondary: Color(0xFF2B1D05),
      secondaryContainer: softGoldDark,
      onSecondaryContainer: Color(0xFFFFE3B0),
      surface: surfaceDark,
      onSurface: lightInk,
      surfaceContainerLowest: Color(0xFF151D17),
      surfaceContainerLow: Color(0xFF1D2821),
      surfaceContainer: surfaceRaised,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      outline: Color(0xFF819087),
      outlineVariant: darkBorder,
    );
    final base = light();
    return base.copyWith(
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvasDark,
      canvasColor: canvasDark,
      dividerColor: darkBorder,
      textTheme: base.textTheme.apply(
        bodyColor: lightInk,
        displayColor: lightInk,
      ),
      cardTheme: base.cardTheme.copyWith(
        color: surfaceDark,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: darkBorder),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: mutedInk,
        textColor: lightInk,
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: const Color(0xFF202A24),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBright,
          foregroundColor: const Color(0xFF102016),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryBright,
          minimumSize: const Size(44, 44),
          side: const BorderSide(color: darkBorder),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryBright,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surfaceRaised,
        selectedColor: primaryBright,
        secondarySelectedColor: primaryBright,
        disabledColor: const Color(0xFF2B352E),
        labelStyle: const TextStyle(
          color: lightInk,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Color(0xFF102016),
          fontWeight: FontWeight.w700,
        ),
        side: const BorderSide(color: darkBorder),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: surfaceDark,
        titleTextStyle: const TextStyle(
          color: lightInk,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        backgroundColor: surfaceRaised,
        contentTextStyle: const TextStyle(color: lightInk),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: surfaceDark,
        foregroundColor: lightInk,
        titleTextStyle: const TextStyle(
          color: lightInk,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        shape: const Border(bottom: BorderSide(color: darkBorder)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: mutedInk,
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}
