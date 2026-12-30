import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF375DD1),
    brightness: brightness,
    surface: dark ? const Color(0xFF1E2637) : const Color(0xFFFFFFFF),
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? const Color(0xFF111827)
        : const Color(0xFFF0F3F8),
    textTheme: Typography.material2021(platform: defaultTargetPlatform).black
        .apply(
          bodyColor: dark ? const Color(0xFFF4F6FC) : const Color(0xFF192439),
          displayColor: dark
              ? const Color(0xFFF4F6FC)
              : const Color(0xFF192439),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF111827) : const Color(0xFFF0F3F8),
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: dark ? Colors.white : const Color(0xFF192439),
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: dark ? const Color(0xFF3C4960) : const Color(0xFFD9E0EB),
          width: 1.5,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF375DD1),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        elevation: 3,
        shadowColor: const Color(0xFF203C9D),
        shape: rounded,
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        backgroundColor: scheme.surface,
        disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
        minimumSize: const Size(0, 50),
        shape: rounded,
        side: BorderSide(color: scheme.outline, width: 1.2),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: scheme.onPrimary,
        backgroundColor: scheme.primary,
        disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
        minimumSize: const Size(0, 50),
        shape: rounded,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark
            ? const Color(0xFFC4D2FF)
            : const Color(0xFF2A4CA8),
        disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: scheme.surface,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: scheme.outline),
      labelStyle: TextStyle(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: TextStyle(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.w700,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      borderRadius: BorderRadius.circular(14),
      linearMinHeight: 10,
    ),
  );
}

ThemeData get appTheme => _theme(Brightness.light);
ThemeData get darkAppTheme => _theme(Brightness.dark);
