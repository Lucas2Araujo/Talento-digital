import 'package:flutter/material.dart';
import 'totem_skin.dart';

/// Skin Clean Moderno (estilo Nintendo Switch / Lucide).
/// Fundo chapado neutro, alto contraste, cantos 16-20px, bordas 1.5px.
class ModernTotemSkin implements TotemSkin {
  const ModernTotemSkin();

  @override
  TotemSkinId get id => TotemSkinId.limpo;

  @override
  Color get backgroundColor => const Color(0xFFF4F6F9);

  @override
  Color get cardColor => Colors.white;

  @override
  Color get borderColor => const Color(0xFFD0D7DE);

  @override
  Color get textColor => const Color(0xFF0F172A);

  @override
  Color get mutedTextColor => const Color(0xFF475569);

  @override
  Color get accentColor => const Color(0xFF0D9488);

  @override
  Widget? buildBackdrop(BuildContext context) => null;

  @override
  Widget buildFrame({
    required BuildContext context,
    required Widget child,
    Color? highlightColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  }) {
    final effectiveBorder = highlightColor ?? borderColor;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: effectiveBorder,
          width: highlightColor != null ? 2.5 : 1.5,
        ),
      ),
      child: child,
    );
  }

  @override
  TextStyle labelStyle(BuildContext context) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
        color: mutedTextColor,
      );

  @override
  TextStyle nameStyle(BuildContext context) => TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w900,
        color: textColor,
      );

  @override
  TextStyle balanceStyle(BuildContext context) => TextStyle(
        fontSize: 88,
        fontWeight: FontWeight.w900,
        height: 1.0,
        color: accentColor,
      );
}
