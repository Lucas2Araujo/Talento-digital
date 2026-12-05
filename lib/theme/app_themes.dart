import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Paleta de cores de destaque neutras e profissionais para a Área de Gestão.
/// Possui variantes otimizadas para contraste WCAG AA tanto no modo claro quanto no escuro.
enum AppAccentColor {
  teal('Verde-Água', Color(0xFF0F766E), Color(0xFF2DD4BF)),
  azul('Azul', Color(0xFF1D4ED8), Color(0xFF60A5FA)),
  esmeralda('Esmeralda', Color(0xFF047857), Color(0xFF34D399)),
  indigo('Índigo', Color(0xFF4338CA), Color(0xFF818CF8)),
  ardosia('Ardósia', Color(0xFF334155), Color(0xFF94A3B8));

  final String label;
  final Color color;
  final Color darkColor;
  const AppAccentColor(this.label, this.color, this.darkColor);

  Color resolve(bool isDark) => isDark ? darkColor : color;
}

class AppThemeConfig {
  final bool isDark;
  final AppAccentColor accent;

  const AppThemeConfig({
    required this.isDark,
    required this.accent,
  });

  AppThemeConfig copyWith({bool? isDark, AppAccentColor? accent}) {
    return AppThemeConfig(
      isDark: isDark ?? this.isDark,
      accent: accent ?? this.accent,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppThemeConfig &&
          other.isDark == isDark &&
          other.accent == accent;

  @override
  int get hashCode => Object.hash(isDark, accent);
}

class ThemeController extends ValueNotifier<AppThemeConfig> {
  static const String _prefsDarkKey = 'app_theme_is_dark';
  static const String _prefsAccentKey = 'app_theme_accent';

  ThemeController._(super.initial);

  static final ThemeController instance = ThemeController._(
    const AppThemeConfig(isDark: false, accent: AppAccentColor.teal),
  );

  bool get isDark => value.isDark;
  AppAccentColor get accent => value.accent;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDark = prefs.getBool(_prefsDarkKey);
      final savedAccent = prefs.getString(_prefsAccentKey);

      final accentMatch = savedAccent != null
          ? AppAccentColor.values.where((a) => a.name == savedAccent).firstOrNull
          : null;

      value = AppThemeConfig(
        isDark: savedDark ?? false,
        accent: accentMatch ?? AppAccentColor.teal,
      );
    } catch (_) {
      // Fallback silencioso para o tema claro padrão
    }
  }

  Future<void> setDarkMode(bool dark) async {
    if (value.isDark == dark) return;
    value = value.copyWith(isDark: dark);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsDarkKey, dark);
    } catch (_) {}
  }

  Future<void> toggleDarkMode() => setDarkMode(!value.isDark);

  Future<void> setAccent(AppAccentColor accent) async {
    if (value.accent == accent) return;
    value = value.copyWith(accent: accent);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsAccentKey, accent.name);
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

  static ThemeData buildTheme(AppThemeConfig config) {
    final isDark = config.isDark;
    final primary = config.accent.resolve(isDark);
    final onPrimary = isDark ? const Color(0xFF0F172A) : Colors.white;
    final brightness = isDark ? Brightness.dark : Brightness.light;

    final scaffoldBg = isDark ? const Color(0xFF0F1216) : const Color(0xFFF6F8FA);
    final surface = isDark ? const Color(0xFF181C22) : Colors.white;
    final surfaceContainer = isDark ? const Color(0xFF222832) : const Color(0xFFF1F5F9);
    final borderColor = isDark ? const Color(0xFF333C4A) : const Color(0xFFD5DCE4);
    final onSurface = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final onSurfaceVariant = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    final baseScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
    );

    final colorScheme = baseScheme.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      surfaceContainerHighest: surfaceContainer,
      outline: borderColor,
      outlineVariant: borderColor,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      dividerColor: borderColor,
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: surface,
        foregroundColor: onSurface,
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
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: onSurface,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
          foregroundColor: onSurface,
          side: BorderSide(color: borderColor, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceContainer,
        selectedColor: primary.withValues(alpha: isDark ? 0.28 : 0.14),
        side: BorderSide(color: borderColor, width: 1),
        labelStyle: TextStyle(color: onSurface, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(
          color: isDark ? Colors.white : primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainer,
        hintStyle: TextStyle(color: onSurfaceVariant),
        labelStyle: TextStyle(color: onSurfaceVariant),
        prefixIconColor: onSurfaceVariant,
        suffixIconColor: onSurfaceVariant,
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
