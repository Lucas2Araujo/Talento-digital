import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/app_feedback.dart';
import '../services/image_helper_service.dart';
import '../services/pin_security_service.dart';
import 'pin_auth_dialog.dart';

class GestaoProdutosDialog extends StatefulWidget {
  final TalentosRepository repository;
  final VoidCallback onProdutosChanged;

  const GestaoProdutosDialog({
    super.key,
    required this.repository,
    required this.onProdutosChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required TalentosRepository repository,
    required VoidCallback onProdutosChanged,
  }) async {
    if (!PinSecurityService.isModoProfessorAtivo.value) {
      final autorizado = await PinAuthDialog.solicitarPin(
        context,
        titulo: 'Gestão de Produtos',
        subtitulo: 'Digite o PIN para cadastrar e gerenciar produtos',
      );
      if (!autorizado || !context.mounted) return;
      PinSecurityService.isModoProfessorAtivo.value = true;
    }

    if (!context.mounted) return;
    return showDialog(
      context: context,
      builder: (_) => GestaoProdutosDialog(
        repository: repository,
        onProdutosChanged: onProdutosChanged,
      ),
    );
  }

  @override
  State<GestaoProdutosDialog> createState() => _GestaoProdutosDialogState();
}

class _GestaoProdutosDialogState extends State<GestaoProdutosDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _valorController = TextEditingController();
  final _estoqueController = TextEditingController(text: '10');
  String _iconeIdSelecionado = 'lanche';

  List<ProdutoModel> _produtos = [];
  bool _loading = true;
  bool _salvando = false;

  static const _icones = [
    ('lanche', 'Lanche'),
    ('biblia', 'Bíblia'),
    ('brinquedo', 'Brinquedo'),
    ('material', 'Material'),
    ('adesivo', 'Adesivo'),
    ('doce', 'Doce'),
  ];

  @override
  void initState() {
    super.initState();
    _carregarProdutos();
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _valorController.dispose();
    _estoqueController.dispose();
    super.dispose();
  }

  Future<void> _carregarProdutos() async {
    setState(() => _loading = true);
    try {
      final lista =
          await widget.repository.listarProdutos(apenasDisponiveis: false);
      if (mounted) {
        setState(() {
          _produtos = lista;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar produtos: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _salvarNovoProduto() async {
    if (!_formKey.currentState!.validate()) return;

    final nome = _nomeController.text.trim();
    final valor = int.tryParse(_valorController.text.trim()) ?? 0;
    final estoque = int.tryParse(_estoqueController.text.trim()) ?? 0;

    setState(() => _salvando = true);
    try {
      final novo = ProdutoModel(
        nome: nome,
        valorTalentos: valor,
        estoque: estoque,
        esgotado: estoque <= 0,
        iconeId: _iconeIdSelecionado,
        updatedAt: DateTime.now().toIso8601String(),
      );

      await widget.repository.criarProduto(novo);

      _nomeController.clear();
      _valorController.clear();
      _estoqueController.text = '10';

      widget.onProdutosChanged();
      await _carregarProdutos();

      if (mounted) {
        AppFeedback.show(
          context,
          'Produto cadastrado no Cantinho da Alegria!',
          backgroundColor: Colors.green,
          groupKey: 'produto_salvo',
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.show(
          context,
          'Erro ao salvar: $e',
          backgroundColor: Theme.of(context).colorScheme.error,
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _alterarEstoque(ProdutoModel produto, int delta) async {
    final novoEstoque = (produto.estoque + delta).clamp(0, 9999);
    await widget.repository.atualizarProduto(
      produto.copyWith(
        estoque: novoEstoque,
        esgotado: novoEstoque <= 0,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
    widget.onProdutosChanged();
    await _carregarProdutos();
  }

  Future<void> _alternarEsgotado(ProdutoModel produto) async {
    await widget.repository.atualizarProduto(
      produto.copyWith(
        esgotado: !produto.esgotado,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
    widget.onProdutosChanged();
    await _carregarProdutos();
  }

  Future<void> _excluirProduto(ProdutoModel produto) async {
    if (produto.id == null) return;
    await widget.repository.deletarProduto(produto.id!);
    widget.onProdutosChanged();
    await _carregarProdutos();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.inventory_2_outlined, color: cs.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Produtos do Cantinho da Alegria',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 12),

              // Formulário de cadastro
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nomeController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do produto *',
                        prefixIcon: Icon(Icons.shopping_bag_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Informe o nome'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _valorController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Valor (Talentos) *',
                              prefixIcon: Icon(Icons.stars_rounded),
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              if (n == null || n <= 0) return 'Valor inválido';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _estoqueController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Estoque *',
                              prefixIcon: Icon(Icons.numbers),
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              if (n == null || n < 0) return 'Inválido';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _icones.map((item) {
                        final selected = _iconeIdSelecionado == item.$1;
                        return ChoiceChip(
                          label: Text(item.$2),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _iconeIdSelecionado = item.$1),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _salvando ? null : _salvarNovoProduto,
                      icon: _salvando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add),
                      label: const Text('Adicionar Produto'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 8),

              // Lista de produtos cadastrados
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _produtos.isEmpty
                        ? Center(
                            child: Text(
                              'Nenhum produto cadastrado ainda.',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _produtos.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final p = _produtos[i];
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: cs.surfaceContainerHighest
                                      .withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: theme.dividerColor),
                                ),
                                child: Row(
                                  children: [
                                    ImageHelperService.buildProdutoIconWidget(
                                      fotoBase64: p.fotoBase64,
                                      iconeId: p.iconeId,
                                      nome: p.nome,
                                      size: 40,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.nome,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: cs.onSurface,
                                            ),
                                          ),
                                          Text(
                                            '${p.valorTalentos} T • Estoque: ${p.estoque}${p.esgotado ? ' (Esgotado)' : ''}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Diminuir estoque',
                                      icon: const Icon(Icons.remove_circle_outline,
                                          size: 20),
                                      onPressed: p.estoque > 0
                                          ? () => _alterarEstoque(p, -1)
                                          : null,
                                    ),
                                    IconButton(
                                      tooltip: 'Aumentar estoque',
                                      icon: const Icon(Icons.add_circle_outline,
                                          size: 20),
                                      onPressed: () => _alterarEstoque(p, 1),
                                    ),
                                    IconButton(
                                      tooltip: p.esgotado
                                          ? 'Marcar disponível'
                                          : 'Marcar esgotado',
                                      icon: Icon(
                                        p.esgotado
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 20,
                                      ),
                                      onPressed: () => _alternarEsgotado(p),
                                    ),
                                    IconButton(
                                      tooltip: 'Excluir produto',
                                      icon: Icon(Icons.delete_outline,
                                          size: 20, color: cs.error),
                                      onPressed: () => _excluirProduto(p),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
