import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/app_feedback.dart';
import '../services/image_helper_service.dart';
import '../services/nfc_usb_listener.dart';
import '../services/pin_security_service.dart';
import '../widgets/aluno_detalhes_modal.dart';
import '../widgets/nova_tag_dialog.dart';
import '../widgets/pin_auth_dialog.dart';

class AlunosScreen extends StatefulWidget {
  final TalentosRepository repository;
  final String? tagPendente;
  final bool embedded;

  const AlunosScreen({
    super.key,
    required this.repository,
    this.tagPendente,
    this.embedded = false,
  });

  @override
  State<AlunosScreen> createState() => _AlunosScreenState();
}

class _AlunosScreenState extends State<AlunosScreen> {
  late final NfcUsbListener _nfcListener;
  final TextEditingController _searchController = TextEditingController();

  List<AlunoModel> _alunos = [];
  bool _loading = true;
  String _filtro = '';
  String? _turmaFiltro;

  @override
  void initState() {
    super.initState();
    _carregarAlunos();

    _nfcListener = NfcUsbListener(onTagScanned: _tratarLeituraTag);
    _nfcListener.start();

    if (widget.tagPendente != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tratarLeituraTag(widget.tagPendente!);
        }
      });
    }
  }

  @override
  void dispose() {
    _nfcListener.stop();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _carregarAlunos() async {
    if (_alunos.isEmpty) {
      setState(() => _loading = true);
    }
    try {
      final list = await widget.repository.listarAlunos();
      if (mounted) {
        setState(() {
          _alunos = list;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('AlunosScreen erro ao carregar alunos: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _tratarLeituraTag(String uid) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    if (_searchController.text.toUpperCase().contains(uid.toUpperCase())) {
      _searchController.clear();
      _filtro = '';
      _carregarAlunos();
    }

    try {
      final buscaResult = await widget.repository.buscarAlunoPorTag(uid);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

      if (buscaResult is BuscaTagResultEncontradoAtivo) {
        AlunoDetalhesModal.show(
          context,
          aluno: buscaResult.aluno,
          repository: widget.repository,
          onDataChanged: _carregarAlunos,
        );
      } else if (buscaResult is BuscaTagResultEncontradoExtraviado) {
        _exibirModalTagExtraviada(buscaResult.antigoDono, buscaResult.tagLida);
      } else {
        NovaTagDialog.show(
          context,
          uid: uid,
          repository: widget.repository,
          onSuccess: (alunoCriadoOuVinculado) {
            _carregarAlunos();
            AlunoDetalhesModal.show(
              context,
              aluno: alunoCriadoOuVinculado,
              repository: widget.repository,
              onDataChanged: _carregarAlunos,
            );
          },
        );
      }
    } catch (e) {
      debugPrint('AlunosScreen erro ao processar tag $uid: $e');
      if (mounted) {
        AppFeedback.show(
          context,
          'Erro ao consultar cartão no banco de dados: $e',
          backgroundColor: Theme.of(context).colorScheme.error,
        );
      }
    }
  }

  Future<bool> _garantirSessaoProfessor(String subtitulo) async {
    if (PinSecurityService.isModoProfessorAtivo.value) return true;
    final autorizado = await PinAuthDialog.solicitarPin(
      context,
      titulo: 'Autorização do Professor',
      subtitulo: subtitulo,
    );
    if (autorizado) {
      PinSecurityService.isModoProfessorAtivo.value = true;
    }
    return autorizado;
  }

  Future<void> _exibirModalTagExtraviada(
    AlunoModel antigoDono,
    String tagLida,
  ) async {
    final cs = Theme.of(context).colorScheme;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 26),
            SizedBox(width: 8),
            Expanded(child: Text('Cartão Antigo / Extraviado')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Este cartão pertencia a ${antigoDono.nome} e foi substituído anteriormente.',
              style: TextStyle(color: cs.onSurface),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Text(
                'UID: $tagLida\nDono anterior: ${antigoDono.nome} (${antigoDono.turma ?? "Sem turma"})',
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'O que deseja fazer?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          OutlinedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await _garantirSessaoProfessor(
                'Digite o PIN para vincular este cartão a outro aluno',
              );
              if (ok && mounted) {
                NovaTagDialog.show(
                  context,
                  uid: tagLida,
                  repository: widget.repository,
                  onSuccess: (_) => _carregarAlunos(),
                );
              }
            },
            child: const Text('Vincular a outro aluno'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await _garantirSessaoProfessor(
                'Digite o PIN para reativar cartão para ${antigoDono.nome}',
              );
              if (ok) {
                await widget.repository.reativarTagAntiga(
                  alunoUid: antigoDono.uid,
                  tagUid: tagLida,
                );
                _carregarAlunos();
                if (mounted) {
                  AppFeedback.show(
                    context,
                    'Cartão $tagLida reativado para ${antigoDono.nome}!',
                    backgroundColor: Colors.green,
                  );
                }
              }
            },
            child: Text('Reativar para ${antigoDono.nome}'),
          ),
        ],
      ),
    );
  }

  Future<void> _cadastrarAlunoManual() async {
    final nomeCtrl = TextEditingController();
    final turmaCtrl = TextEditingController();
    String avatarSorteado = ImageHelperService.sortearAvatar();

    try {
      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) {
            final cs = Theme.of(ctx).colorScheme;
            return AlertDialog(
              title: const Text('Novo Aluno'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => setDlg(
                        () => avatarSorteado = ImageHelperService.sortearAvatar(),
                      ),
                      child: Column(
                        children: [
                          ImageHelperService.buildAvatarWidget(
                            avatarId: avatarSorteado,
                            nome: nomeCtrl.text,
                            size: 68,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Toque para trocar o avatar',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nomeCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nome Completo *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: turmaCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Turma (ex: Primários, Juvenis)',
                        prefixIcon: Icon(Icons.class_outlined),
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
                  onPressed: () async {
                    final nome = nomeCtrl.text.trim();
                    if (nome.isEmpty) return;
                    final manualUid =
                        'MANUAL_${DateTime.now().millisecondsSinceEpoch}';
                    try {
                      await widget.repository.cadastrarAluno(
                        AlunoModel(
                          uid: manualUid,
                          tagAtualUid: manualUid,
                          nome: nome,
                          turma: turmaCtrl.text.trim().isEmpty
                              ? null
                              : turmaCtrl.text.trim(),
                          avatarId: avatarSorteado,
                          updatedAt: DateTime.now().toIso8601String(),
                        ),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _carregarAlunos();
                    } catch (e) {
                      debugPrint('Erro ao cadastrar aluno manual: $e');
                      if (mounted) {
                        AppFeedback.show(
                          context,
                          'Erro ao cadastrar aluno: $e',
                          backgroundColor: cs.error,
                        );
                      }
                    }
                  },
                  child: const Text('Cadastrar'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      nomeCtrl.dispose();
      turmaCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final turmas = _alunos
        .map((a) => a.turma)
        .where((t) => t != null && t.isNotEmpty)
        .toSet()
        .toList();
    final termo = _filtro.trim().toLowerCase();
    final alunosFiltrados = _alunos.where((a) {
      if (_turmaFiltro != null && a.turma != _turmaFiltro) return false;
      if (termo.isNotEmpty && !a.nome.toLowerCase().contains(termo)) {
        return false;
      }
      return true;
    }).toList();

    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final headerWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra de busca + Novo Aluno (responsiva, sem banner redundante de NFC)
        LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 700;
            final searchField = TextField(
              controller: _searchController,
              onChanged: (val) {
                setState(() => _filtro = val);
              },
              decoration: InputDecoration(
                hintText: 'Buscar aluno pelo nome...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _filtro.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _filtro = '');
                        },
                      )
                    : null,
              ),
            );

            final actions = Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.repository.isSandboxMode)
                  OutlinedButton.icon(
                    onPressed: () => _nfcListener.simulateScan('DEMO_1'),
                    icon: const Icon(Icons.sensors, size: 16),
                    label: const Text('Simular'),
                  ),
                FilledButton.icon(
                  onPressed: _cadastrarAlunoManual,
                  icon: const Icon(Icons.person_add_outlined, size: 18),
                  label: const Text('Novo Aluno'),
                ),
              ],
            );

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  searchField,
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: actions,
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                actions,
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        // Chips de Turmas
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: Text('Todos (${_alunos.length})'),
                selected: _turmaFiltro == null,
                onSelected: (_) => setState(() => _turmaFiltro = null),
              ),
              const SizedBox(width: 6),
              for (final t in turmas)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(t!),
                    selected: _turmaFiltro == t,
                    onSelected: (_) => setState(() => _turmaFiltro = t),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );

    final content = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(child: headerWidget),
        ),
        if (_loading)
          const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
          )
        else if (alunosFiltrados.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: Column(
                  children: [
                    Icon(Icons.groups_outlined,
                        size: 48, color: cs.onSurfaceVariant),
                    const SizedBox(height: 10),
                    Text(
                      'Nenhum aluno encontrado',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Clique em "Novo Aluno" ou aproxime um cartão NFC para começar.',
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 250,
                mainAxisExtent: 248,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  final a = alunosFiltrados[i];
                  final semCartao = (a.tagAtualUid ?? a.uid).startsWith('MANUAL_');

                  return Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.hardEdge,
                    child: InkWell(
                      onTap: () {
                        AlunoDetalhesModal.show(
                          context,
                          aluno: a,
                          repository: widget.repository,
                          onDataChanged: _carregarAlunos,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ImageHelperService.buildAvatarWidget(
                              fotoBase64: a.fotoBase64,
                              avatarId: a.avatarId,
                              avatarConfig: a.avatarConfig,
                              nome: a.nome,
                              size: 76,
                            ),
                            Column(
                              children: [
                                Text(
                                  a.nome,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    if (a.turma != null && a.turma!.isNotEmpty)
                                      Text(
                                        a.turma!,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    if (semCartao)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Sem cartão',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.amber.shade800,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.stars_rounded,
                                      color: cs.primary, size: 19),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${a.saldoTalentos} T',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                      color: cs.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                childCount: alunosFiltrados.length,
              ),
            ),
          ),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Alunos')),
      body: SafeArea(child: content),
    );
  }
}
