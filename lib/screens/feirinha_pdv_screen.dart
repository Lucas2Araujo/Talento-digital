import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/app_feedback.dart';
import '../services/image_helper_service.dart';
import '../services/nfc_usb_listener.dart';
import '../services/pin_security_service.dart';
import '../widgets/gestao_produtos_dialog.dart';
import '../widgets/pdv_checkout_dialog.dart';

class _CarrinhoItem {
  final ProdutoModel? produto;
  final String? descricaoLivre;
  final int precoUnitario;
  int quantidade;

  _CarrinhoItem({
    this.produto,
    this.descricaoLivre,
    required this.precoUnitario,
  }) : quantidade = 1;

  String get titulo => produto?.nome ?? descricaoLivre ?? 'Item avulso';
  int get subtotal => precoUnitario * quantidade;

  ItemVendaDto toDto() => ItemVendaDto(
        produtoId: produto?.id,
        descricaoLivre: descricaoLivre,
        quantidade: quantidade,
        precoUnitario: precoUnitario,
      );
}

class FeirinhaPdvScreen extends StatefulWidget {
  final TalentosRepository repository;
  final bool embedded;

  const FeirinhaPdvScreen({
    super.key,
    required this.repository,
    this.embedded = false,
  });

  @override
  State<FeirinhaPdvScreen> createState() => _FeirinhaPdvScreenState();
}

class _FeirinhaPdvScreenState extends State<FeirinhaPdvScreen> {
  late final NfcUsbListener _nfcListener;
  final TextEditingController _buscaController = TextEditingController();
  final TextEditingController _maquininhaDescController =
      TextEditingController();
  final FocusNode _maquininhaFocusNode = FocusNode();
  final FocusNode _maquininhaDescFocusNode = FocusNode();

  // 0 = Catálogo, 1 = Maquininha (aba completa)
  int _modoAba = 0;
  String _maquininhaBuffer = '';

  List<ProdutoModel> _produtos = [];
  final List<_CarrinhoItem> _carrinho = [];
  bool _loading = true;
  String _termoBusca = '';

  int get _totalTalentos =>
      _carrinho.fold(0, (soma, item) => soma + item.subtotal);

  int get _totalItens =>
      _carrinho.fold(0, (soma, item) => soma + item.quantidade);

  int get _valorMaquininha => int.tryParse(_maquininhaBuffer) ?? 0;

  @override
  void initState() {
    super.initState();
    _carregarProdutos();
    _nfcListener = NfcUsbListener(onTagScanned: _tratarLeituraTag);
    _nfcListener.start();
  }

  @override
  void dispose() {
    _nfcListener.stop();
    _buscaController.dispose();
    _maquininhaDescController.dispose();
    _maquininhaFocusNode.dispose();
    _maquininhaDescFocusNode.dispose();
    super.dispose();
  }

  Future<void> _carregarProdutos() async {
    setState(() => _loading = true);
    try {
      final list =
          await widget.repository.listarProdutos(apenasDisponiveis: false);
      if (mounted) {
        setState(() {
          _produtos = list;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar produtos no Cantinho: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _tratarLeituraTag(String uid) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (!PinSecurityService.isModoProfessorAtivo.value) return;

    // Se estiver na aba Maquininha, cobra o valor digitado diretamente
    if (_modoAba == 1) {
      if (_valorMaquininha <= 0) {
        AppFeedback.show(
          context,
          'Digite um valor na Maquininha antes de passar o cartão.',
          groupKey: 'cantinho_aviso',
        );
        return;
      }
      try {
        final aluno = await widget.repository.buscarAlunoPorUid(uid);
        if (!mounted) return;
        if (aluno == null) {
          AppFeedback.show(
            context,
            'Cartão "$uid" não está cadastrado.',
            backgroundColor: Theme.of(context).colorScheme.error,
            groupKey: 'cantinho_erro',
          );
          return;
        }
        await _cobrarMaquininha(alunoPreSelecionado: aluno);
      } catch (e) {
        debugPrint('Erro ao ler tag na Maquininha: $e');
      }
      return;
    }

    if (_carrinho.isEmpty) {
      AppFeedback.show(
        context,
        'Adicione itens ao carrinho antes de passar o cartão.',
        groupKey: 'cantinho_aviso',
      );
      return;
    }

    try {
      final aluno = await widget.repository.buscarAlunoPorUid(uid);
      if (!mounted) return;
      if (aluno == null) {
        AppFeedback.show(
          context,
          'Cartão "$uid" não está cadastrado.',
          backgroundColor: Theme.of(context).colorScheme.error,
          groupKey: 'cantinho_erro',
        );
        return;
      }
      await _abrirCheckout(alunoPreSelecionado: aluno);
    } catch (e) {
      debugPrint('Erro ao ler tag no Cantinho: $e');
    }
  }

  void _digitarMaquininha(String digito) {
    if (_maquininhaBuffer.length >= 4) return;
    setState(() {
      if (_maquininhaBuffer == '0') {
        _maquininhaBuffer = digito;
      } else {
        _maquininhaBuffer += digito;
      }
    });
  }

  void _apagarMaquininha() {
    if (_maquininhaBuffer.isEmpty) return;
    setState(() {
      _maquininhaBuffer =
          _maquininhaBuffer.substring(0, _maquininhaBuffer.length - 1);
    });
  }

  void _limparMaquininha() {
    setState(() => _maquininhaBuffer = '');
  }

  Future<void> _cobrarMaquininha({AlunoModel? alunoPreSelecionado}) async {
    final valor = _valorMaquininha;
    if (valor <= 0) return;

    final descricao = _maquininhaDescController.text.trim().isEmpty
        ? 'Cantinho da Alegria (Maquininha)'
        : _maquininhaDescController.text.trim();

    _nfcListener.stop();
    try {
      await PdvCheckoutDialog.show(
        context,
        totalTalentos: valor,
        itensVenda: [
          ItemVendaDto(
            descricaoLivre: descricao,
            quantidade: 1,
            precoUnitario: valor,
          ),
        ],
        repository: widget.repository,
        alunoPreSelecionado: alunoPreSelecionado,
        onVendaConcluida: () {
          if (mounted) {
            setState(() {
              _maquininhaBuffer = '';
              _maquininhaDescController.clear();
            });
          }
        },
      );
    } finally {
      if (mounted) {
        _nfcListener.start();
      }
    }
  }

  void _adicionarProduto(ProdutoModel produto) {
    if (produto.esgotado || produto.estoque <= 0) return;

    setState(() {
      final idx = _carrinho.indexWhere((c) => c.produto?.id == produto.id);
      if (idx >= 0) {
        if (_carrinho[idx].quantidade < produto.estoque) {
          _carrinho[idx].quantidade++;
        }
      } else {
        _carrinho.add(
          _CarrinhoItem(
            produto: produto,
            precoUnitario: produto.valorTalentos,
          ),
        );
      }
    });
  }

  void _alterarQuantidade(int index, int delta) {
    setState(() {
      final item = _carrinho[index];
      final novaQtd = item.quantidade + delta;
      if (novaQtd <= 0) {
        _carrinho.removeAt(index);
      } else if (item.produto == null || novaQtd <= item.produto!.estoque) {
        item.quantidade = novaQtd;
      }
    });
  }

  int _quantidadeNoCarrinho(ProdutoModel produto) {
    final idx = _carrinho.indexWhere((c) => c.produto?.id == produto.id);
    return idx >= 0 ? _carrinho[idx].quantidade : 0;
  }

  Future<void> _adicionarItemAvulso() async {
    final descCtrl = TextEditingController();
    final valorCtrl = TextEditingController();

    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Outro valor (Item Avulso)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Descrição',
                    hintText: 'Ex: Brinde especial',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valorCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Valor em Talentos *',
                    prefixIcon: Icon(Icons.stars_rounded),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final valor = int.tryParse(valorCtrl.text.trim()) ?? 0;
                if (valor <= 0) return;
                final desc = descCtrl.text.trim().isEmpty
                    ? 'Item avulso'
                    : descCtrl.text.trim();
                setState(() {
                  _carrinho.add(
                    _CarrinhoItem(
                      descricaoLivre: desc,
                      precoUnitario: valor,
                    ),
                  );
                });
                Navigator.pop(ctx);
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
      );
    } finally {
      descCtrl.dispose();
      valorCtrl.dispose();
    }
  }

  Future<void> _abrirCheckout({AlunoModel? alunoPreSelecionado}) async {
    if (_carrinho.isEmpty) return;

    _nfcListener.stop();
    try {
      await PdvCheckoutDialog.show(
        context,
        totalTalentos: _totalTalentos,
        itensVenda: _carrinho.map((c) => c.toDto()).toList(),
        repository: widget.repository,
        alunoPreSelecionado: alunoPreSelecionado,
        onVendaConcluida: () {
          if (mounted) {
            setState(() => _carrinho.clear());
            _carregarProdutos();
          }
        },
      );
    } finally {
      if (mounted) {
        _nfcListener.start();
      }
    }
  }

  Future<void> _abrirGestaoProdutos() async {
    await GestaoProdutosDialog.show(
      context,
      repository: widget.repository,
      onProdutosChanged: _carregarProdutos,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final produtosFiltrados = _termoBusca.trim().isEmpty
        ? _produtos
        : _produtos
            .where((p) =>
                p.nome.toLowerCase().contains(_termoBusca.trim().toLowerCase()))
            .toList();

    final body = Column(
      children: [
        // Seletor de Sub-aba: Catálogo | Maquininha
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment<int>(
                    value: 0,
                    icon: Icon(Icons.grid_view_rounded, size: 17),
                    label: Text('Catálogo'),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: Icon(Icons.point_of_sale_rounded, size: 17),
                    label: Text('Maquininha'),
                  ),
                ],
                selected: {_modoAba},
                onSelectionChanged: (sel) => setState(() => _modoAba = sel.first),
              ),
              if (_modoAba == 0)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _adicionarItemAvulso,
                      icon: const Icon(Icons.add_card_outlined, size: 18),
                      label: const Text('Outro valor'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _abrirGestaoProdutos,
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('Produtos'),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Conteúdo da sub-aba selecionada
        Expanded(
          child: _modoAba == 1
              ? _buildAbaMaquininha(context)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 860;

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 3,
                            child: _buildCatalogo(context, produtosFiltrados),
                          ),
                          VerticalDivider(width: 1, color: theme.dividerColor),
                          SizedBox(
                            width: 340,
                            child: _buildResumoCarrinho(context, cs),
                          ),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: _buildCatalogo(context, produtosFiltrados),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: cs.surface,
                            border: Border(
                              top: BorderSide(color: theme.dividerColor),
                            ),
                          ),
                          child: _buildBarraCarrinhoCompacta(context, cs),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );

    if (widget.embedded) {
      return body;
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Cantinho da Alegria')),
      body: SafeArea(child: body),
    );
  }

  KeyEventResult _handleMaquininhaKey(FocusNode node, KeyEvent event) {
    if (_modoAba != 1 || _maquininhaDescFocusNode.hasFocus) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _apagarMaquininha();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _limparMaquininha();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_valorMaquininha > 0 &&
          PinSecurityService.isModoProfessorAtivo.value) {
        _cobrarMaquininha();
      }
      return KeyEventResult.handled;
    }

    final ch = event.character;
    if (ch != null &&
        ch.length == 1 &&
        ch.codeUnitAt(0) >= 48 &&
        ch.codeUnitAt(0) <= 57) {
      _digitarMaquininha(ch);
      return KeyEventResult.handled;
    }

    String? digit;
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      digit = '0';
    } else if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      digit = '1';
    } else if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      digit = '2';
    } else if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      digit = '3';
    } else if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      digit = '4';
    } else if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) {
      digit = '5';
    } else if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) {
      digit = '6';
    } else if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) {
      digit = '7';
    } else if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      digit = '8';
    } else if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      digit = '9';
    }
    if (digit != null) {
      _digitarMaquininha(digit);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildAbaMaquininha(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;

        final visorCard = Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.point_of_sale_rounded,
                        color: cs.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Modo Maquininha',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'Digite o valor e aproxime o cartão NFC para cobrar',
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Visor grande de talentos
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _valorMaquininha > 0
                        ? cs.primary.withValues(alpha: 0.5)
                        : theme.dividerColor,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'VALOR A COBRAR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$_valorMaquininha Talentos',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          color: _valorMaquininha > 0
                              ? cs.primary
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Descrição opcional
              TextField(
                controller: _maquininhaDescController,
                focusNode: _maquininhaDescFocusNode,
                decoration: const InputDecoration(
                  labelText: 'Descrição da cobrança (opcional)',
                  hintText: 'Ex: Cantinho da Alegria, Lanche, Brinde...',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
              ),
              const SizedBox(height: 20),

              // Botão Cobrar (respeitando Modo Professor)
              ValueListenableBuilder<bool>(
                valueListenable: PinSecurityService.isModoProfessorAtivo,
                builder: (context, modoProfessor, _) {
                  if (!modoProfessor) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Modo Vitrine — destrave com o PIN do Professor para realizar cobranças.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                    onPressed: _valorMaquininha > 0 ? _cobrarMaquininha : null,
                    icon: const Icon(Icons.contactless_rounded, size: 24),
                    label: Text(
                      _valorMaquininha > 0
                          ? 'COBRAR $_valorMaquininha TALENTOS'
                          : 'DIGITE UM VALOR PARA COBRAR',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );

        final keypadCard = Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Table(
            children: [
              TableRow(children: [
                _maquininhaKeyBtn(context, '1'),
                _maquininhaKeyBtn(context, '2'),
                _maquininhaKeyBtn(context, '3'),
              ]),
              TableRow(children: [
                _maquininhaKeyBtn(context, '4'),
                _maquininhaKeyBtn(context, '5'),
                _maquininhaKeyBtn(context, '6'),
              ]),
              TableRow(children: [
                _maquininhaKeyBtn(context, '7'),
                _maquininhaKeyBtn(context, '8'),
                _maquininhaKeyBtn(context, '9'),
              ]),
              TableRow(children: [
                _maquininhaKeyBtn(context, 'C',
                    color: cs.error, onTap: _limparMaquininha),
                _maquininhaKeyBtn(context, '0'),
                _maquininhaKeyBtn(context, '⌫',
                    color: cs.primary, onTap: _apagarMaquininha),
              ]),
            ],
          ),
        );

        return Focus(
          focusNode: _maquininhaFocusNode,
          autofocus: true,
          onKeyEvent: _handleMaquininhaKey,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 920 : 460),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: visorCard),
                          const SizedBox(width: 20),
                          Expanded(flex: 5, child: keypadCard),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          visorCard,
                          const SizedBox(height: 16),
                          keypadCard,
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _maquininhaKeyBtn(
    BuildContext context,
    String label, {
    Color? color,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap ?? () => _digitarMaquininha(label),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: color ?? cs.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogo(
      BuildContext context, List<ProdutoModel> produtosFiltrados) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Barra de busca
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: TextField(
            controller: _buscaController,
            onChanged: (v) => setState(() => _termoBusca = v),
            decoration: InputDecoration(
              hintText: 'Buscar produto no Cantinho...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _termoBusca.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _buscaController.clear();
                        setState(() => _termoBusca = '');
                      },
                    )
                  : null,
            ),
          ),
        ),

        // Grid de produtos
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : produtosFiltrados.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.storefront_outlined,
                                size: 48, color: cs.onSurfaceVariant),
                            const SizedBox(height: 10),
                            Text(
                              'Nenhum produto encontrado',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Use o botão "Produtos" para cadastrar itens no Cantinho da Alegria.',
                              style: TextStyle(
                                fontSize: 13,
                                color: cs.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 245,
                        mainAxisExtent: 228,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: produtosFiltrados.length,
                      itemBuilder: (ctx, i) {
                        final p = produtosFiltrados[i];
                        final indisponivel = p.esgotado || p.estoque <= 0;
                        final qtdNoCarrinho = _quantidadeNoCarrinho(p);

                        return Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.hardEdge,
                          color: indisponivel
                              ? cs.surfaceContainerHighest.withValues(alpha: 0.55)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      ImageHelperService.buildProdutoIconWidget(
                                        fotoBase64: p.fotoBase64,
                                        iconeId: p.iconeId,
                                        nome: p.nome,
                                        size: 46,
                                      ),
                                      if (indisponivel)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: cs.error
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'ESGOTADO',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: cs.error,
                                            ),
                                          ),
                                        )
                                      else
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: cs.surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Est: ${p.estoque}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Text(
                                    p.nome,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${p.valorTalentos} T',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 19,
                                            color: cs.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(36, 34),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10),
                                        ),
                                        onPressed: indisponivel
                                            ? null
                                            : () => _adicionarProduto(p),
                                        child: Text(
                                          qtdNoCarrinho > 0
                                              ? '+ ($qtdNoCarrinho)'
                                              : '+',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                    ),
        ),
      ],
    );
  }

  Widget _buildResumoCarrinho(BuildContext context, ColorScheme cs) {
    final theme = Theme.of(context);
    return Container(
      color: cs.surface,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shopping_cart_outlined, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Carrinho ($_totalItens)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
              ),
              if (_carrinho.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _carrinho.clear()),
                  child: const Text('Limpar'),
                ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          Expanded(
            child: _carrinho.isEmpty
                ? Center(
                    child: Text(
                      'Selecione itens do catálogo para montar a compra.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    itemCount: _carrinho.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final item = _carrinho[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color:
                              cs.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.titulo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  Text(
                                    '${item.subtotal} T',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: cs.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.remove_circle_outline,
                                  size: 20),
                              onPressed: () => _alterarQuantidade(i, -1),
                            ),
                            Text(
                              '${item.quantidade}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: cs.onSurface,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 20),
                              onPressed: () => _alterarQuantidade(i, 1),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const Divider(),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              Text(
                '$_totalTalentos Talentos',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: cs.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildAcaoFinalizar(context, cs),
        ],
      ),
    );
  }

  Widget _buildBarraCarrinhoCompacta(BuildContext context, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _carrinho.isEmpty
                ? null
                : () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (sheetCtx) => StatefulBuilder(
                        builder: (sheetCtx, setSheetState) {
                          return SizedBox(
                            height: MediaQuery.sizeOf(sheetCtx).height * 0.65,
                            child: _buildResumoCarrinho(sheetCtx, cs),
                          );
                        },
                      ),
                    );
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        'Carrinho ($_totalItens ${_totalItens == 1 ? 'item' : 'itens'})',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (_carrinho.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 18,
                          color: cs.primary,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '$_totalTalentos Talentos',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildAcaoFinalizar(context, cs),
        ],
      ),
    );
  }

  Widget _buildAcaoFinalizar(BuildContext context, ColorScheme cs) {
    return ValueListenableBuilder<bool>(
      valueListenable: PinSecurityService.isModoProfessorAtivo,
      builder: (context, modoProfessor, _) {
        if (!modoProfessor) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Modo Vitrine — destrave com o PIN do Professor para finalizar compras.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
          );
        }

        return FilledButton.icon(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _carrinho.isEmpty ? null : () => _abrirCheckout(),
          icon: const Icon(Icons.nfc_rounded, size: 20),
          label: const Text(
            'FINALIZAR COMPRA',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        );
      },
    );
  }
}
