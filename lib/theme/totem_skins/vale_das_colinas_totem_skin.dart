import 'package:flutter/material.dart';
import 'totem_skin.dart';

/// Skin Vale das Colinas: cenário aberto e iluminado de colinas/campos/céu,
/// desenhado em CustomPainter estático (shouldRepaint = false, zero blurs pesados).
class ValeDasColinasTotemSkin implements TotemSkin {
  const ValeDasColinasTotemSkin();

  @override
  TotemSkinId get id => TotemSkinId.valeDasColinas;

  @override
  Color get backgroundColor => const Color(0xFFE0F2FE); // Céu aberto claro

  @override
  Color get cardColor => const Color(0xFFFFFFFF);

  @override
  Color get borderColor => const Color(0xFF38BDF8);

  @override
  Color get textColor => const Color(0xFF0F172A);

  @override
  Color get mutedTextColor => const Color(0xFF334155);

  @override
  Color get accentColor => const Color(0xFF16A34A); // Verde campo vibrante

  @override
  Widget? buildBackdrop(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(
        painter: _ValeDasColinasPainter(),
        size: Size.infinite,
      ),
    );
  }

  @override
  Widget buildFrame({
    required BuildContext context,
    required Widget child,
    Color? highlightColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  }) {
    final effectiveBorder = highlightColor ?? accentColor;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: effectiveBorder,
          width: highlightColor != null ? 2.5 : 2.0,
        ),
      ),
      child: child,
    );
  }

  @override
  TextStyle labelStyle(BuildContext context) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
        color: accentColor,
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

class _ValeDasColinasPainter extends CustomPainter {
  const _ValeDasColinasPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Céu em gradiente suave de dia claro
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFBAE6FD),
          Color(0xFFE0F2FE),
          Color(0xFFF0FDF4),
        ],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // 2. Sol suave no canto superior esquerdo
    final sunCenter = Offset(w * 0.14, h * 0.16);
    canvas.drawCircle(
      sunCenter,
      54,
      Paint()..color = const Color(0xFFFEF08A).withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      sunCenter,
      32,
      Paint()..color = const Color(0xFFFDE047),
    );

    // 3. Nuvens minimalistas estáticas
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.8);
    _drawCloud(canvas, Offset(w * 0.72, h * 0.14), 1.0, cloudPaint);
    _drawCloud(canvas, Offset(w * 0.34, h * 0.22), 0.75, cloudPaint);

    // 4. Colina de fundo (verde-claro)
    final backHill = Path()
      ..moveTo(0, h * 0.74)
      ..quadraticBezierTo(w * 0.28, h * 0.60, w * 0.58, h * 0.72)
      ..quadraticBezierTo(w * 0.82, h * 0.80, w, h * 0.68)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = const Color(0xFF86EFAC));

    // 5. Colina intermediária (verde médio)
    final midHill = Path()
      ..moveTo(0, h * 0.82)
      ..quadraticBezierTo(w * 0.22, h * 0.72, w * 0.48, h * 0.80)
      ..quadraticBezierTo(w * 0.78, h * 0.90, w, h * 0.76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(midHill, Paint()..color = const Color(0xFF4ADE80));

    // 6. Colina frontal (verde campo)
    final frontHill = Path()
      ..moveTo(0, h * 0.88)
      ..quadraticBezierTo(w * 0.35, h * 0.81, w * 0.68, h * 0.90)
      ..quadraticBezierTo(w * 0.86, h * 0.94, w, h * 0.86)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = const Color(0xFF22C55E));
  }

  void _drawCloud(Canvas canvas, Offset center, double scale, Paint paint) {
    canvas.drawCircle(center, 18 * scale, paint);
    canvas.drawCircle(center + Offset(-16 * scale, 4 * scale), 13 * scale, paint);
    canvas.drawCircle(center + Offset(18 * scale, 4 * scale), 14 * scale, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center + Offset(1 * scale, 9 * scale),
          width: 48 * scale,
          height: 16 * scale,
        ),
        Radius.circular(8 * scale),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
