import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/totem_skins/totem_animation.dart';

/// Widget modular e reutilizável para exibir o saldo de Talentos com
/// 5 variações cartunescas leves (60fps em hardware modesto, CustomPainter puro).
///
/// Regra do delta (`saldoAtual - saldoAnterior`):
/// - `delta > 0`: exibe selo animado `+$delta T` e partículas leves de moedas/estrelas.
/// - `delta <= 0`: mantém a mesma tensão, contagem e squash & stretch final,
///   sem o selo `+$delta T` nem partículas extras.
class SaldoAnimadoWidget extends StatefulWidget {
  final int saldoAtual;
  final int? saldoAnterior;
  final SaldoAnimacaoVariant? variante;
  final Color accentColor;
  final TextStyle balanceStyle;
  final TextStyle? labelStyle;
  final Duration duration;
  final VoidCallback? onClimax;

  const SaldoAnimadoWidget({
    super.key,
    required this.saldoAtual,
    this.saldoAnterior,
    this.variante,
    required this.accentColor,
    required this.balanceStyle,
    this.labelStyle,
    this.duration = const Duration(milliseconds: 1400),
    this.onClimax,
  });

  @override
  State<SaldoAnimadoWidget> createState() => _SaldoAnimadoWidgetState();
}

class _SaldoAnimadoWidgetState extends State<SaldoAnimadoWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final SaldoAnimacaoVariant _variant;
  bool _climaxFired = false;

  // Ponto normalizado (0..1) em que ocorre o clímax de cada variação
  double get _climaxThreshold {
    switch (_variant) {
      case SaldoAnimacaoVariant.cofreTremulo:
        return 0.64;
      case SaldoAnimacaoVariant.gangorraAbsurda:
        return 0.62;
      case SaldoAnimacaoVariant.lupaDetetive:
        return 0.62;
      case SaldoAnimacaoVariant.estilingueCartunesco:
        return 0.48;
      case SaldoAnimacaoVariant.marteladaComica:
        return 0.48;
    }
  }

  int get _delta => widget.saldoAnterior != null
      ? (widget.saldoAtual - widget.saldoAnterior!)
      : 0;

  bool get _temGanho => _delta > 0;

  // TweenSequences reutilizáveis para curvas cartunescas
  late final Animation<double> _gangorraTiltAnim;
  late final Animation<double> _lupaZoomAnim;
  late final Animation<double> _marteladaScaleXAnim;
  late final Animation<double> _marteladaScaleYAnim;

  @override
  void initState() {
    super.initState();
    _variant = TotemAnimationController.instance
        .resolveVariant(overrideVariant: widget.variante);

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _gangorraTiltAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -0.26)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.26, end: 0.22)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.22, end: -0.11)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.11, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 28,
      ),
    ]).animate(_controller);

    _lupaZoomAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.78, end: 1.52)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 56,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.52),
        weight: 8,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.52, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 36,
      ),
    ]).animate(_controller);

    _marteladaScaleXAnim = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(0.86), weight: 46),
      TweenSequenceItem(
        tween: Tween(begin: 0.86, end: 1.42)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.42, end: 0.82)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 14,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.82, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 28,
      ),
    ]).animate(_controller);

    _marteladaScaleYAnim = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(1.22), weight: 46),
      TweenSequenceItem(
        tween: Tween(begin: 1.22, end: 0.62)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.62, end: 1.24)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 14,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.24, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 28,
      ),
    ]).animate(_controller);

    _controller.addListener(_checkClimax);
    _controller.forward();
  }

  void _checkClimax() {
    if (!_climaxFired && _controller.value >= _climaxThreshold) {
      _climaxFired = true;
      widget.onClimax?.call();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_checkClimax);
    _controller.dispose();
    super.dispose();
  }

  int _calcularValorExibido(double t) {
    final alvo = widget.saldoAtual;
    final inicio = widget.saldoAnterior != null && widget.saldoAnterior != alvo
        ? widget.saldoAnterior!
        : (alvo > 100 ? 1000 : 100);

    final climax = _climaxThreshold;
    if (t >= climax) return alvo;
    final p = Curves.easeInOut.transform((t / climax).clamp(0.0, 1.0));
    return (inicio + (alvo - inicio) * p).round();
  }

  @override
  Widget build(BuildContext context) {
    final cor = widget.accentColor;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final climax = _climaxThreshold;
          final posClimax = t >= climax;
          final pPos = posClimax
              ? ((t - climax) / (1.0 - climax)).clamp(0.0, 1.0)
              : 0.0;
          final valor = _calcularValorExibido(t);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rótulo superior com frase divertida da variação
              Text(
                posClimax ? 'SEU SALDO' : _variant.subtitulo.toUpperCase(),
                style: widget.labelStyle ??
                    TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: cor,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),

              // Palco principal (altura estável para evitar pulo de layout)
              SizedBox(
                height: 142,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Partículas leves SOMENTE quando saldoAtual > saldoAnterior
                    if (_temGanho && posClimax)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _TalentoParticlesPainter(
                              progress: pPos,
                              accentColor: cor,
                            ),
                          ),
                        ),
                      ),

                    // Variação cartunesca ativa
                    _buildVariacao(t, pPos, posClimax, valor, cor),

                    // Selo animado +delta T SOMENTE quando saldoAtual > saldoAnterior
                    if (_temGanho && posClimax)
                      Positioned(
                        top: -6,
                        right: 12,
                        child: Transform.scale(
                          scale: Curves.elasticOut.transform(pPos),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A),
                              borderRadius: BorderRadius.circular(20),
                              border:
                                  Border.all(color: Colors.white, width: 2),
                            ),
                            child: Text(
                              '+$_delta T',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildVariacao(
    double t,
    double pPos,
    bool posClimax,
    int valor,
    Color cor,
  ) {
    switch (_variant) {
      case SaldoAnimacaoVariant.cofreTremulo:
        // 1. Tensão do Cofre / Baú Trêmulo ("Será que abre?")
        if (!posClimax) {
          final isPause = t >= 0.50;
          final pShake = (t / 0.50).clamp(0.0, 1.0);
          final freq = 6 + (pShake * 10);
          final amp = isPause ? 0.0 : (0.08 + 0.16 * pShake);
          final rot = math.sin(pShake * math.pi * freq) * amp;
          final stretch = isPause ? 1.14 : (1.0 + 0.08 * pShake);
          return Transform.rotate(
            angle: rot,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                isPause ? 0.90 : 1.0,
                stretch,
                1.0,
              ),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: cor, width: 3),
                ),
                child: Icon(
                  Icons.inventory_2_rounded,
                  size: 54,
                  color: cor,
                ),
              ),
            ),
          );
        }
        // Explosão elástica com squash & stretch revelando o saldo
        final e = Curves.elasticOut.transform(pPos);
        final squash = math.sin(pPos * math.pi) * (1.0 - pPos);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(
            (0.65 + 0.35 * e + 0.20 * squash).clamp(0.4, 1.6),
            (1.35 - 0.35 * e - 0.18 * squash).clamp(0.4, 1.6),
            1.0,
          ),
          child: _buildSaldoPill(valor, cor, destaque: true),
        );

      case SaldoAnimacaoVariant.gangorraAbsurda:
        // 2. Balança / Gangorra Absurda ("Pesa uma tonelada de Talentos")
        final pDrop = (t / 0.38).clamp(0.0, 1.0);
        final dy = -95.0 * (1.0 - Curves.bounceOut.transform(pDrop));
        final tilt = _gangorraTiltAnim.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              bottom: 6,
              child: SizedBox(
                width: 240,
                height: 36,
                child: CustomPaint(
                  painter: _GangorraPainter(tilt: tilt, color: cor),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, dy - 8),
              child: Transform.rotate(
                angle: tilt,
                child: _buildSaldoPill(valor, cor, destaque: posClimax),
              ),
            ),
          ],
        );

      case SaldoAnimacaoVariant.lupaDetetive:
        // 3. Lupa / Zoom Dramático de Detetive ("Olha o tamanho desse número")
        final zoom = _lupaZoomAnim.value;
        final sweepX = !posClimax
            ? math.sin((t / 0.62) * math.pi * 2) * 34.0
            : 0.0;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Transform.scale(
              scale: zoom,
              child: _buildSaldoPill(valor, cor, destaque: posClimax),
            ),
            if (!posClimax)
              Transform.translate(
                offset: Offset(sweepX, -4),
                child: SizedBox(
                  width: 150,
                  height: 150,
                  child: CustomPaint(
                    painter: _LupaDetetivePainter(color: cor),
                  ),
                ),
              ),
          ],
        );

      case SaldoAnimacaoVariant.estilingueCartunesco:
        // 4. Elástico / Estilingue Cartunesco ("Puxa... e solta!")
        double dx = 0.0;
        double sx = 1.0;
        double sy = 1.0;
        double trailOpacity = 0.0;
        if (!posClimax) {
          final pPull = Curves.easeInCubic.transform((t / 0.48).clamp(0.0, 1.0));
          dx = -72.0 * pPull;
          sx = 1.0 + 0.36 * pPull;
          sy = 1.0 - 0.24 * pPull;
        } else {
          final e = Curves.elasticOut.transform(pPos);
          dx = -72.0 * (1.0 - e);
          sx = 1.36 - 0.36 * e;
          sy = 0.76 + 0.24 * e;
          trailOpacity = (1.0 - pPos * 1.6).clamp(0.0, 1.0);
        }
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (trailOpacity > 0.02)
              Positioned.fill(
                child: CustomPaint(
                  painter: _EstilingueTrailPainter(
                    opacity: trailOpacity,
                    color: cor,
                  ),
                ),
              ),
            if (trailOpacity > 0.05)
              Opacity(
                opacity: trailOpacity * 0.28,
                child: Transform.translate(
                  offset: Offset(dx - 26, 0),
                  child: _buildSaldoPill(valor, cor, destaque: false),
                ),
              ),
            Transform.translate(
              offset: Offset(dx, 0),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                child: _buildSaldoPill(valor, cor, destaque: posClimax),
              ),
            ),
          ],
        );

      case SaldoAnimacaoVariant.marteladaComica:
        // 5. Choque de Carimbo / Martelada Cômica ("TÁ NA MÃO!")
        final pFall = (t / 0.48).clamp(0.0, 1.0);
        final fallCurve = Curves.easeInQuart.transform(pFall);
        final dy = -110.0 * (1.0 - fallCurve);
        final sx = _marteladaScaleXAnim.value;
        final sy = _marteladaScaleYAnim.value;
        final impactFlash =
            posClimax ? (1.0 - pPos * 2.2).clamp(0.0, 1.0) : 0.0;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: 6,
              child: SizedBox(
                width: 220,
                height: 30,
                child: CustomPaint(
                  painter: _MarteladaShadowPainter(
                    closeness: fallCurve,
                    impactFlash: impactFlash,
                    color: cor,
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, dy),
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.diagonal3Values(sx, sy, 1.0),
                child: _buildSaldoPill(valor, cor, destaque: posClimax),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildSaldoPill(int valor, Color cor, {required bool destaque}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
      decoration: BoxDecoration(
        color: destaque ? cor.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: destaque
            ? Border.all(color: cor.withValues(alpha: 0.45), width: 2)
            : null,
      ),
      child: Text(
        '$valor T',
        style: widget.balanceStyle.copyWith(color: cor),
      ),
    );
  }
}

/// Partículas leves (moedas e estrelas) exibidas apenas quando `saldoAtual > saldoAnterior`.
class _TalentoParticlesPainter extends CustomPainter {
  final double progress;
  final Color accentColor;

  const _TalentoParticlesPainter({
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    if (opacity <= 0.02) return;

    final center = Offset(size.width / 2, size.height / 2);
    const count = 12;
    final maxRadius = math.min(size.width, size.height) * 0.62;
    final ease = Curves.easeOutCubic.transform(progress);

    for (int i = 0; i < count; i++) {
      final angle = (i * (2 * math.pi / count)) - (math.pi / 2);
      final dist = 28.0 + (maxRadius * ease * (i.isEven ? 1.0 : 0.78));
      final gravityY = 18.0 * progress * progress;
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist + gravityY,
      );

      final isGold = i.isEven;
      final paint = Paint()
        ..color = (isGold ? const Color(0xFFF59E0B) : accentColor)
            .withValues(alpha: opacity * 0.9);

      if (isGold) {
        canvas.drawCircle(pos, 5.5 * (1.0 - progress * 0.35), paint);
      } else {
        // Estrela simples de 4 pontas (super leve)
        final r = 6.5 * (1.0 - progress * 0.3);
        final path = Path()
          ..moveTo(pos.dx, pos.dy - r)
          ..lineTo(pos.dx + r * 0.35, pos.dy - r * 0.35)
          ..lineTo(pos.dx + r, pos.dy)
          ..lineTo(pos.dx + r * 0.35, pos.dy + r * 0.35)
          ..lineTo(pos.dx, pos.dy + r)
          ..lineTo(pos.dx - r * 0.35, pos.dy + r * 0.35)
          ..lineTo(pos.dx - r, pos.dy)
          ..lineTo(pos.dx - r * 0.35, pos.dy - r * 0.35)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TalentoParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accentColor != accentColor;
}

class _GangorraPainter extends CustomPainter {
  final double tilt;
  final Color color;

  const _GangorraPainter({required this.tilt, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, size.height - 8);
    // Base triangular da gangorra
    final basePaint = Paint()..color = color.withValues(alpha: 0.45);
    final tri = Path()
      ..moveTo(pivot.dx, pivot.dy - 14)
      ..lineTo(pivot.dx - 16, pivot.dy + 4)
      ..lineTo(pivot.dx + 16, pivot.dy + 4)
      ..close();
    canvas.drawPath(tri, basePaint);

    // Prancha inclinada
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy - 14);
    canvas.rotate(tilt);
    final plankPaint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-size.width * 0.42, 0),
      Offset(size.width * 0.42, 0),
      plankPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GangorraPainter oldDelegate) =>
      oldDelegate.tilt != tilt;
}

class _LupaDetetivePainter extends CustomPainter {
  final Color color;

  const _LupaDetetivePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.46, size.height * 0.46);
    final radius = size.width * 0.32;

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = color.withValues(alpha: 0.08),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    // Cabo da lupa
    canvas.drawLine(
      center + Offset(radius * 0.72, radius * 0.72),
      center + Offset(radius * 1.25, radius * 1.25),
      Paint()
        ..color = color.withValues(alpha: 0.85)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LupaDetetivePainter oldDelegate) => false;
}

class _EstilingueTrailPainter extends CustomPainter {
  final double opacity;
  final Color color;

  const _EstilingueTrailPainter({required this.opacity, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity * 0.45)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final cy = size.height / 2;
    canvas.drawLine(Offset(16, cy - 22), Offset(size.width * 0.34, cy - 22), paint);
    canvas.drawLine(Offset(6, cy), Offset(size.width * 0.28, cy), paint);
    canvas.drawLine(Offset(20, cy + 22), Offset(size.width * 0.36, cy + 22), paint);
  }

  @override
  bool shouldRepaint(covariant _EstilingueTrailPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

class _MarteladaShadowPainter extends CustomPainter {
  final double closeness;
  final double impactFlash;
  final Color color;

  const _MarteladaShadowPainter({
    required this.closeness,
    required this.impactFlash,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    // Sombra encolhe e escurece conforme o carimbo desce
    final shadowW = size.width * (0.85 - 0.32 * closeness);
    final shadowH = 10.0 * (0.6 + 0.4 * closeness);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: shadowW, height: shadowH),
      Paint()..color = Colors.black.withValues(alpha: 0.08 + 0.18 * closeness),
    );

    // Linhas cômicas de impacto no instante da martelada
    if (impactFlash > 0.05) {
      final rayPaint = Paint()
        ..color = color.withValues(alpha: impactFlash * 0.85)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - 86, cy), Offset(cx - 106, cy - 10), rayPaint);
      canvas.drawLine(Offset(cx + 86, cy), Offset(cx + 106, cy - 10), rayPaint);
      canvas.drawLine(Offset(cx - 72, cy + 6), Offset(cx - 92, cy + 12), rayPaint);
      canvas.drawLine(Offset(cx + 72, cy + 6), Offset(cx + 92, cy + 12), rayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MarteladaShadowPainter oldDelegate) =>
      oldDelegate.closeness != closeness ||
      oldDelegate.impactFlash != impactFlash;
}
