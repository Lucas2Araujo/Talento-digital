import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/pin_security_service.dart';

class PinAuthDialog extends StatefulWidget {
  final String titulo;
  final String subtitulo;
  final bool modoAlteracao;

  const PinAuthDialog({
    super.key,
    this.titulo = 'Acesso Administrativo',
    this.subtitulo = 'Digite o PIN de 4 dígitos para continuar',
    this.modoAlteracao = false,
  });

  /// Abre o diálogo para validar o PIN. Retorna `true` se autenticado com sucesso.
  static Future<bool> solicitarPin(
    BuildContext context, {
    String titulo = 'Acesso Administrativo',
    String subtitulo = 'Digite o PIN de 4 dígitos para continuar',
  }) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => PinAuthDialog(
        titulo: titulo,
        subtitulo: subtitulo,
        modoAlteracao: false,
      ),
    );
    return resultado ?? false;
  }

  /// Abre o fluxo guiado para alterar o PIN (PIN atual -> Novo PIN -> Confirmar).
  static Future<bool> abrirAlteracaoDePin(BuildContext context) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const PinAuthDialog(
        titulo: 'Alterar PIN de Segurança',
        subtitulo: 'Digite o PIN atual',
        modoAlteracao: true,
      ),
    );
    return resultado ?? false;
  }

  @override
  State<PinAuthDialog> createState() => _PinAuthDialogState();
}

class _PinAuthDialogState extends State<PinAuthDialog> {
  PinSecurityService? _pinService;
  String _pinBuffer = '';
  String _erroMsg = '';

  // Variáveis para o fluxo de alteração de PIN
  int _etapaAlteracao = 0; // 0: PIN atual, 1: Novo PIN, 2: Confirmar novo PIN
  String _pinAtualValidado = '';
  String _novoPinDigitado = '';

  @override
  void initState() {
    super.initState();
    _carregarService();
  }

  Future<void> _carregarService() async {
    final service = await PinSecurityService.getInstance();
    if (mounted) {
      setState(() => _pinService = service);
    }
  }

  void _onTeclaPressionada(String digito) {
    if (_pinBuffer.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() {
      _pinBuffer += digito;
      _erroMsg = '';
    });

    if (_pinBuffer.length == 4) {
      _processarPinCompleto();
    }
  }

  void _limpar() {
    HapticFeedback.selectionClick();
    setState(() {
      _pinBuffer = '';
      _erroMsg = '';
    });
  }

  void _apagar() {
    if (_pinBuffer.isNotEmpty) {
      HapticFeedback.selectionClick();
      setState(() {
        _pinBuffer = _pinBuffer.substring(0, _pinBuffer.length - 1);
        _erroMsg = '';
      });
    }
  }

  Future<void> _processarPinCompleto() async {
    if (_pinService == null) return;

    if (!widget.modoAlteracao) {
      // Modo Normal: Validação simples
      final valido = _pinService!.verificarPin(_pinBuffer);
      if (valido) {
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(true);
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _erroMsg = 'PIN incorreto. Tente novamente.';
          _pinBuffer = '';
        });
      }
    } else {
      // Modo Alteração de PIN
      switch (_etapaAlteracao) {
        case 0: // Validar PIN atual
          final valido = _pinService!.verificarPin(_pinBuffer);
          if (valido) {
            HapticFeedback.mediumImpact();
            setState(() {
              _pinAtualValidado = _pinBuffer;
              _etapaAlteracao = 1;
              _pinBuffer = '';
              _erroMsg = '';
            });
          } else {
            HapticFeedback.heavyImpact();
            setState(() {
              _erroMsg = 'PIN atual incorreto.';
              _pinBuffer = '';
            });
          }
          break;

        case 1: // Receber Novo PIN
          setState(() {
            _novoPinDigitado = _pinBuffer;
            _etapaAlteracao = 2;
            _pinBuffer = '';
            _erroMsg = '';
          });
          break;

        case 2: // Confirmar Novo PIN
          if (_pinBuffer == _novoPinDigitado) {
            try {
              final ok = await _pinService!.alterarPin(
                pinAtualDigitado: _pinAtualValidado,
                novoPin: _novoPinDigitado,
              );
              if (ok && mounted) {
                HapticFeedback.mediumImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('PIN alterado com sucesso!'),
                    backgroundColor: Colors.green,
                  ),
                );
                Navigator.of(context).pop(true);
              }
            } catch (e) {
              setState(() {
                _erroMsg = 'Erro: $e';
                _pinBuffer = '';
              });
            }
          } else {
            HapticFeedback.heavyImpact();
            setState(() {
              _erroMsg = 'Os PINs não coincidem. Recomece.';
              _etapaAlteracao = 1;
              _pinBuffer = '';
              _novoPinDigitado = '';
            });
          }
          break;
      }
    }
  }

  String _getSubtituloEtapa() {
    if (!widget.modoAlteracao) return widget.subtitulo;
    switch (_etapaAlteracao) {
      case 0:
        return 'Digite o PIN atual para autorizar a troca';
      case 1:
        return 'Digite o NOVO PIN de 4 dígitos';
      case 2:
        return 'Confirme o NOVO PIN digitado';
      default:
        return '';
    }
  }

  KeyEventResult _handlePhysicalKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop(false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _apagar();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_pinBuffer.length == 4) {
        _processarPinCompleto();
      }
      return KeyEventResult.handled;
    }

    final digit = _extractDigit(event);
    if (digit != null) {
      _onTeclaPressionada(digit);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String? _extractDigit(KeyEvent event) {
    final ch = event.character;
    if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
      return ch;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) return '0';
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) return '1';
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) return '2';
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) return '3';
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) return '4';
    if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) return '5';
    if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) return '6';
    if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) return '7';
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) return '8';
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) return '9';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cardBg = cs.surfaceContainerHighest.withValues(alpha: 0.55);
    final textColor = cs.onSurface;
    final textMuted = cs.onSurfaceVariant;
    final borderColor = theme.dividerColor;

    return Focus(
      autofocus: true,
      onKeyEvent: _handlePhysicalKey,
      child: Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ícone e Título
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_rounded, color: cs.primary, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                widget.titulo,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _getSubtituloEtapa(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textMuted),
              ),
              const SizedBox(height: 20),

              // 4 Indicadores de Dígitos (Dots)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final preenchido = index < _pinBuffer.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: preenchido ? cs.primary : cardBg,
                      border: Border.all(
                        color: preenchido ? cs.primary : borderColor,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),

              // Mensagem de Erro
              Container(
                height: 28,
                alignment: Alignment.center,
                child: _erroMsg.isNotEmpty
                    ? Text(
                        _erroMsg,
                        style: TextStyle(
                          color: cs.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),

              const SizedBox(height: 8),

              // Teclado Numérico Touch
              _buildTecladoNumerico(cardBg, textColor, borderColor, cs),

              const SizedBox(height: 12),

              // Botão Cancelar
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Cancelar',
                  style: TextStyle(color: textMuted, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildTecladoNumerico(
      Color btnBg, Color txtColor, Color border, ColorScheme cs) {
    return Table(
      children: [
        TableRow(
          children: [
            _buildKeypadBtn('1', btnBg, txtColor, border),
            _buildKeypadBtn('2', btnBg, txtColor, border),
            _buildKeypadBtn('3', btnBg, txtColor, border),
          ],
        ),
        TableRow(
          children: [
            _buildKeypadBtn('4', btnBg, txtColor, border),
            _buildKeypadBtn('5', btnBg, txtColor, border),
            _buildKeypadBtn('6', btnBg, txtColor, border),
          ],
        ),
        TableRow(
          children: [
            _buildKeypadBtn('7', btnBg, txtColor, border),
            _buildKeypadBtn('8', btnBg, txtColor, border),
            _buildKeypadBtn('9', btnBg, txtColor, border),
          ],
        ),
        TableRow(
          children: [
            _buildKeypadBtn('C', btnBg, cs.error, border, onTap: _limpar),
            _buildKeypadBtn('0', btnBg, txtColor, border),
            _buildKeypadBtn('⌫', btnBg, cs.primary, border, onTap: _apagar),
          ],
        ),
      ],
    );
  }

  Widget _buildKeypadBtn(
    String rotulo,
    Color btnBg,
    Color txtColor,
    Color border, {
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.all(4.0),
      child: Material(
        color: btnBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap ?? () => _onTeclaPressionada(rotulo),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Center(
              child: Text(
                rotulo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: txtColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
