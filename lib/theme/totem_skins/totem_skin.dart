import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'modern_totem_skin.dart';
import 'vale_das_colinas_totem_skin.dart';

enum TotemSkinId {
  limpo('Tema Limpo', Icons.auto_awesome_rounded),
  valeDasColinas('Vale das Colinas', Icons.landscape_rounded),
  aleatorio('Aleatório', Icons.shuffle_rounded);

  final String label;
  final IconData icon;
  const TotemSkinId(this.label, this.icon);
}

/// Abstração extensível para skins do Modo Totem.
/// Nunca afeta o painel sóbrio do Professor/Caixa.
abstract class TotemSkin {
  TotemSkinId get id;
  Color get backgroundColor;
  Color get cardColor;
  Color get borderColor;
  Color get textColor;
  Color get mutedTextColor;
  Color get accentColor;

  /// Cenário de fundo opcional (estático e leve para hardware modesto).
  Widget? buildBackdrop(BuildContext context) => null;

  Widget buildFrame({
    required BuildContext context,
    required Widget child,
    Color? highlightColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  });

  TextStyle labelStyle(BuildContext context);
  TextStyle nameStyle(BuildContext context);
  TextStyle balanceStyle(BuildContext context);

  static final _random = Random();

  static TotemSkin fromId(TotemSkinId id) {
    switch (id) {
      case TotemSkinId.limpo:
        return const ModernTotemSkin();
      case TotemSkinId.valeDasColinas:
        return const ValeDasColinasTotemSkin();
      case TotemSkinId.aleatorio:
        return _random.nextBool()
            ? const ValeDasColinasTotemSkin()
            : const ModernTotemSkin();
    }
  }
}

class TotemSkinController extends ValueNotifier<TotemSkinId> {
  static const String _prefsKey = 'totem_skin_id';
  static final TotemSkinController instance =
      TotemSkinController._(TotemSkinId.limpo);

  TotemSkinController._(super.initial);

  TotemSkin resolveSkin() => TotemSkin.fromId(value);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) {
        final match = TotemSkinId.values.where((s) => s.name == saved).firstOrNull;
        if (match != null) {
          value = match;
        }
      }
    } catch (_) {}
  }

  Future<void> setSkin(TotemSkinId skinId) async {
    if (value == skinId) return;
    value = skinId;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, skinId.name);
    } catch (_) {}
  }
}
