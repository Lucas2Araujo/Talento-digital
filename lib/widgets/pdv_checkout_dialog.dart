import 'dart:async';
import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/image_helper_service.dart';
import '../services/nfc_usb_listener.dart';
import '../services/performance_service.dart';
import '../services/sound_service.dart';
import 'aluno_detalhes_modal.dart';

enum CheckoutState {
  aguardando,
  processando,
  aprovado,
  recusado,
}

/// Experiência de pagamento por aproximação em tela inteira (estilo maquininha contactless).
/// Utilizada tanto no checkout do carrinho do Cantinho da Alegria quanto no Modo Maquininha.
class PdvCheckoutDialog extends StatefulWidget {
  final int totalTalentos;
  final List<ItemVendaDto> itensVenda;
  final TalentosRepository repository;
  final AlunoModel? alunoPreSelecionado;
  final VoidCallback onVendaConcluida;

  const PdvCheckoutDialog({
    super.key,
    required this.totalTalentos,
    required this.itensVenda,
    required this.repository,
    this.alunoPreSelecionado,
    required this.onVendaConcluida,
  });

  static Future<void> show(
    BuildContext context, {
    required int totalTalentos,
    required List<ItemVendaDto> itensVenda,
    required TalentosRepository repository,
    AlunoModel? alunoPreSelecionado,
    required VoidCallback onVendaConcluida,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => PdvCheckoutDialog(
          totalTalentos: totalTalentos,
          itensVenda: itensVenda,
          repository: repository,
          alunoPreSelecionado: alunoPreSelecionado,
          onVendaConcluida: onVendaConcluida,
        ),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  State<PdvCheckoutDialog> createState() => _PdvCheckoutDialogState();
}

class _PdvCheckoutDialogState extends State<PdvCheckoutDialog>
    with SingleTickerProviderStateMixin {
  late final NfcUsbListener _nfcListener;
  late final AnimationController _pulseController;

  CheckoutState _estado = CheckoutState.aguardando;
  AlunoModel? _alunoAtual;
  int _novoSaldo = 0;
  String _erroMsg = '';
  bool _ehSaldoInsuficiente = false;

  Timer? _timerAutoRetorno;
  int _segundosRestantes = 4;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (!PerformanceService.instance.isLowEndMode.value &&
        widget.alunoPreSelecionado == null) {
      _pulseController.repeat();
    }

    _nfcListener = NfcUsbListener(onTagScanned: _tratarTagLida);
    _nfcListener.start();

    if (widget.alunoPreSelecionado != null) {
      _processarTentativaVenda(widget.alunoPreSelecionado!);
    }
  }

  @override
  void dispose() {
    _pulseController.stop();
    _nfcListener.stop();
    _timerAutoRetorno?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _tratarTagLida(String uid) async {
    if (_estado == CheckoutState.processando ||
        _estado == CheckoutState.aprovado) {
      return;
    }

    setState(() {
      _estado = CheckoutState.processando;
      _erroMsg = '';
      _ehSaldoInsuficiente = false;
    });

    try {
      final aluno = await widget.repository.buscarAlunoPorUid(uid);
      if (!mounted) return;

      if (aluno == null) {
        unawaited(SoundService.instance.playErroSaldo());
        setState(() {
          _estado = CheckoutState.aguardando;
          _erroMsg = 'Cartão "$uid" não está cadastrado para nenhum aluno.';
        });
        return;
      }

      await _processarTentativaVenda(aluno);
    } catch (e) {
      if (mounted) {
        unawaited(SoundService.instance.playErroSaldo());
        setState(() {
          _estado = CheckoutState.aguardando;
          _erroMsg = 'Erro ao consultar cartão: $e';
        });
      }
    }
  }

  Future<void> _processarTentativaVenda(AlunoModel aluno) async {
    setState(() {
      _estado = CheckoutState.processando;
      _alunoAtual = aluno;
      _erroMsg = '';
      _ehSaldoInsuficiente = false;
    });

    try {
      if (aluno.saldoTalentos < widget.totalTalentos) {
        unawaited(SoundService.instance.playErroSaldo());
        setState(() {
          _estado = CheckoutState.recusado;
          _ehSaldoInsuficiente = true;
          _erroMsg =
              '${aluno.nome} possui ${aluno.saldoTalentos} T e precisa de ${widget.totalTalentos} T.';
        });
        return;
      }

      await widget.repository.processarVenda(
        alunoUid: aluno.uid,
        itens: widget.itensVenda,
        totalTalentos: widget.totalTalentos,
      );

      final atualizado = await widget.repository.buscarAlunoPorUid(aluno.uid);
      if (!mounted) return;

      unawaited(SoundService.instance.playPagamentoAprovado());

      setState(() {
        _estado = CheckoutState.aprovado;
        _novoSaldo = atualizado?.saldoTalentos ??
            (aluno.saldoTalentos - widget.totalTalentos);
        _segundosRestantes = 4;
      });

      widget.onVendaConcluida();

      _timerAutoRetorno = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _segundosRestantes--);
        if (_segundosRestantes <= 0) {
          t.cancel();
          if (mounted) Navigator.of(context).pop();
        }
      });
    } on SaldoInsuficienteException catch (e) {
      if (mounted) {
        unawaited(SoundService.instance.playErroSaldo());
        setState(() {
          _estado = CheckoutState.recusado;
          _ehSaldoInsuficiente = true;
          _erroMsg = e.toString();
        });
      }
    } catch (e) {
      if (mounted) {
        unawaited(SoundService.instance.playErroSaldo());
        setState(() {
          _estado = CheckoutState.recusado;
          _ehSaldoInsuficiente = false;
          _erroMsg = 'Erro ao concluir pagamento: $e';
        });
      }
    }
  }

  Future<void> _abrirBuscaPorNome() async {
    final buscaCtrl = TextEditingController();
    List<AlunoModel> resultados = [];
    bool buscando = false;

    try {
      final selecionado = await showModalBottomSheet<AlunoModel>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final theme = Theme.of(ctx);
            final cs = theme.colorScheme;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Cobrar aluno sem cartão',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: buscaCtrl,
                      autofocus: true,
                      onChanged: (termo) async {
                        final limpo = termo.trim();
                        if (limpo.isEmpty) {
                          setSheet(() => resultados = []);
                          return;
                        }
                        setSheet(() => buscando = true);
                        try {
                          final list =
                              await widget.repository.buscarAlunosPorNome(limpo);
                          if (ctx.mounted) {
                            setSheet(() {
                              resultados = list;
                              buscando = false;
                            });
                          }
                        } catch (_) {
                          if (ctx.mounted) setSheet(() => buscando = false);
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Digite o nome do aluno',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (buscando)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (resultados.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          buscaCtrl.text.trim().isEmpty
                              ? 'Digite parte do nome para localizar o aluno.'
                              : 'Nenhum aluno encontrado.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: resultados.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, i) {
                            final a = resultados[i];
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: BorderSide(color: theme.dividerColor),
                              ),
                              leading: ImageHelperService.buildAvatarWidget(
                                fotoBase64: a.fotoBase64,
                                avatarId: a.avatarId,
                                avatarConfig: a.avatarConfig,
                                nome: a.nome,
                                size: 42,
                              ),
                              title: Text(
                                a.nome,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text('Saldo: ${a.saldoTalentos} T'),
                              trailing: FilledButton(
                                onPressed: () => Navigator.of(ctx).pop(a),
                                child: const Text('Cobrar'),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );

      if (selecionado != null && mounted) {
        await _processarTentativaVenda(selecionado);
      }
    } finally {
      buscaCtrl.dispose();
    }
  }

  Color _backgroundForState() {
    switch (_estado) {
      case CheckoutState.aguardando:
      case CheckoutState.processando:
        return const Color(0xFF0F172A); // Azul-ardósia profundo (terminal contactless)
      case CheckoutState.aprovado:
        return const Color(0xFF15803D); // Verde aprovação vibrante
      case CheckoutState.recusado:
        return const Color(0xFFB91C1C); // Vermelho recusa nítido
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return PopScope(
      canPop: _estado != CheckoutState.processando,
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          color: _backgroundForState(),
          child: SafeArea(
            child: Stack(
              children: [
                // Botão fechar/cancelar no canto superior direito
                if (_estado != CheckoutState.processando)
                  Positioned(
                    top: 12,
                    right: 16,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white.withValues(alpha: 0.9),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 22),
                      label: Text(
                        _estado == CheckoutState.aprovado ? 'Fechar' : 'Cancelar',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),

                // Conteúdo central em tela inteira
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 28, vertical: 32),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: _buildEstadoConteudo(accent),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEstadoConteudo(Color accent) {
    switch (_estado) {
      case CheckoutState.aguardando:
        return Column(
          key: const ValueKey('aguardando'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'PAGAMENTO POR APROXIMAÇÃO',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              '${widget.totalTalentos} Talentos',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 58,
                fontWeight: FontWeight.w900,
                height: 1.05,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),

            // Ondas NFC pulsantes (60fps leve em RepaintBoundary)
            RepaintBoundary(
              child: SizedBox(
                width: 190,
                height: 190,
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, _) {
                    final t = _pulseController.value;
                    final t2 = (t + 0.5) % 1.0;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        _pulseRing(t, accent),
                        _pulseRing(t2, accent),
                        Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.contactless_rounded,
                            size: 56,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Aproxime o cartão do aluno',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Encoste a tag no leitor para confirmar a compra',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 15,
              ),
              textAlign: TextAlign.center,
            ),
            if (_erroMsg.isNotEmpty) ...[
              const SizedBox(height: 20),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.red.shade900.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent),
                ),
                child: Text(
                  _erroMsg,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            const SizedBox(height: 36),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                  ),
                  onPressed: _abrirBuscaPorNome,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('Buscar por nome (sem cartão)'),
                ),
                if (widget.repository.isSandboxMode)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.amberAccent,
                      side: const BorderSide(color: Colors.amberAccent),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                    ),
                    onPressed: () => _nfcListener.simulateScan('DEMO_1'),
                    icon: const Icon(Icons.sensors, size: 18),
                    label: const Text('Simular cartão (Sandbox)'),
                  ),
              ],
            ),
          ],
        );

      case CheckoutState.processando:
        return const Column(
          key: ValueKey('processando'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: CircularProgressIndicator(
                strokeWidth: 4,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 24),
            Text(
              'Processando pagamento...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );

      case CheckoutState.aprovado:
        return TweenAnimationBuilder<double>(
          key: const ValueKey('aprovado'),
          tween: Tween(begin: 0.85, end: 1.0),
          duration: const Duration(milliseconds: 360),
          curve: Curves.elasticOut,
          builder: (_, scale, child) => Transform.scale(
            scale: scale,
            child: child,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 72,
                  color: Color(0xFF15803D),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'APROVADO!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (_alunoAtual != null) ...[
                ImageHelperService.buildAvatarWidget(
                  fotoBase64: _alunoAtual!.fotoBase64,
                  avatarId: _alunoAtual!.avatarId,
                  avatarConfig: _alunoAtual!.avatarConfig,
                  nome: _alunoAtual!.nome,
                  size: 88,
                  borderColor: Colors.white,
                  borderWidth: 3,
                ),
                const SizedBox(height: 12),
                Text(
                  _alunoAtual!.nome,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35), width: 1.5),
                ),
                child: Text(
                  'Novo saldo: $_novoSaldo Talentos',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF15803D),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Concluir ($_segundosRestantes s)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );

      case CheckoutState.recusado:
        return TweenAnimationBuilder<double>(
          key: const ValueKey('recusado'),
          tween: Tween(begin: 0.9, end: 1.0),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          builder: (_, scale, child) => Transform.scale(
            scale: scale,
            child: child,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 108,
                height: 108,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 68,
                  color: Color(0xFFB91C1C),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _ehSaldoInsuficiente
                    ? 'SALDO INSUFICIENTE'
                    : 'PAGAMENTO RECUSADO',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Text(
                _erroMsg,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (_alunoAtual != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white, width: 1.5),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                      ),
                      onPressed: () {
                        AlunoDetalhesModal.show(
                          context,
                          aluno: _alunoAtual!,
                          repository: widget.repository,
                          onDataChanged: () {},
                        );
                      },
                      icon: const Icon(Icons.person_outline, size: 18),
                      label: const Text('Ver Ficha do Aluno'),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFB91C1C),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Voltar ao Carrinho',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }

  Widget _pulseRing(double progress, Color color) {
    final size = 104 + (86 * progress);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity),
          width: 3,
        ),
      ),
    );
  }
}
