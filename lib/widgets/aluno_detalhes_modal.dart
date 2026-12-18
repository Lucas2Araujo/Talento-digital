import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/platform_io_helper.dart';
import '../database/talentos_repository.dart';
import '../services/app_feedback.dart';
import '../services/image_helper_service.dart';
import '../services/nfc_usb_listener.dart';
import '../services/pin_security_service.dart';
import '../theme/app_themes.dart';
import 'cracha_preview_dialog.dart';
import 'pin_auth_dialog.dart';

class AlunoDetalhesModal extends StatefulWidget {
  final AlunoModel alunoInicial;
  final TalentosRepository repository;
  final VoidCallback onDataChanged;

  const AlunoDetalhesModal({
    super.key,
    required this.alunoInicial,
    required this.repository,
    required this.onDataChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required AlunoModel aluno,
    required TalentosRepository repository,
    required VoidCallback onDataChanged,
  }) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: AlunoDetalhesModal(
          alunoInicial: aluno,
          repository: repository,
          onDataChanged: onDataChanged,
        ),
      ),
    );
  }

  @override
  State<AlunoDetalhesModal> createState() => _AlunoDetalhesModalState();
}

class _AlunoDetalhesModalState extends State<AlunoDetalhesModal> {
  late AlunoModel _aluno;
  bool _loading = false;
  List<TransacaoSaldoModel>? _historico;
  bool _exibindoHistorico = false;

  @override
  void initState() {
    super.initState();
    _aluno = widget.alunoInicial;
  }

  Future<void> _adicionarTalentos(int qtd, String motivo) async {
    setState(() => _loading = true);
    try {
      final novoSaldo = await widget.repository.adicionarTalentos(
        alunoUid: _aluno.uid,
        quantidade: qtd,
        motivo: motivo,
      );

      if (mounted) {
        setState(() {
          _aluno = _aluno.copyWith(saldoTalentos: novoSaldo);
          _loading = false;
        });
        widget.onDataChanged();

        AppFeedback.show(
          context,
          qtd > 0
              ? '+$qtd Talentos adicionados ($motivo)'
              : '$qtd Talentos ajustados ($motivo)',
          backgroundColor: qtd > 0 ? Colors.green : Colors.orange.shade800,
          groupKey: 'talentos_${_aluno.uid}',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        AppFeedback.show(
          context,
          'Erro: $e',
          backgroundColor: Theme.of(context).colorScheme.error,
          groupKey: 'erro',
        );
      }
    }
  }

  Future<void> _abrirAjusteLivre() async {
    final qtdCtrl = TextEditingController();
    final motivoCtrl = TextEditingController(text: 'Ajuste do Professor');
    bool ehAdicao = true;

    try {
      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            title: const Text('Outro valor'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.add, size: 16),
                        label: Text('Adicionar'),
                      ),
                      ButtonSegment<bool>(
                        value: false,
                        icon: Icon(Icons.remove, size: 16),
                        label: Text('Descontar'),
                      ),
                    ],
                    selected: {ehAdicao},
                    onSelectionChanged: (sel) =>
                        setDlgState(() => ehAdicao = sel.first),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: qtdCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Quantidade de Talentos',
                      prefixIcon: Icon(Icons.stars_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: motivoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Motivo',
                      prefixIcon: Icon(Icons.edit_note),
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
                  final valor = int.tryParse(qtdCtrl.text.trim()) ?? 0;
                  if (valor <= 0) return;
                  final motivo = motivoCtrl.text.trim().isEmpty
                      ? 'Ajuste do Professor'
                      : motivoCtrl.text.trim();
                  Navigator.pop(ctx);
                  _adicionarTalentos(ehAdicao ? valor : -valor, motivo);
                },
                child: const Text('Confirmar'),
              ),
            ],
          ),
        ),
      );
    } finally {
      qtdCtrl.dispose();
      motivoCtrl.dispose();
    }
  }

  Future<void> _dialogVincularOuTrocarTag({required bool ehSubstituicao}) async {
    // Se a sessão do professor já está destravada, não repete PIN
    if (!PinSecurityService.isModoProfessorAtivo.value) {
      final autorizado = await PinAuthDialog.solicitarPin(
        context,
        titulo: ehSubstituicao ? 'Substituir Cartão' : 'Vincular Cartão NFC',
        subtitulo: 'Digite o PIN para alterar o cartão de ${_aluno.nome}',
      );
      if (!autorizado || !mounted) return;
      PinSecurityService.isModoProfessorAtivo.value = true;
    }

    final controllerTag = TextEditingController();
    final dialogNfcListener = NfcUsbListener(onTagScanned: (uidLido) {
      controllerTag.text = uidLido;
    });
    dialogNfcListener.start();

    try {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            ehSubstituicao ? 'Substituir Cartão Perdido' : 'Vincular Cartão NFC',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ehSubstituicao
                      ? 'Aproxime o NOVO cartão do leitor ou digite o UID. O saldo de ${_aluno.nome} será preservado.'
                      : 'Aproxime o cartão NFC para vincular a ${_aluno.nome}:',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controllerTag,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'UID do Cartão',
                    hintText: 'Ex: 041693AB8A2681',
                    prefixIcon: Icon(Icons.nfc_rounded),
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
                final novaTag = controllerTag.text.trim().toUpperCase();
                if (novaTag.isEmpty) return;

                try {
                  final existente =
                      await widget.repository.buscarAlunoPorUid(novaTag);
                  if (existente != null && existente.uid != _aluno.uid) {
                    if (ctx.mounted) {
                      AppFeedback.show(
                        ctx,
                        'Cartão já pertence a ${existente.nome}!',
                        backgroundColor: Theme.of(ctx).colorScheme.error,
                      );
                    }
                    return;
                  }

                  await widget.repository.vincularTagAoAluno(
                    uidAntigo: _aluno.uid,
                    novoUidTag: novaTag,
                  );

                  final recarregado =
                      await widget.repository.buscarAlunoPorUid(novaTag);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (recarregado != null && mounted) {
                    setState(() => _aluno = recarregado);
                    widget.onDataChanged();
                    AppFeedback.show(
                      context,
                      'Cartão vinculado com sucesso!',
                      backgroundColor: Colors.green,
                    );
                  }
                } catch (e) {
                  debugPrint('Erro ao vincular/trocar tag: $e');
                  if (mounted) {
                    AppFeedback.show(
                      context,
                      'Erro ao vincular cartão: $e',
                      backgroundColor: Theme.of(context).colorScheme.error,
                    );
                  }
                }
              },
              child: const Text('Salvar Cartão'),
            ),
          ],
        ),
      );
    } finally {
      dialogNfcListener.stop();
      controllerTag.dispose();
    }
  }

  Future<void> _abrirEditorDados() async {
    final nomeCtrl = TextEditingController(text: _aluno.nome);
    final turmaCtrl = TextEditingController(text: _aluno.turma ?? '');
    String? corCrachaSel = _aluno.corCracha;

    try {
      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) {
            final cs = Theme.of(ctx).colorScheme;
            return AlertDialog(
              title: const Text('Editar Dados do Aluno'),
              content: SizedBox(
                width: (MediaQuery.sizeOf(ctx).width * 0.88).clamp(280.0, 380.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                      const SizedBox(height: 16),
                      Text(
                        'Cor do Crachá (usada no Crachá e no Totem)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('Padrão'),
                            selected: corCrachaSel == null,
                            onSelected: (_) =>
                                setDlg(() => corCrachaSel = null),
                          ),
                          for (final entry in AppThemes.crachaColors.entries)
                            Tooltip(
                              message: entry.key[0].toUpperCase() +
                                  entry.key.substring(1),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () =>
                                    setDlg(() => corCrachaSel = entry.key),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: entry.value,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: corCrachaSel == entry.key
                                          ? cs.onSurface
                                          : Colors.transparent,
                                      width: 2.8,
                                    ),
                                  ),
                                  child: corCrachaSel == entry.key
                                      ? const Icon(Icons.check,
                                          size: 16, color: Colors.white)
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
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
                    final atualizado =
                        await widget.repository.atualizarDadosAluno(
                      uid: _aluno.uid,
                      nome: nome,
                      turma: turmaCtrl.text.trim(),
                      corCracha: corCrachaSel,
                      limparCorCracha: corCrachaSel == null,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (atualizado != null && mounted) {
                      setState(() => _aluno = atualizado);
                      widget.onDataChanged();
                    }
                  },
                  child: const Text('Salvar'),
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

  Future<void> _abrirEditorMidia() async {
    String? avatarSelecionado = _aluno.avatarId;
    AvatarConfig configAtual = _aluno.avatarConfig;
    String? fotoBase64Atual = _aluno.fotoBase64;
    bool processandoFoto = false;
    String? erroFoto;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final cs = Theme.of(ctx).colorScheme;
          final screenSize = MediaQuery.sizeOf(ctx);
          final dialogWidth = (screenSize.width * 0.92).clamp(300.0, 680.0);
          final isWide = dialogWidth >= 560;
          final avatarEntries = ImageHelperService.avatares.entries.toList();

          final previewColumn = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ImageHelperService.buildAvatarWidget(
                      fotoBase64: fotoBase64Atual,
                      avatarId: avatarSelecionado,
                      avatarConfig: configAtual,
                      nome: _aluno.nome,
                      size: 92,
                      borderColor: cs.primary,
                    ),
                    if (configAtual.modoExibicao == 'ambos' &&
                        fotoBase64Atual != null &&
                        avatarSelecionado != null) ...[
                      const SizedBox(width: 14),
                      ImageHelperService.buildAvatarWidget(
                        avatarId: avatarSelecionado,
                        avatarConfig: configAtual.copyWith(modoExibicao: 'avatar'),
                        nome: _aluno.nome,
                        size: 64,
                        borderColor: cs.primary,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Modo de exibição no perfil e Totem',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ImageHelperService.modosExibicao.entries.map((m) {
                  return ChoiceChip(
                    label: Text(m.value),
                    selected: configAtual.modoExibicao == m.key,
                    onSelected: (_) => setDlg(() {
                      configAtual = configAtual.copyWith(modoExibicao: m.key);
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: processandoFoto
                          ? null
                          : () async {
                              setDlg(() {
                                processandoFoto = true;
                                erroFoto = null;
                              });
                              try {
                                final result = await FilePicker.pickFiles(
                                  type: FileType.image,
                                  withData: true,
                                );
                                if (result == null || result.files.isEmpty) {
                                  if (ctx.mounted) {
                                    setDlg(() => processandoFoto = false);
                                  }
                                  return;
                                }
                                final file = result.files.first;
                                var bytes = file.bytes;
                                if (bytes == null && file.path != null) {
                                  bytes = await readLocalFileBytes(file.path!);
                                }
                                String? comprimida;
                                if (bytes != null) {
                                  comprimida = await ImageHelperService
                                      .comprimirFotoParaBase64(bytes);
                                }
                                if (!ctx.mounted) return;
                                setDlg(() {
                                  processandoFoto = false;
                                  if (comprimida != null) {
                                    fotoBase64Atual = comprimida;
                                    if (configAtual.modoExibicao == 'avatar') {
                                      configAtual = configAtual.copyWith(
                                          modoExibicao: 'ambos');
                                    }
                                  } else {
                                    erroFoto =
                                        'Não foi possível ler ou comprimir a imagem selecionada.';
                                  }
                                });
                              } catch (e) {
                                if (ctx.mounted) {
                                  setDlg(() {
                                    processandoFoto = false;
                                    erroFoto = 'Erro ao escolher foto: $e';
                                  });
                                }
                              }
                            },
                      icon: processandoFoto
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(fotoBase64Atual != null
                          ? 'Trocar Foto'
                          : 'Escolher Foto'),
                    ),
                  ),
                  if (fotoBase64Atual != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Remover foto',
                      onPressed: () => setDlg(() => fotoBase64Atual = null),
                      icon: Icon(Icons.delete_outline, color: cs.error),
                    ),
                  ],
                ],
              ),
              if (erroFoto != null) ...[
                const SizedBox(height: 6),
                Text(
                  erroFoto!,
                  style: TextStyle(fontSize: 12, color: cs.error),
                ),
              ],
            ],
          );

          Widget buildColorSwatch(MapEntry<String, Color> c, bool isSelected,
              VoidCallback onTap) {
            final label =
                ImageHelperService.avatarPaletteLabels[c.key] ?? c.key;
            final checkColor = c.value.computeLuminance() > 0.55
                ? const Color(0xFF0F172A)
                : Colors.white;
            return Tooltip(
              message: label,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.value,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? cs.onSurface
                          : Theme.of(ctx).dividerColor,
                      width: isSelected ? 2.5 : 1,
                    ),
                  ),
                  child: isSelected
                      ? Icon(Icons.check_rounded, size: 18, color: checkColor)
                      : null,
                ),
              ),
            );
          }

          final customColumn = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Avatar (${avatarEntries.length} animais)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => setDlg(() {
                      avatarSelecionado = ImageHelperService.sortearAvatar();
                    }),
                    icon: const Icon(Icons.casino_outlined, size: 16),
                    label: const Text('Sortear'),
                  ),
                  if (avatarSelecionado != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => setDlg(() => avatarSelecionado = null),
                      child: const Text('Remover'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 186,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 74,
                    mainAxisExtent: 78,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: avatarEntries.length,
                  itemBuilder: (_, idx) {
                    final entry = avatarEntries[idx];
                    final selected = avatarSelecionado == entry.key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setDlg(() => avatarSelecionado = entry.key),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: entry.value.corFundo,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? cs.primary
                                : Theme.of(ctx).dividerColor,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Image.asset(
                                configAtual.formato == 'quadrado'
                                    ? entry.value.squareAssetPath
                                    : entry.value.assetPath,
                                fit: BoxFit.contain,
                                cacheWidth: 96,
                                filterQuality: FilterQuality.low,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.pets_rounded,
                                  size: 22,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.value.nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'Formato',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'circular',
                        label: Text('Circular'),
                      ),
                      ButtonSegment(
                        value: 'quadrado',
                        label: Text('Quadrado'),
                      ),
                    ],
                    selected: {configAtual.formato},
                    onSelectionChanged: (sel) => setDlg(() {
                      configAtual = configAtual.copyWith(formato: sel.first);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Cor do fundo',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Padrão'),
                    selected: configAtual.corFundo == null,
                    onSelected: (_) => setDlg(() {
                      configAtual = configAtual.copyWith(limparCorFundo: true);
                    }),
                  ),
                  for (final c in ImageHelperService.avatarPalette.entries)
                    buildColorSwatch(
                      c,
                      configAtual.corFundo == c.key,
                      () => setDlg(() {
                        configAtual = configAtual.copyWith(corFundo: c.key);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Cor da borda / detalhe',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Padrão'),
                    selected: configAtual.corDetalhe == null,
                    onSelected: (_) => setDlg(() {
                      configAtual =
                          configAtual.copyWith(limparCorDetalhe: true);
                    }),
                  ),
                  for (final c in ImageHelperService.avatarPalette.entries)
                    buildColorSwatch(
                      c,
                      configAtual.corDetalhe == c.key,
                      () => setDlg(() {
                        configAtual = configAtual.copyWith(corDetalhe: c.key);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Adereço',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ImageHelperService.aderecos.entries.map((ad) {
                  return ChoiceChip(
                    label: Text(ad.value),
                    selected: configAtual.adereco == ad.key,
                    onSelected: (_) => setDlg(() {
                      configAtual = configAtual.copyWith(adereco: ad.key);
                    }),
                  );
                }).toList(),
              ),
            ],
          );

          return AlertDialog(
            title: const Text('Foto e Avatar do Aluno'),
            content: SizedBox(
              width: dialogWidth,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: screenSize.height * 0.78,
                ),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 220,
                            child: SingleChildScrollView(child: previewColumn),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: SingleChildScrollView(child: customColumn),
                          ),
                        ],
                      )
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            previewColumn,
                            const SizedBox(height: 14),
                            customColumn,
                          ],
                        ),
                      ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () async {
                  final atualizado =
                      await widget.repository.atualizarMidiaAluno(
                    uid: _aluno.uid,
                    avatarId: avatarSelecionado,
                    avatarConfig: configAtual,
                    fotoBase64: fotoBase64Atual,
                    limparAvatar: avatarSelecionado == null,
                    limparFoto: fotoBase64Atual == null,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (atualizado != null && mounted) {
                    setState(() => _aluno = atualizado);
                    widget.onDataChanged();
                  }
                },
                child: const Text('Salvar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _carregarHistorico() async {
    final list = await widget.repository.listarTransacoesDoAluno(
      _aluno.uid,
      limit: 15,
    );
    if (mounted) {
      setState(() {
        _historico = list;
        _exibindoHistorico = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isManual = (_aluno.tagAtualUid ?? _aluno.uid).startsWith('MANUAL_');

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho do modal
              Row(
                children: [
                  ImageHelperService.buildAvatarWidget(
                    fotoBase64: _aluno.fotoBase64,
                    avatarId: _aluno.avatarId,
                    avatarConfig: _aluno.avatarConfig,
                    nome: _aluno.nome,
                    size: 72,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _aluno.nome,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (_aluno.turma != null && _aluno.turma!.isNotEmpty)
                              _infoTag(context, 'Turma: ${_aluno.turma}'),
                            _infoTag(
                              context,
                              isManual
                                  ? 'Sem cartão'
                                  : 'Cartão: ${_aluno.tagAtualUid ?? _aluno.uid}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              // Gestão de cartão, edição, crachá e mídia no Modo Professor
              if (PinSecurityService.isModoProfessorAtivo.value) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Editar Dados'),
                      onPressed: _abrirEditorDados,
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.badge_outlined, size: 16),
                      label: const Text('Gerar Crachá'),
                      onPressed: () =>
                          CrachaPreviewDialog.show(context, aluno: _aluno),
                    ),
                    TextButton.icon(
                      icon: Icon(
                        isManual ? Icons.add_link : Icons.swap_horiz,
                        size: 16,
                      ),
                      label: Text(
                        isManual ? 'Vincular Cartão' : 'Substituir Cartão',
                      ),
                      onPressed: () =>
                          _dialogVincularOuTrocarTag(ehSubstituicao: !isManual),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.photo_camera_outlined, size: 16),
                      label: const Text('Foto / Avatar'),
                      onPressed: _abrirEditorMidia,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),

              // Card de Saldo
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.stars_rounded,
                          color: cs.onPrimary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SALDO ATUAL',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '${_aluno.saldoTalentos} Talentos',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: cs.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Painel de Recompensas (Modo Professor)
              if (PinSecurityService.isModoProfessorAtivo.value) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Adicionar Talentos',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 380) {
                            return Column(
                              children: [
                                Row(
                                  children: [
                                    _quickAddBtn(
                                      context,
                                      icon: Icons.event_available_rounded,
                                      label: 'Presença',
                                      valorText: '+1',
                                      onTap: _loading
                                          ? null
                                          : () => _adicionarTalentos(
                                                1,
                                                'Presença na Escola Sabatina',
                                              ),
                                    ),
                                    const SizedBox(width: 8),
                                    _quickAddBtn(
                                      context,
                                      icon: Icons.menu_book_rounded,
                                      label: 'Bíblia',
                                      valorText: '+2',
                                      onTap: _loading
                                          ? null
                                          : () => _adicionarTalentos(
                                              2, 'Bíblia / Lição'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    _quickAddBtn(
                                      context,
                                      icon: Icons.fact_check_rounded,
                                      label: 'Lição',
                                      valorText: '+5',
                                      onTap: _loading
                                          ? null
                                          : () => _adicionarTalentos(
                                              5, 'Lição Completa'),
                                    ),
                                    const SizedBox(width: 8),
                                    _quickAddBtn(
                                      context,
                                      icon: Icons.workspace_premium_rounded,
                                      label: 'Especial',
                                      valorText: '+10',
                                      onTap: _loading
                                          ? null
                                          : () => _adicionarTalentos(
                                              10, 'Atividade Especial'),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              _quickAddBtn(
                                context,
                                icon: Icons.event_available_rounded,
                                label: 'Presença',
                                valorText: '+1',
                                onTap: _loading
                                    ? null
                                    : () => _adicionarTalentos(
                                          1,
                                          'Presença na Escola Sabatina',
                                        ),
                              ),
                              const SizedBox(width: 8),
                              _quickAddBtn(
                                context,
                                icon: Icons.menu_book_rounded,
                                label: 'Bíblia',
                                valorText: '+2',
                                onTap: _loading
                                    ? null
                                    : () => _adicionarTalentos(
                                        2, 'Bíblia / Lição'),
                              ),
                              const SizedBox(width: 8),
                              _quickAddBtn(
                                context,
                                icon: Icons.fact_check_rounded,
                                label: 'Lição',
                                valorText: '+5',
                                onTap: _loading
                                    ? null
                                    : () => _adicionarTalentos(
                                        5, 'Lição Completa'),
                              ),
                              const SizedBox(width: 8),
                              _quickAddBtn(
                                context,
                                icon: Icons.workspace_premium_rounded,
                                label: 'Especial',
                                valorText: '+10',
                                onTap: _loading
                                    ? null
                                    : () => _adicionarTalentos(
                                        10, 'Atividade Especial'),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.tune, size: 16),
                        label: const Text('Outro valor'),
                        onPressed: _loading ? null : _abrirAjusteLivre,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Histórico
              OutlinedButton.icon(
                icon: Icon(
                  _exibindoHistorico
                      ? Icons.keyboard_arrow_up
                      : Icons.history_rounded,
                  size: 18,
                ),
                label: Text(
                  _exibindoHistorico ? 'Ocultar Histórico' : 'Ver Histórico',
                ),
                onPressed: () {
                  if (_exibindoHistorico) {
                    setState(() => _exibindoHistorico = false);
                  } else {
                    _carregarHistorico();
                  }
                },
              ),

              if (_exibindoHistorico) ...[
                const SizedBox(height: 10),
                if (_historico == null)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_historico!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'Nenhuma movimentação ainda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _historico!.length,
                      itemBuilder: (ctx, i) {
                        final t = _historico![i];
                        final ehEntrada = t.tipo == 'ENTRADA';
                        final cor = ehEntrada ? Colors.green : cs.error;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                ehEntrada
                                    ? Icons.add_circle_outline
                                    : Icons.remove_circle_outline,
                                size: 18,
                                color: cor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.motivo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                              Text(
                                '${ehEntrada ? '+' : '-'}${t.quantidade} T',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: cor,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTag(BuildContext context, String text) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _quickAddBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String valorText,
    required VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: cs.surface,
          foregroundColor: cs.onSurface,
          side: BorderSide(color: cs.primary.withValues(alpha: 0.45), width: 1.2),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              valorText,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: cs.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
