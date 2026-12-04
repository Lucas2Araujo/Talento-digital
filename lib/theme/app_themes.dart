import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeId {
  explorador('Explorador', Icons.explore_rounded),
  oceano('Oceano', Icons.water_drop_rounded),
  berry('Berry', Icons.favorite_rounded),
  escuro('Escuro', Icons.dark_mode_rounded);

  final String label;
  final IconData icon;
  const AppThemeId(this.label, this.icon);
}

class ThemeController extends ValueNotifier<AppThemeId> {
  static const String _prefsKey = 'app_theme_id';

  ThemeController._(super.initial);

  static final ThemeController instance = ThemeController._(AppThemeId.explorador);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) {
        final match = AppThemeId.values.where((t) => t.name == saved).firstOrNull;
        if (match != null) {
          value = match;
        }
      }
    } catch (_) {
      // Fallback silencioso para o tema padrão
    }
  }

  Future<void> setTheme(AppThemeId themeId) async {
    if (value == themeId) return;
    value = themeId;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, themeId.name);
    } catch (_) {}
  }
}

class AppThemes {
  static const Map<String, Color> crachaColors = {
    'azul': Color(0xFF2563EB),
    'rosa': Color(0xFFDB2777),
    'verde': Color(0xFF10B981),
    'roxo': Color(0xFF7C3AED),
    'laranja': Color(0xFFF97316),
    'amarelo': Color(0xFFF59E0B),
  };

  static Color? resolveCrachaColor(String? key) {
    if (key == null) return null;
    return crachaColors[key];
  }

  static ThemeData getTheme(AppThemeId id) {
    switch (id) {
      case AppThemeId.explorador:
        return _buildCleanTheme(
          brightness: Brightness.light,
          primary: const Color(0xFF2A9D8F),
          secondary: const Color(0xFF264653),
          surface: Colors.white,
          scaffoldBg: const Color(0xFFF8F9FA),
          borderColor: const Color(0xFFE2E8F0),
        );
      case AppThemeId.oceano:
        return _buildCleanTheme(
          brightness: Brightness.light,
          primary: const Color(0xFF2563EB),
          secondary: const Color(0xFF0EA5E9),
          surface: Colors.white,
          scaffoldBg: const Color(0xFFF4F7FB),
          borderColor: const Color(0xFFDBEAFE),
        );
      case AppThemeId.berry:
        return _buildCleanTheme(
          brightness: Brightness.light,
          primary: const Color(0xFFDB2777),
          secondary: const Color(0xFF7C3AED),
          surface: Colors.white,
          scaffoldBg: const Color(0xFFFDF8F9),
          borderColor: const Color(0xFFFCE7F3),
        );
      case AppThemeId.escuro:
        return _buildCleanTheme(
          brightness: Brightness.dark,
          primary: const Color(0xFF10B981),
          secondary: const Color(0xFFF59E0B),
          surface: const Color(0xFF1E2228),
          scaffoldBg: const Color(0xFF121417),
          borderColor: const Color(0xFF2D333B),
        );
    }
  }

  static ThemeData _buildCleanTheme({
    required Brightness brightness,
    required Color primary,
    required Color secondary,
    required Color surface,
    required Color scaffoldBg,
    required Color borderColor,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: secondary,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: surface,
        foregroundColor: isDark ? Colors.white : const Color(0xFF1E293B),
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: borderColor, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF16191D) : const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),
    );
  }
}
