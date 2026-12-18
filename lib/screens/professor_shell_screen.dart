import 'package:flutter/material.dart';
import '../database/talentos_repository.dart';
import '../services/firestore_sync_service.dart';
import '../services/pin_security_service.dart';
import '../theme/app_themes.dart';
import 'admin_painel_dialog.dart';
import 'alunos_screen.dart';
import 'feirinha_pdv_screen.dart';

/// Shell unificado da Área do Professor:
/// - Abas integradas: Alunos | Cantinho da Alegria
/// - Botão fixo "Modo Totem" para voltar à tela zero-touch e trancar a sessão
/// - Apenas a aba ativa fica montada, garantindo pilha LIFO de NFC sempre limpa
class ProfessorShellScreen extends StatefulWidget {
  final TalentosRepository repository;
  final String? tagPendente;
  final int initialTab;

  const ProfessorShellScreen({
    super.key,
    required this.repository,
    this.tagPendente,
    this.initialTab = 0,
  });

  @override
  State<ProfessorShellScreen> createState() => _ProfessorShellScreenState();
}

class _ProfessorShellScreenState extends State<ProfessorShellScreen> {
  late int _tabIndex;
  String? _tagPendente;
  int _refreshNonce = 0;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _tagPendente = widget.tagPendente;
  }

  void _voltarParaTotem() {
    PinSecurityService.isModoProfessorAtivo.value = false;
    Navigator.of(context).pop();
  }

  void _selecionarAba(int index) {
    if (_tabIndex == index) return;
    setState(() {
      _tabIndex = index;
      _tagPendente = null;
    });
  }

  Future<void> _abrirPainelAdmin() async {
    await AdminPainelDialog.show(
      context,
      repository: widget.repository,
      onDataChanged: () {
        if (mounted) {
          setState(() => _refreshNonce++);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 760;
    final isCompact = screenWidth < 480;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          PinSecurityService.isModoProfessorAtivo.value = false;
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              // Banner Sandbox (quando ativo)
              if (widget.repository.isSandboxMode)
                Container(
                  width: double.infinity,
                  color: Colors.orange.shade800,
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.science_outlined, color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'MODO DEMONSTRAÇÃO / TESTES ATIVO (Dados em memória)',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

              // Cabeçalho Sóbrio Unificado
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
                  runSpacing: 10,
                  children: [
                    // Identidade
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Icon(
                            Icons.stars_rounded,
                            color: cs.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Talento Digital',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),

                    // Troca de Aba Integrada: Alunos | Cantinho da Alegria
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: [
                        const ButtonSegment<int>(
                          value: 0,
                          icon: Icon(Icons.groups_rounded, size: 18),
                          label: Text('Alunos'),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          icon: const Icon(Icons.storefront_rounded, size: 18),
                          label: Text(isCompact ? 'Cantinho' : 'Cantinho da Alegria'),
                        ),
                      ],
                      selected: {_tabIndex},
                      onSelectionChanged: (sel) => _selecionarAba(sel.first),
                    ),

                    // Ações do Professor: Sync, Tema, Admin e Voltar ao Modo Totem
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<AutoSyncStatus>(
                          valueListenable: AutoSyncController.instance,
                          builder: (_, status, _) {
                            final (icon, color, tooltip) = switch (status) {
                              AutoSyncStatus.synced => (
                                  Icons.cloud_done_outlined,
                                  Colors.green,
                                  'Sincronizado com Firebase (toque para atualizar)',
                                ),
                              AutoSyncStatus.pending => (
                                  Icons.cloud_upload_outlined,
                                  Colors.amber.shade700,
                                  'Registros pendentes (toque para sincronizar)',
                                ),
                              AutoSyncStatus.syncing => (
                                  Icons.sync_rounded,
                                  cs.primary,
                                  'Sincronizando...',
                                ),
                              AutoSyncStatus.offline => (
                                  Icons.cloud_off_outlined,
                                  cs.onSurfaceVariant,
                                  'Offline / cache local ativo (toque para tentar sincronizar)',
                                ),
                            };
                            return IconButton(
                              tooltip: tooltip,
                              onPressed: status == AutoSyncStatus.syncing
                                  ? null
                                  : () async {
                                      await AutoSyncController.instance
                                          .syncNow(widget.repository);
                                      if (mounted) {
                                        setState(() => _refreshNonce++);
                                      }
                                    },
                              icon: status == AutoSyncStatus.syncing
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: cs.primary,
                                      ),
                                    )
                                  : Icon(icon, color: color, size: 22),
                            );
                          },
                        ),
                        ValueListenableBuilder<AppThemeConfig>(
                          valueListenable: ThemeController.instance,
                          builder: (_, cfg, _) => IconButton(
                            tooltip: cfg.isDark ? 'Mudar para Modo Claro' : 'Mudar para Modo Escuro',
                            onPressed: () => ThemeController.instance.toggleDarkMode(),
                            icon: Icon(
                              cfg.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Painel Administrativo',
                          onPressed: _abrirPainelAdmin,
                          icon: Icon(
                            Icons.settings_outlined,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 4),
                        FilledButton.tonalIcon(
                          onPressed: _voltarParaTotem,
                          icon: const Icon(Icons.nfc_rounded, size: 18),
                          label: Text(isWide ? 'Modo Totem' : 'Totem'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Conteúdo da aba ativa (apenas 1 montada por vez = NFC LIFO limpo)
              Expanded(
                child: _tabIndex == 0
                    ? AlunosScreen(
                        key: ValueKey('alunos_$_refreshNonce'),
                        repository: widget.repository,
                        tagPendente: _tagPendente,
                        embedded: true,
                      )
                    : FeirinhaPdvScreen(
                        key: ValueKey('cantinho_$_refreshNonce'),
                        repository: widget.repository,
                        embedded: true,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
