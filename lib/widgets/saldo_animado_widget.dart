import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/performance_service.dart';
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
      case SaldoAnimacaoVariant.capsulaGacha:
        return 0.60;
      case SaldoAnimacaoVariant.cartaLendaria:
        return 0.55;
      case SaldoAnimacaoVariant.pinhataEstrelas:
        return 0.62;
      case SaldoAnimacaoVariant.roletaTalentos:
        return 0.68;
      case SaldoAnimacaoVariant.presenteMagico:
        return 0.58;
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

      case SaldoAnimacaoVariant.capsulaGacha:
        // 6. Cápsula Surpresa (Gachapon)
        if (!posClimax) {
          final pIn = (t / 0.25).clamp(0.0, 1.0);
          final dropY = -64.0 * (1.0 - Curves.bounceOut.transform(pIn));
          final shakeP = ((t - 0.25) / 0.35).clamp(0.0, 1.0);
          final rot = math.sin(shakeP * math.pi * 8) * (0.10 + 0.16 * shakeP);
          final scale = 1.0 + 0.12 * shakeP;
          return Transform.translate(
            offset: Offset(0, dropY),
            child: Transform.rotate(
              angle: rot,
              child: Transform.scale(
                scale: scale,
                child: SizedBox(
                  width: 98,
                  height: 98,
                  child: CustomPaint(
                    painter: _CapsulaGachaPainter(
                      color: cor,
                      openProgress: 0.0,
                      glow: shakeP,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        final eCap = Curves.elasticOut.transform(pPos);
        final shellFade = (1.0 - pPos * 1.4).clamp(0.0, 1.0);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SunburstPainter(
                  progress: pPos,
                  color: cor,
                  rayCount:
                      PerformanceService.instance.isLowEndMode.value ? 8 : 14,
                ),
              ),
            ),
            if (shellFade > 0.02)
              Opacity(
                opacity: shellFade,
                child: SizedBox(
                  width: 98,
                  height: 98,
                  child: CustomPaint(
                    painter: _CapsulaGachaPainter(
                      color: cor,
                      openProgress: pPos,
                      glow: 1.0,
                    ),
                  ),
                ),
              ),
            Transform.scale(
              scale: (0.45 + 0.55 * eCap).clamp(0.2, 1.4),
              child: _buildSaldoPill(valor, cor, destaque: true),
            ),
          ],
        );

      case SaldoAnimacaoVariant.cartaLendaria:
        // 7. Carta Lendária (Flip 3D)
        if (!posClimax) {
          final pSpin = Curves.easeInCubic.transform((t / 0.55).clamp(0.0, 1.0));
          final angle = pSpin * math.pi * 2.5; // termina em 90 deg (borda)
          final m = Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(angle);
          return Transform(
            alignment: Alignment.center,
            transform: m,
            child: Container(
              width: 96,
              height: 122,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFFFDE047),
                    cor,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white, width: 3),
              ),
              alignment: Alignment.center,
              child: const Text(
                '?',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          );
        }
        final flipIn = Curves.easeOutBack.transform(pPos);
        final angleReveal = (1.0 - flipIn) * (math.pi / 2);
        final mReveal = Matrix4.identity()
          ..setEntry(3, 2, 0.002)
          ..rotateY(angleReveal);
        return Transform(
          alignment: Alignment.center,
          transform: mReveal,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFACC15), width: 2.5),
            ),
            child: _buildSaldoPill(valor, cor, destaque: true),
          ),
        );

      case SaldoAnimacaoVariant.pinhataEstrelas:
        // 8. Pinhata Estelar
        if (!posClimax) {
          final p = (t / 0.62).clamp(0.0, 1.0);
          final hitPulse = math.sin(p * math.pi * 3).abs();
          final swing = math.sin(p * math.pi * 6) * 0.22;
          final sx = 1.0 + 0.18 * hitPulse;
          final sy = 1.0 - 0.14 * hitPulse;
          return Transform.rotate(
            angle: swing,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(sx, sy, 1.0),
              child: SizedBox(
                width: 108,
                height: 108,
                child: CustomPaint(
                  painter: _PinhataPainter(color: cor, hitPulse: hitPulse),
                ),
              ),
            ),
          );
        }
        final ePin = Curves.elasticOut.transform(pPos);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SunburstPainter(
                  progress: pPos,
                  color: const Color(0xFFF59E0B),
                  rayCount:
                      PerformanceService.instance.isLowEndMode.value ? 8 : 12,
                ),
              ),
            ),
            Transform.scale(
              scale: (0.5 + 0.5 * ePin).clamp(0.2, 1.4),
              child: _buildSaldoPill(valor, cor, destaque: true),
            ),
          ],
        );

      case SaldoAnimacaoVariant.roletaTalentos:
        // 9. Roleta Mágica (Odômetro vertical)
        if (!posClimax) {
          final p = Curves.easeOutQuart.transform((t / 0.68).clamp(0.0, 1.0));
          final offsetY = ((1.0 - p) * 260) % 44.0 - 22.0;
          return Container(
            width: 190,
            height: 84,
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cor, width: 2.5),
            ),
            clipBehavior: Clip.hardEdge,
            child: Stack(
              alignment: Alignment.center,
              children: [
                OverflowBox(
                  maxHeight: 160,
                  child: Transform.translate(
                    offset: Offset(0, offsetY),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${valor + 3} T',
                          style: widget.balanceStyle.copyWith(
                            fontSize: 30,
                            height: 1.0,
                            color: cor.withValues(alpha: 0.35),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$valor T',
                          style: widget.balanceStyle.copyWith(
                            fontSize: 42,
                            height: 1.0,
                            color: cor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  child: Icon(Icons.play_arrow_rounded, color: cor, size: 22),
                ),
                Positioned(
                  right: 6,
                  child: Transform.rotate(
                    angle: math.pi,
                    child: Icon(Icons.play_arrow_rounded, color: cor, size: 22),
                  ),
                ),
              ],
            ),
          );
        }
        final eRol = Curves.elasticOut.transform(pPos);
        return Transform.scale(
          scale: (0.82 + 0.18 * eRol).clamp(0.5, 1.3),
          child: _buildSaldoPill(valor, cor, destaque: true),
        );

      case SaldoAnimacaoVariant.presenteMagico:
        // 10. Presente Mágico
        if (!posClimax) {
          final p = (t / 0.58).clamp(0.0, 1.0);
          final hop = -math.sin(p * math.pi * 3).abs() * 18.0;
          final swell = 1.0 + 0.14 * Curves.easeIn.transform(p);
          return Transform.translate(
            offset: Offset(0, hop),
            child: Transform.scale(
              scale: swell,
              child: SizedBox(
                width: 98,
                height: 98,
                child: CustomPaint(
                  painter: _PresenteMagicoPainter(
                    color: cor,
                    lidLift: 0.0,
                  ),
                ),
              ),
            ),
          );
        }
        final ePres = Curves.elasticOut.transform(pPos);
        final boxFade = (1.0 - pPos * 1.5).clamp(0.0, 1.0);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (boxFade > 0.02)
              Opacity(
                opacity: boxFade,
                child: SizedBox(
                  width: 98,
                  height: 98,
                  child: CustomPaint(
                    painter: _PresenteMagicoPainter(
                      color: cor,
                      lidLift: pPos,
                    ),
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(0, -10.0 * (1.0 - ePres)),
              child: Transform.scale(
                scale: (0.45 + 0.55 * ePres).clamp(0.2, 1.4),
                child: _buildSaldoPill(valor, cor, destaque: true),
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
    final count = PerformanceService.instance.isLowEndMode.value ? 6 : 12;
    final maxRadius = math.min(size.width, size.height) * 0.62;
    final ease = Curves.easeOutCubic.transform(progress);
    final paint = Paint();

    for (int i = 0; i < count; i++) {
      final angle = (i * (2 * math.pi / count)) - (math.pi / 2);
      final dist = 28.0 + (maxRadius * ease * (i.isEven ? 1.0 : 0.78));
      final gravityY = 18.0 * progress * progress;
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist + gravityY,
      );

      final isGold = i.isEven;
      paint.color = (isGold ? const Color(0xFFF59E0B) : accentColor)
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

class _CapsulaGachaPainter extends CustomPainter {
  final Color color;
  final double openProgress;
  final double glow;

  const _CapsulaGachaPainter({
    required this.color,
    required this.openProgress,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.40;
    final split = openProgress * 26.0;

    if (glow > 0.05) {
      canvas.drawCircle(
        Offset(cx, cy),
        r + 8 * glow,
        Paint()..color = color.withValues(alpha: 0.18 * glow),
      );
    }

    canvas.save();
    canvas.translate(0, -split);
    canvas.rotate(-openProgress * 0.45);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      math.pi,
      math.pi,
      true,
      Paint()..color = color,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(0, split);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      0,
      math.pi,
      true,
      Paint()..color = Colors.white,
    );
    canvas.restore();

    if (openProgress < 0.15) {
      final stroke = Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawCircle(Offset(cx, cy), r, stroke);
      canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), stroke);
      canvas.drawCircle(Offset(cx, cy), r * 0.24, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(cx, cy), r * 0.24, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _CapsulaGachaPainter oldDelegate) =>
      oldDelegate.openProgress != openProgress ||
      oldDelegate.glow != glow ||
      oldDelegate.color != color;
}

class _SunburstPainter extends CustomPainter {
  final double progress;
  final Color color;
  final int rayCount;

  const _SunburstPainter({
    required this.progress,
    required this.color,
    required this.rayCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.35;
    if (opacity <= 0.02) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * (0.45 + 0.35 * progress);
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < rayCount; i++) {
      final a = i * (2 * math.pi / rayCount) + progress * 0.5;
      canvas.drawLine(
        center + Offset(math.cos(a) * 18, math.sin(a) * 18),
        center + Offset(math.cos(a) * maxR, math.sin(a) * maxR),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.rayCount != rayCount;
}

class _PinhataPainter extends CustomPainter {
  final Color color;
  final double hitPulse;

  const _PinhataPainter({required this.color, required this.hitPulse});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final outer = size.width * 0.42;
    final inner = size.width * 0.19;
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final rad = (i * 36 - 90) * math.pi / 180;
      final dist = i.isEven ? outer : inner;
      final x = cx + dist * math.cos(rad);
      final y = cy + dist * math.sin(rad);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _PinhataPainter oldDelegate) =>
      oldDelegate.hitPulse != hitPulse || oldDelegate.color != color;
}

class _PresenteMagicoPainter extends CustomPainter {
  final Color color;
  final double lidLift;

  const _PresenteMagicoPainter({required this.color, required this.lidLift});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final boxRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, h * 0.36, w * 0.68, h * 0.50),
      const Radius.circular(10),
    );
    canvas.drawRRect(boxRect, Paint()..color = color);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, h * 0.36, w * 0.12, h * 0.50),
      Paint()..color = const Color(0xFFFACC15),
    );

    canvas.save();
    canvas.translate(0, -lidLift * 32);
    canvas.rotate(lidLift * 0.35);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.24, w * 0.76, h * 0.16),
        const Radius.circular(8),
      ),
      Paint()..color = color,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, h * 0.24, w * 0.12, h * 0.16),
      Paint()..color = const Color(0xFFFACC15),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PresenteMagicoPainter oldDelegate) =>
      oldDelegate.lidLift != lidLift || oldDelegate.color != color;
}
