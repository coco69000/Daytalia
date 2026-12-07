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
  final Color lightScaffoldBg;
  final Color darkScaffoldBg;
  final Color darkCardBg;
  final bool isPremium;

  const AppColorThemeOption({
    required this.key,
    required this.label,
    required this.lightPrimary,
    required this.darkPrimary,
    required this.lightScaffoldBg,
    required this.darkScaffoldBg,
    required this.darkCardBg,
    this.isPremium = false,
  });
}

class AppTheme {
  static const Color primarySeed = Color(0xFF2563EB); // Bleu royal Daytalia

  static const List<AppColorThemeOption> colorOptions = [
    AppColorThemeOption(
      key: 'bleu',
      label: 'Bleu',
      lightPrimary: Color(0xFF2563EB),
      darkPrimary: Color(0xFF3B82F6),
      lightScaffoldBg: Color(0xFFF8FAFC),
      darkScaffoldBg: Color(0xFF0F172A),
      darkCardBg: Color(0xFF1E293B),
      isPremium: false,
    ),
    AppColorThemeOption(
      key: 'violet',
      label: 'Violet',
      lightPrimary: Color(0xFF7C3AED),
      darkPrimary: Color(0xFF8B5CF6),
      lightScaffoldBg: Color(0xFFFAF8FF),
      darkScaffoldBg: Color(0xFF130F26),
      darkCardBg: Color(0xFF201A3B),
      isPremium: false,
    ),
    AppColorThemeOption(
      key: 'emeraude',
      label: 'Émeraude',
      lightPrimary: Color(0xFF059669),
      darkPrimary: Color(0xFF10B981),
      lightScaffoldBg: Color(0xFFF4FBF8),
      darkScaffoldBg: Color(0xFF0B1F1A),
      darkCardBg: Color(0xFF132E27),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'rose',
      label: 'Rose',
      lightPrimary: Color(0xFFE11D48),
      darkPrimary: Color(0xFFF43F5E),
      lightScaffoldBg: Color(0xFFFFF7F9),
      darkScaffoldBg: Color(0xFF220E16),
      darkCardBg: Color(0xFF331823),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'turquoise',
      label: 'Turquoise',
      lightPrimary: Color(0xFF0D9488),
      darkPrimary: Color(0xFF14B8A6),
      lightScaffoldBg: Color(0xFFF3FBFA),
      darkScaffoldBg: Color(0xFF0B1F20),
      darkCardBg: Color(0xFF132F30),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'indigo',
      label: 'Indigo',
      lightPrimary: Color(0xFF4F46E5),
      darkPrimary: Color(0xFF6366F1),
      lightScaffoldBg: Color(0xFFF7F8FF),
      darkScaffoldBg: Color(0xFF101228),
      darkCardBg: Color(0xFF1B1E3D),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'ambre',
      label: 'Ambre',
      lightPrimary: Color(0xFFD97706),
      darkPrimary: Color(0xFFF59E0B),
      lightScaffoldBg: Color(0xFFFFFBF3),
      darkScaffoldBg: Color(0xFF1F160B),
      darkCardBg: Color(0xFF2E2212),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'corail',
      label: 'Corail',
      lightPrimary: Color(0xFFEA580C),
      darkPrimary: Color(0xFFF97316),
      lightScaffoldBg: Color(0xFFFFF8F5),
      darkScaffoldBg: Color(0xFF22130C),
      darkCardBg: Color(0xFF331E14),
      isPremium: true,
    ),
    AppColorThemeOption(
      key: 'bordeaux',
      label: 'Bordeaux',
      lightPrimary: Color(0xFFB91C1C),
      darkPrimary: Color(0xFFDC2626),
      lightScaffoldBg: Color(0xFFFFF7F7),
      darkScaffoldBg: Color(0xFF220E0E),
      darkCardBg: Color(0xFF331717),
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
      scaffoldBackgroundColor: option.lightScaffoldBg,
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
      surface: option.darkCardBg,
      onSurface: const Color(0xFFF8FAFC),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: option.darkScaffoldBg,
      cardTheme: CardThemeData(
        color: option.darkCardBg,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: option.darkScaffoldBg,
        foregroundColor: Colors.white,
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
