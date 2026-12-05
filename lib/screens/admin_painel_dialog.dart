import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/talentos_repository.dart';
import '../services/app_feedback.dart';
import '../services/firestore_sync_service.dart';
import '../services/pin_security_service.dart';
import '../services/sound_service.dart';
import '../theme/app_themes.dart';
import '../theme/totem_skins/totem_animation.dart';
import '../theme/totem_skins/totem_skin.dart';
import '../widgets/pin_auth_dialog.dart';

class AdminPainelDialog extends StatefulWidget {
  final TalentosRepository repository;
  final VoidCallback? onDataChanged;

  const AdminPainelDialog({
    super.key,
    required this.repository,
    this.onDataChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required TalentosRepository repository,
    VoidCallback? onDataChanged,
    VoidCallback? onDadosAtualizados,
  }) async {
    final callback = onDataChanged ?? onDadosAtualizados;
    // Se a sessão do professor já estiver destravada, abre direto sem repetir PIN
    if (!PinSecurityService.isModoProfessorAtivo.value) {
      final autorizado = await PinAuthDialog.solicitarPin(
        context,
        titulo: 'Painel Administrativo',
        subtitulo: 'Digite o PIN para acessar a sincronização e ajustes',
      );
      if (!autorizado || !context.mounted) return;
      PinSecurityService.isModoProfessorAtivo.value = true;
    }

    if (context.mounted) {
      await showDialog(
        context: context,
        builder: (_) => AdminPainelDialog(
          repository: repository,
          onDataChanged: callback,
        ),
      );
    }
  }

  @override
  State<AdminPainelDialog> createState() => _AdminPainelDialogState();
}

class _AdminPainelDialogState extends State<AdminPainelDialog> {
  FirestoreSyncService? _syncService;
  int _pendentes = 0;
  bool _conectado = false;
  bool _testandoConexao = true;
  bool _sincronizando = false;
  SyncResult? _ultimoResultado;

  @override
  void initState() {
    super.initState();
    _inicializar();
  }

  Future<void> _inicializar() async {
    final service = await FirestoreSyncService.getInstance();
    final totalPendentes =
        await widget.repository.contarTotalPendentesSincronizacao();

    if (mounted) {
      setState(() {
        _syncService = service;
        _pendentes = totalPendentes;
      });
    }

    await _verificarConexao();
  }

  Future<void> _verificarConexao() async {
    if (_syncService == null) return;
    setState(() => _testandoConexao = true);

    final ok = await _syncService!.testarConexao();
    final totalPendentes =
        await widget.repository.contarTotalPendentesSincronizacao();

    if (mounted) {
      setState(() {
        _conectado = ok;
        _pendentes = totalPendentes;
        _testandoConexao = false;
      });
    }
  }

  Future<void> _executarSincronizacao() async {
    if (_syncService == null || _sincronizando) return;

    setState(() {
      _sincronizando = true;
      _ultimoResultado = null;
    });

    final resultado = await _syncService!.sincronizarTudo(widget.repository);
    final totalPendentes =
        await widget.repository.contarTotalPendentesSincronizacao();

    if (mounted) {
      setState(() {
        _sincronizando = false;
        _ultimoResultado = resultado;
        _pendentes = totalPendentes;
        _conectado = resultado.sucesso;
      });

      widget.onDataChanged?.call();
    }
  }

  Future<void> _abrirHistoricoOperacoes() async {
    String filtroTipo = 'TODAS'; // TODAS | ENTRADA | SAIDA
    final operacoes =
        await widget.repository.listarHistoricoOperacoes(limit: 120);
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final theme = Theme.of(ctx);
          final cs = theme.colorScheme;
          final filtradas = filtroTipo == 'TODAS'
              ? operacoes
              : operacoes
                  .where((op) => op.transacao.tipo == filtroTipo)
                  .toList();

          return AlertDialog(
            title: const Text('Histórico de Operações'),
            content: SizedBox(
              width: 520,
              height: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 'TODAS',
                        label: Text('Todas (${operacoes.length})'),
                      ),
                      const ButtonSegment(
                        value: 'ENTRADA',
                        label: Text('Entradas'),
                      ),
                      const ButtonSegment(
                        value: 'SAIDA',
                        label: Text('Saídas'),
                      ),
                    ],
                    selected: {filtroTipo},
                    onSelectionChanged: (sel) =>
                        setDlg(() => filtroTipo = sel.first),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtradas.isEmpty
                        ? Center(
                            child: Text(
                              'Nenhuma operação registrada ainda.',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtradas.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final item = filtradas[i];
                              final t = item.transacao;
                              final ehEntrada = t.tipo == 'ENTRADA';
                              final cor = ehEntrada ? Colors.green : cs.error;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: cs.surfaceContainerHighest
                                      .withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: theme.dividerColor),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      ehEntrada
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      size: 20,
                                      color: cor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.alunoNome,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: cs.onSurface,
                                            ),
                                          ),
                                          Text(
                                            '${t.motivo} • ${t.operador}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                          Text(
                                            _formatarDataHora(t.createdAt),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${ehEntrada ? '+' : '-'}${t.quantidade} T',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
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
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _abrirGestaoArquivamento() async {
    bool verArquivados = false;
    List<AlunoModel> todos =
        await widget.repository.listarAlunos(apenasAtivos: false);
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final cs = Theme.of(ctx).colorScheme;
          final filtrados =
              todos.where((a) => a.ativo != verArquivados).toList();

          return AlertDialog(
            title: const Text('Arquivar / Reativar Alunos'),
            content: SizedBox(
              width: 440,
              height: 400,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(
                          'Ativos (${todos.where((a) => a.ativo).length})',
                        ),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          'Arquivados (${todos.where((a) => !a.ativo).length})',
                        ),
                      ),
                    ],
                    selected: {verArquivados},
                    onSelectionChanged: (sel) =>
                        setDlg(() => verArquivados = sel.first),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtrados.isEmpty
                        ? Center(
                            child: Text(
                              verArquivados
                                  ? 'Nenhum aluno arquivado.'
                                  : 'Nenhum aluno ativo.',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtrados.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final aluno = filtrados[i];
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: Theme.of(ctx).dividerColor,
                                  ),
                                ),
                                title: Text(
                                  aluno.nome,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${aluno.turma ?? "Sem turma"} • ${aluno.saldoTalentos} T',
                                ),
                                trailing: OutlinedButton(
                                  onPressed: () async {
                                    await widget.repository.definirAlunoAtivo(
                                      aluno.uid,
                                      !aluno.ativo,
                                    );
                                    final recarregados = await widget.repository
                                        .listarAlunos(apenasAtivos: false);
                                    widget.onDataChanged?.call();
                                    if (ctx.mounted) {
                                      setDlg(() => todos = recarregados);
                                    }
                                  },
                                  child: Text(
                                    aluno.ativo ? 'Arquivar' : 'Reativar',
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatarDataHora(String? iso) {
    if (iso == null || iso.isEmpty) return 'Nunca sincronizado';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final dia = dt.day.toString().padLeft(2, '0');
      final mes = dt.month.toString().padLeft(2, '0');
      final hora = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$dia/$mes/${dt.year} às $hora:$min';
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.tune_rounded, color: cs.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Painel Administrativo',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'Sincronização, aparência, Totem e segurança',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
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
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Status Firebase + Pendentes
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatusCard(
                              context: context,
                              titulo: 'STATUS FIREBASE',
                              conteudo: _testandoConexao
                                  ? 'Verificando...'
                                  : (!kIsWeb &&
                                          defaultTargetPlatform ==
                                              TargetPlatform.linux)
                                      ? 'SQLite Local (Linux)'
                                      : (_conectado
                                          ? 'Conectado (Nuvem)'
                                          : 'Cache Local Ativo'),
                              cor: _conectado ? Colors.green : cs.primary,
                              icone: _conectado
                                  ? Icons.cloud_done_outlined
                                  : Icons.cloud_queue_outlined,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatusCard(
                              context: context,
                              titulo: 'PENDENTES LOCAL',
                              conteudo: '$_pendentes registro(s)',
                              cor: _pendentes > 0 ? Colors.amber.shade700 : Colors.green,
                              icone: Icons.pending_actions_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Projeto Firebase + Botão sincronizar
                      _sectionBox(
                        context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.cloud_sync_outlined,
                                    size: 20, color: cs.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Projeto: talentos-f34f3',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                      Text(
                                        'Última sincronização: ${_formatarDataHora(_syncService?.ultimaSincronizacao)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Verificar conexão',
                                  icon: Icon(Icons.refresh,
                                      size: 20, color: cs.onSurfaceVariant),
                                  onPressed:
                                      _testandoConexao ? null : _verificarConexao,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: (_sincronizando || _syncService == null)
                                  ? null
                                  : _executarSincronizacao,
                              icon: _sincronizando
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 18),
                              label: Text(
                                _sincronizando
                                    ? 'Sincronizando com Firebase...'
                                    : 'Sincronizar com Firebase',
                              ),
                            ),
                            if (_ultimoResultado != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: (_ultimoResultado!.sucesso
                                          ? Colors.green
                                          : cs.error)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _ultimoResultado!.sucesso
                                        ? Colors.green
                                        : cs.error,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _ultimoResultado!.sucesso
                                          ? Icons.check_circle_outline
                                          : Icons.error_outline,
                                      color: _ultimoResultado!.sucesso
                                          ? Colors.green
                                          : cs.error,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _ultimoResultado!.mensagem,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                          color: _ultimoResultado!.sucesso
                                              ? Colors.green
                                              : cs.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 2. Tema do Totem & Sons
                      _sectionBox(
                        context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.tv_rounded,
                                    color: cs.primary, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Tema do Totem & Sons',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ValueListenableBuilder<TotemSkinId>(
                              valueListenable: TotemSkinController.instance,
                              builder: (context, currentSkin, _) {
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: TotemSkinId.values.map((skin) {
                                    return ChoiceChip(
                                      avatar: Icon(skin.icon, size: 16),
                                      label: Text(skin.label),
                                      selected: skin == currentSkin,
                                      onSelected: (_) =>
                                          TotemSkinController.instance
                                              .setSkin(skin),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Animação de Revelação do Totem',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ValueListenableBuilder<SaldoAnimacaoVariant?>(
                              valueListenable: TotemAnimationController.instance,
                              builder: (context, currentVariant, _) {
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ChoiceChip(
                                      avatar: const Icon(Icons.shuffle_rounded,
                                          size: 16),
                                      label: const Text('Aleatório'),
                                      selected: currentVariant == null,
                                      onSelected: (_) =>
                                          TotemAnimationController.instance
                                              .setVariant(null),
                                    ),
                                    ...SaldoAnimacaoVariant.values.map((v) {
                                      return ChoiceChip(
                                        avatar: Icon(v.icon, size: 16),
                                        label: Text(v.label),
                                        selected: v == currentVariant,
                                        onSelected: (_) =>
                                            TotemAnimationController.instance
                                                .setVariant(v),
                                      );
                                    }),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 6),
                            ValueListenableBuilder<bool>(
                              valueListenable:
                                  SoundService.instance.isMutedNotifier,
                              builder: (context, isMuted, _) {
                                return SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    'Mutar sons do Totem',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  value: isMuted,
                                  onChanged: (val) =>
                                      SoundService.instance.setMuted(val),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3. Aparência da Área do Professor (Claro/Escuro + Cor de Destaque)
                      _sectionBox(
                        context,
                        child: ValueListenableBuilder<AppThemeConfig>(
                          valueListenable: ThemeController.instance,
                          builder: (context, cfg, _) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.palette_outlined,
                                        color: cs.primary, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Aparência da Área do Professor',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SegmentedButton<bool>(
                                  showSelectedIcon: false,
                                  segments: const [
                                    ButtonSegment<bool>(
                                      value: false,
                                      icon: Icon(Icons.light_mode_outlined,
                                          size: 16),
                                      label: Text('Claro'),
                                    ),
                                    ButtonSegment<bool>(
                                      value: true,
                                      icon: Icon(Icons.dark_mode_outlined,
                                          size: 16),
                                      label: Text('Escuro'),
                                    ),
                                  ],
                                  selected: {cfg.isDark},
                                  onSelectionChanged: (sel) =>
                                      ThemeController.instance
                                          .setDarkMode(sel.first),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Cor de destaque',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: AppAccentColor.values.map((acc) {
                                    final selected = cfg.accent == acc;
                                    return ChoiceChip(
                                      avatar: CircleAvatar(
                                        radius: 7,
                                        backgroundColor: acc.color,
                                      ),
                                      label: Text(acc.label),
                                      selected: selected,
                                      onSelected: (_) =>
                                          ThemeController.instance
                                              .setAccent(acc),
                                    );
                                  }).toList(),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4. Segurança: Alterar PIN
                      _sectionBox(
                        context,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.pin_outlined,
                                  color: cs.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PIN do Professor / Admin',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  Text(
                                    'Altere a senha numérica de 4 dígitos',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  PinAuthDialog.abrirAlteracaoDePin(context),
                              child: const Text('Alterar PIN'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4.4 Histórico de Operações (auditoria do Admin)
                      _sectionBox(
                        context,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.receipt_long_outlined,
                                  color: cs.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Histórico de Operações',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  Text(
                                    'Consulte entradas, saídas, compras e ajustes realizados',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _abrirHistoricoOperacoes,
                              child: const Text('Ver Histórico'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4.5 Arquivar / Reativar Alunos (exclusivo do Admin)
                      _sectionBox(
                        context,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: cs.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.archive_outlined,
                                  color: cs.primary, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Arquivar / Reativar Alunos',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  Text(
                                    'Oculte ou recupere cadastros preservando o saldo e histórico',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _abrirGestaoArquivamento,
                              child: const Text('Gerenciar'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 5. Modo Sandbox
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: widget.repository.isSandboxMode
                              ? Colors.orange.withValues(alpha: 0.12)
                              : cs.surfaceContainerHighest.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: widget.repository.isSandboxMode
                                ? Colors.orange
                                : theme.dividerColor,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.science_outlined,
                                    color: Colors.orange, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Modo Demonstração (Sandbox)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: widget.repository.isSandboxMode,
                                  activeTrackColor: Colors.orange,
                                  onChanged: (val) {
                                    setState(() {
                                      widget.repository.setSandboxMode(val);
                                    });
                                    widget.onDataChanged?.call();
                                  },
                                ),
                              ],
                            ),
                            Text(
                              'Executa o app em memória isolada sem salvar alterações no banco de dados.',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (widget.repository.isSandboxMode) ...[
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.orange.shade800,
                                ),
                                onPressed: () {
                                  widget.repository.gerarDadosDemonstracao();
                                  widget.onDataChanged?.call();
                                  AppFeedback.show(
                                    context,
                                    '5 crianças e 6 produtos fictícios carregados no Sandbox!',
                                    backgroundColor: Colors.orange,
                                    groupKey: 'sandbox_demo',
                                  );
                                },
                                icon: const Icon(Icons.auto_awesome, size: 16),
                                label: const Text('Gerar Dados de Demonstração'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionBox(BuildContext context, {required Widget child}) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: child,
    );
  }

  Widget _buildStatusCard({
    required BuildContext context,
    required String titulo,
    required String conteudo,
    required Color cor,
    required IconData icone,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: cs.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icone, color: cor, size: 18),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            conteudo,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }
}
