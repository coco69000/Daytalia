import 'package:flutter/material.dart';

// Initialiser avec Light comme défaut, mis à jour dans _loadInitialAppBrightness()
final ValueNotifier<Brightness> appBrightnessNotifier =
    ValueNotifier<Brightness>(Brightness.light);

final ValueNotifier<Locale> appLocaleNotifier =
    ValueNotifier<Locale>(const Locale('fr'));

// Couleur principale de l'application ('bleu' par défaut)
final ValueNotifier<String> appColorNotifier =
    ValueNotifier<String>('bleu');

class AppColorThemeOption {
  final String key;
  final String label;
  final Color lightPrimary;
  final Color darkPrimary;
  final bool isPremium;

  const AppColorThemeOption({
    required this.key,
    required this.label,
    required this.lightPrimary,
    required this.darkPrimary,
    this.isPremium = false,
  });
}

class AppTheme {
  static const Color primarySeed = Color(0xFF2563EB); // Bleu royal Daytalia

  // Fonds neutres (Clair / Sombre) conservés quelle que soit la couleur choisie
  static const Color neutralLightScaffoldBg = Color(0xFFF8FAFC);
  static const Color neutralDarkScaffoldBg = Color(0xFF121212);
  static const Color neutralDarkCardBg = Color(0xFF1C1C1E);

  static const List<AppColorThemeOption> colorOptions = [
    AppColorThemeOption(
      key: 'bleu',
      label: 'Bleu',
      lightPrimary: Color(0xFF2563EB),
      darkPrimary: Color(0xFF3B82F6),
      isPremium: false,
    ),
    AppColorThemeOption(
      key: 'violet',
      label: 'Violet',
      lightPrimary: Color(0xFF7C3AED),
      darkPrimary: Color(0xFF8B5CF6),
      isPremium: false,
    ),
    AppColorThemeOption(
      key: 'emeraude',
      label: 'Émeraude',
      lightPrimary: Color(0xFF059669),
      darkPrimary: Color(0xFF10B981),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'rose',
      label: 'Rose',
      lightPrimary: Color(0xFFE11D48),
      darkPrimary: Color(0xFFF43F5E),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'turquoise',
      label: 'Turquoise',
      lightPrimary: Color(0xFF0D9488),
      darkPrimary: Color(0xFF14B8A6),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'indigo',
      label: 'Indigo',
      lightPrimary: Color(0xFF4F46E5),
      darkPrimary: Color(0xFF6366F1),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'ambre',
      label: 'Ambre',
      lightPrimary: Color(0xFFD97706),
      darkPrimary: Color(0xFFF59E0B),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'corail',
      label: 'Corail',
      lightPrimary: Color(0xFFEA580C),
      darkPrimary: Color(0xFFF97316),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'bordeaux',
      label: 'Bordeaux',
      lightPrimary: Color(0xFFB91C1C),
      darkPrimary: Color(0xFFDC2626),
      isPremium: true,
    ),
  ];

  static AppColorThemeOption optionFor(String key) {
    return colorOptions.firstWhere(
      (opt) => opt.key == key,
      orElse: () => colorOptions.first,
    );
  }

  static ThemeData buildLightTheme(String colorKey) {
    final option = optionFor(colorKey);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: option.lightPrimary,
      brightness: Brightness.light,
      primary: option.lightPrimary,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: const Color(0xFF1E293B),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: neutralLightScaffoldBg,
      cardTheme: const CardThemeData(
        color: Colors.white,
        elevation: 2,
        shadowColor: Color(0x14000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF0F172A),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: option.lightPrimary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: option.lightPrimary,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: option.lightPrimary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return option.lightPrimary;
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return option.lightPrimary.withValues(alpha: 0.35);
          }
          return null;
        }),
      ),
    );
  }

  static ThemeData buildDarkTheme(String colorKey) {
    final option = optionFor(colorKey);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: option.darkPrimary,
      brightness: Brightness.dark,
      primary: option.darkPrimary,
      onPrimary: Colors.white,
      surface: neutralDarkCardBg,
      onSurface: const Color(0xFFF8FAFC),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: neutralDarkScaffoldBg,
      cardTheme: const CardThemeData(
        color: neutralDarkCardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: neutralDarkScaffoldBg,
        foregroundColor: Colors.white,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF141416),
        modalBackgroundColor: Color(0xFF141416),
        surfaceTintColor: Colors.transparent,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF18181B),
        selectedItemColor: option.darkPrimary,
        unselectedItemColor: const Color(0xFF9CA3AF),
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: option.darkPrimary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: option.darkPrimary,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: option.darkPrimary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return option.darkPrimary;
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return option.darkPrimary.withValues(alpha: 0.35);
          }
          return null;
        }),
      ),
    );
  }

  static ThemeData get lightTheme => buildLightTheme(appColorNotifier.value);
  static ThemeData get darkTheme => buildDarkTheme(appColorNotifier.value);
}
