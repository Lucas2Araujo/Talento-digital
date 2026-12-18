import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/image_helper_service.dart';
import '../services/nfc_usb_listener.dart';
import '../services/performance_service.dart';
import '../services/pin_security_service.dart';
import '../services/sound_service.dart';
import '../theme/app_themes.dart';
import '../theme/totem_skins/totem_animation.dart';
import '../theme/totem_skins/totem_skin.dart';
import '../widgets/pin_auth_dialog.dart';
import '../widgets/saldo_animado_widget.dart';
import 'professor_shell_screen.dart';

enum _TotemState { espera, revelacao, naoEncontrado, tagAntiga }

/// Tela Inicial Padrão: Modo Totem (Zero-Touch).
/// 100% operável por aproximação de cartão NFC, entrando direto na animação
/// cartunesca de saldo (1,4s de show + 4,0s de leitura = 5,4s, sempre interrompível).
class TotemScreen extends StatefulWidget {
  final TalentosRepository repository;

  const TotemScreen({super.key, required this.repository});

  @override
  State<TotemScreen> createState() => _TotemScreenState();
}

class _TotemScreenState extends State<TotemScreen>
    with TickerProviderStateMixin {
  late final NfcUsbListener _nfcListener;
  late final AnimationController _idlePulseController;
  late final AnimationController _revelacaoProgressController;

  _TotemState _state = _TotemState.espera;
  AlunoModel? _alunoAtual;
  int? _saldoAnteriorAtual;
  SaldoAnimacaoVariant _activeVariant = SaldoAnimacaoVariant.cofreTremulo;
  String? _tagNaoCadastrada;
  Timer? _revelacaoTimer;

  // Cache de sessão do último saldo consultado por aluno (para cálculo híbrido de delta)
  final Map<String, int> _ultimosSaldosSessao = {};

  // 1,4s de animação + 4,0s de leitura limpa = 5,4s total
  static const Duration _animacaoDuracao = Duration(milliseconds: 1400);
  static const int _revelacaoTotalMs = 5400;
  int _scanGeneration = 0;

  late TotemSkin _activeSkin;

  @override
  void initState() {
    super.initState();
    _activeSkin = TotemSkinController.instance.resolveSkin();
    TotemSkinController.instance.addListener(_onSkinConfigChanged);

    _idlePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _revelacaoProgressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _revelacaoTotalMs),
    );

    PerformanceService.instance.isLowEndMode.addListener(_syncIdleAnimation);
    _syncIdleAnimation();

    _nfcListener = NfcUsbListener(onTagScanned: _onTagScanned);
    _nfcListener.start();
  }

  void _syncIdleAnimation() {
    if (!mounted) return;
    final shouldAnimate = _state == _TotemState.espera &&
        !PerformanceService.instance.isLowEndMode.value &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (shouldAnimate) {
      if (!_idlePulseController.isAnimating) {
        _idlePulseController.repeat();
      }
    } else {
      if (_idlePulseController.isAnimating) {
        _idlePulseController.stop();
      }
    }
  }

  void _onSkinConfigChanged() {
    if (mounted) {
      setState(() {
        _activeSkin = TotemSkinController.instance.resolveSkin();
      });
    }
  }

  @override
  void dispose() {
    PerformanceService.instance.isLowEndMode.removeListener(_syncIdleAnimation);
    TotemSkinController.instance.removeListener(_onSkinConfigChanged);
    _nfcListener.stop();
    _cancelTimers();
    _idlePulseController.dispose();
    _revelacaoProgressController.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    _revelacaoTimer?.cancel();
    unawaited(SoundService.instance.stopAll());
  }

  /// Calcula o `saldoAnterior` de forma híbrida:
  /// 1. Se o aluno já consultou nesta sessão, usa o último saldo visto.
  /// 2. Na primeira consulta do dia, verifica se a última transação de hoje
  ///    foi uma ENTRADA para destacar `+{delta} T` e partículas.
  Future<int?> _resolverSaldoAnterior(AlunoModel aluno) async {
    if (_ultimosSaldosSessao.containsKey(aluno.uid)) {
      return _ultimosSaldosSessao[aluno.uid];
    }
    try {
      final ultimas =
          await widget.repository.listarTransacoesDoAluno(aluno.uid, limit: 1);
      if (ultimas.isNotEmpty) {
        final tx = ultimas.first;
        if (tx.tipo == 'ENTRADA' && tx.quantidade > 0) {
          final dt = DateTime.tryParse(tx.createdAt)?.toLocal();
          final agora = DateTime.now();
          final ehHoje = dt != null &&
              dt.year == agora.year &&
              dt.month == agora.month &&
              dt.day == agora.day;
          if (ehHoje) {
            return math.max(0, aluno.saldoTalentos - tx.quantidade);
          }
        }
      }
    } catch (_) {}
    return aluno.saldoTalentos;
  }

  Future<void> _onTagScanned(String uid) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    // Interrupção imediata: cancela timer/áudio anterior e invalida leituras em andamento
    _cancelTimers();
    final scanId = ++_scanGeneration;

    try {
      final resultado = await widget.repository
          .buscarAlunoPorTag(uid)
          .timeout(const Duration(seconds: 4));
      if (!mounted || scanId != _scanGeneration) return;

      if (resultado is BuscaTagResultEncontradoAtivo) {
        final aluno = resultado.aluno;
        final saldoAnterior = await _resolverSaldoAnterior(aluno);
        if (!mounted || scanId != _scanGeneration) return;
        _ultimosSaldosSessao[aluno.uid] = aluno.saldoTalentos;
        _iniciarRevelacao(aluno, saldoAnterior, scanId);
      } else if (resultado is BuscaTagResultEncontradoExtraviado) {
        setState(() {
          _activeSkin = TotemSkinController.instance.resolveSkin();
          _state = _TotemState.tagAntiga;
        });
        _syncIdleAnimation();
        _revelacaoTimer = Timer(const Duration(seconds: 4), () {
          if (mounted && scanId == _scanGeneration) {
            setState(() => _state = _TotemState.espera);
            _syncIdleAnimation();
          }
        });
      } else {
        setState(() {
          _activeSkin = TotemSkinController.instance.resolveSkin();
          _tagNaoCadastrada = uid;
          _state = _TotemState.naoEncontrado;
        });
        _syncIdleAnimation();
        _revelacaoTimer = Timer(const Duration(seconds: 20), () {
          if (mounted && scanId == _scanGeneration) {
            setState(() {
              _tagNaoCadastrada = null;
              _state = _TotemState.espera;
            });
            _syncIdleAnimation();
          }
        });
      }
    } catch (e) {
      debugPrint('TotemScreen erro ao buscar tag $uid: $e');
      if (mounted && scanId == _scanGeneration) {
        setState(() {
          _tagNaoCadastrada = uid;
          _state = _TotemState.naoEncontrado;
        });
        _syncIdleAnimation();
        _revelacaoTimer = Timer(const Duration(seconds: 20), () {
          if (mounted && scanId == _scanGeneration) {
            setState(() {
              _tagNaoCadastrada = null;
              _state = _TotemState.espera;
            });
            _syncIdleAnimation();
          }
        });
      }
    }
  }

  void _iniciarRevelacao(AlunoModel aluno, int? saldoAnterior, int scanId) {
    final variant = TotemAnimationController.instance.resolveVariant();

    setState(() {
      _activeSkin = TotemSkinController.instance.resolveSkin();
      _alunoAtual = aluno;
      _saldoAnteriorAtual = saldoAnterior;
      _activeVariant = variant;
      _state = _TotemState.revelacao;
    });
    _syncIdleAnimation();

    _revelacaoProgressController.forward(from: 0.0);
    _revelacaoTimer = Timer(const Duration(milliseconds: _revelacaoTotalMs), () {
      if (!mounted || scanId != _scanGeneration) return;
      setState(() {
        _state = _TotemState.espera;
        _alunoAtual = null;
        _saldoAnteriorAtual = null;
        _activeSkin = TotemSkinController.instance.resolveSkin();
      });
      _syncIdleAnimation();
    });
  }

  Future<void> _abrirModoProfessor({String? tagPendente}) async {
    final autorizado = await PinAuthDialog.solicitarPin(
      context,
      titulo: 'Acesso do Professor',
      subtitulo: 'Digite o PIN para abrir o painel de gestão e caixa',
    );
    if (!autorizado || !mounted) return;

    _cancelTimers();
    _idlePulseController.stop();
    PinSecurityService.isModoProfessorAtivo.value = true;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfessorShellScreen(
          repository: widget.repository,
          tagPendente: tagPendente,
        ),
      ),
    );
    PinSecurityService.isModoProfessorAtivo.value = false;
    if (mounted) {
      setState(() {
        _state = _TotemState.espera;
        _alunoAtual = null;
        _saldoAnteriorAtual = null;
        _tagNaoCadastrada = null;
        _activeSkin = TotemSkinController.instance.resolveSkin();
      });
      _syncIdleAnimation();
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = _activeSkin;
    final backdrop = skin.buildBackdrop(context);
    return Scaffold(
      backgroundColor: skin.backgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (backdrop != null) Positioned.fill(child: backdrop),
          SafeArea(
            child: Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: RepaintBoundary(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: KeyedSubtree(
                            key: ValueKey(
                              '${_state.name}_${_alunoAtual?.uid ?? _tagNaoCadastrada ?? ''}_$_scanGeneration',
                            ),
                            child: _buildBody(context, skin),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Botão discreto de cadeado no canto superior direito
                Positioned(
                  top: 12,
                  right: 12,
                  child: IconButton(
                    tooltip: 'Acesso do Professor',
                    onPressed: _abrirModoProfessor,
                    icon: Icon(
                      Icons.lock_outline_rounded,
                      color: skin.mutedTextColor,
                      size: 26,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, TotemSkin skin) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.height < 640 || screenSize.width < 520;
    final framePadding = compact
        ? const EdgeInsets.symmetric(horizontal: 22, vertical: 24)
        : const EdgeInsets.symmetric(horizontal: 36, vertical: 40);

    switch (_state) {
      case _TotemState.espera:
        final pulseBoxSize = compact ? 128.0 : 164.0;
        final iconCircleSize = compact ? 76.0 : 92.0;
        return skin.buildFrame(
          context: context,
          padding: framePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                child: SizedBox(
                  width: pulseBoxSize,
                  height: pulseBoxSize,
                  child: AnimatedBuilder(
                    animation: _idlePulseController,
                    builder: (_, _) {
                      final t1 = _idlePulseController.value;
                      final t2 = (t1 + 0.5) % 1.0;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!PerformanceService.instance.isLowEndMode.value) ...[
                            _buildPulseRing(t1, skin.accentColor),
                            _buildPulseRing(t2, skin.accentColor),
                          ],
                          Container(
                            width: iconCircleSize,
                            height: iconCircleSize,
                            decoration: BoxDecoration(
                              color: skin.accentColor.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: skin.accentColor,
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              Icons.contactless_rounded,
                              size: compact ? 42 : 52,
                              color: skin.accentColor,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              SizedBox(height: compact ? 14 : 20),
              Text(
                'TOTEM DE TALENTOS',
                style: skin.labelStyle(context),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: compact ? 8 : 12),
              Text(
                'Aproxime seu cartão para ver seus Talentos',
                style: skin.nameStyle(context).copyWith(
                      fontSize: compact ? 22 : 28,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );

      case _TotemState.tagAntiga:
        return skin.buildFrame(
          context: context,
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 40),
          highlightColor: Colors.orange,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.history_rounded,
                size: 76,
                color: Colors.orange,
              ),
              const SizedBox(height: 18),
              Text(
                'Cartão antigo ou inativo',
                style: skin.nameStyle(context).copyWith(fontSize: 28),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Este cartão foi substituído — procure o professor.',
                style: TextStyle(color: skin.mutedTextColor, fontSize: 17),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );

      case _TotemState.naoEncontrado:
        return skin.buildFrame(
          context: context,
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 40),
          highlightColor: Theme.of(context).colorScheme.error,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.help_outline_rounded,
                size: 76,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 18),
              Text(
                'Cartão não cadastrado',
                style: skin.nameStyle(context).copyWith(fontSize: 28),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Peça ajuda a um professor para vincular este cartão (${_tagNaoCadastrada ?? ''}).',
                style: TextStyle(color: skin.mutedTextColor, fontSize: 17),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                ),
                onPressed: () {
                  final tag = _tagNaoCadastrada;
                  _cancelTimers();
                  setState(() {
                    _tagNaoCadastrada = null;
                    _state = _TotemState.espera;
                  });
                  _abrirModoProfessor(tagPendente: tag);
                },
                icon: const Icon(Icons.lock_open_rounded, size: 20),
                label: const Text(
                  'Vincular (PIN do Professor)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );

      case _TotemState.revelacao:
        final aluno = _alunoAtual!;
        final corCracha =
            AppThemes.resolveCrachaColor(aluno.corCracha) ?? skin.accentColor;
        final currentScanId = _scanGeneration;

        return skin.buildFrame(
          context: context,
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 22, vertical: 22)
              : const EdgeInsets.symmetric(horizontal: 36, vertical: 34),
          highlightColor: corCracha,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ImageHelperService.buildAvatarWidget(
                fotoBase64: aluno.fotoBase64,
                avatarId: aluno.avatarId,
                avatarConfig: aluno.avatarConfig,
                nome: aluno.nome,
                size: compact ? 88 : 120,
                borderWidth: 3.5,
                borderColor: corCracha,
                randomSeed: currentScanId,
              ),
              SizedBox(height: compact ? 10 : 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Olá, ${aluno.nome}!',
                  style: skin.nameStyle(context).copyWith(
                        fontSize: compact ? 26 : null,
                      ),
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: compact ? 12 : 18),

              // Widget modular das 5 variações cartunescas de saldo
              SaldoAnimadoWidget(
                key: ValueKey('saldo_${aluno.uid}_$currentScanId'),
                saldoAtual: aluno.saldoTalentos,
                saldoAnterior: _saldoAnteriorAtual,
                variante: _activeVariant,
                accentColor: corCracha,
                balanceStyle: skin.balanceStyle(context).copyWith(
                      fontSize: compact ? 58 : null,
                    ),
                labelStyle: skin.labelStyle(context),
                duration: _animacaoDuracao,
                onClimax: () {
                  if (mounted && currentScanId == _scanGeneration) {
                    unawaited(
                      SoundService.instance.playAnimalOuFanfarra(aluno.avatarId),
                    );
                  }
                },
              ),

              const SizedBox(height: 20),
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _revelacaoProgressController,
                  builder: (_, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (1.0 - _revelacaoProgressController.value)
                          .clamp(0.0, 1.0),
                      minHeight: 8,
                      color: corCracha,
                      backgroundColor: skin.borderColor.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildPulseRing(double progress, Color color) {
    final size = 92 + (72 * progress);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity),
          width: 2.5,
        ),
      ),
    );
  }
}
