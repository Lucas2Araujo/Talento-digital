import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../database/models.dart';
import '../database/platform_io_helper.dart';
import '../services/cracha_export_service.dart';
import '../services/image_helper_service.dart';
import '../theme/app_themes.dart';

/// Pré-visualização e exportação do crachá do aluno em PNG ou PDF.
class CrachaPreviewDialog extends StatefulWidget {
  final AlunoModel aluno;

  const CrachaPreviewDialog({super.key, required this.aluno});

  static Future<void> show(BuildContext context, {required AlunoModel aluno}) {
    return showDialog(
      context: context,
      builder: (_) => CrachaPreviewDialog(aluno: aluno),
    );
  }

  @override
  State<CrachaPreviewDialog> createState() => _CrachaPreviewDialogState();
}

class _CrachaPreviewDialogState extends State<CrachaPreviewDialog> {
  final GlobalKey _crachaKey = GlobalKey();
  bool _exportando = false;

  String _nomeArquivoSeguro(String ext) {
    final base = widget.aluno.nome
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'cracha_${base.isEmpty ? 'aluno' : base}.$ext';
  }

  Future<void> _exportar({required bool comoPdf}) async {
    setState(() => _exportando = true);
    try {
      final capturado = await CrachaExportService.capturarCracha(
        _crachaKey,
        pixelRatio: comoPdf ? 2.5 : 3.0,
      );
      if (capturado == null) {
        throw StateError('Não foi possível renderizar o crachá.');
      }

      final ext = comoPdf ? 'pdf' : 'png';
      final bytes = comoPdf
          ? CrachaExportService.gerarPdfDeRgba(
              rgbaBytes: capturado.rgbaBytes,
              width: capturado.width,
              height: capturado.height,
            )
          : capturado.pngBytes;

      final fileName = _nomeArquivoSeguro(ext);

      if (kIsWeb) {
        await FilePicker.saveFile(
          dialogTitle: 'Salvar Crachá ($ext)',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: [ext],
          bytes: bytes,
        );
      } else {
        final outputPath = await FilePicker.saveFile(
          dialogTitle: 'Salvar Crachá (${ext.toUpperCase()})',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: [ext],
          bytes: bytes,
        );
        if (outputPath == null) {
          if (mounted) setState(() => _exportando = false);
          return;
        }
        final finalPath =
            outputPath.toLowerCase().endsWith('.$ext') ? outputPath : '$outputPath.$ext';
        await writeLocalFileBytes(finalPath, bytes);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Crachá salvo em ${ext.toUpperCase()} com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Erro ao exportar crachá: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao exportar crachá: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final corCracha =
        AppThemes.resolveCrachaColor(widget.aluno.corCracha) ?? cs.primary;
    final tagExibicao = (widget.aluno.tagAtualUid ?? widget.aluno.uid)
            .startsWith('MANUAL_')
        ? 'Sem cartão físico'
        : (widget.aluno.tagAtualUid ?? widget.aluno.uid);

    return AlertDialog(
      title: const Text('Gerar Crachá'),
      content: SizedBox(
        width: (MediaQuery.sizeOf(context).width * 0.88).clamp(260.0, 340.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cartão do Crachá pronto para captura PNG / PDF
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                key: _crachaKey,
                child: Container(
                  width: 300,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: corCracha, width: 3.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Faixa superior com a cor do crachá
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        color: corCracha,
                        child: const Column(
                          children: [
                            Text(
                              'TALENTO DIGITAL',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.6,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'IASD Recanto',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                        child: Column(
                          children: [
                            ImageHelperService.buildAvatarWidget(
                              fotoBase64: widget.aluno.fotoBase64,
                              avatarId: widget.aluno.avatarId,
                              avatarConfig: widget.aluno.avatarConfig,
                              nome: widget.aluno.nome,
                              size: 110,
                              borderWidth: 3.5,
                              borderColor: corCracha,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              widget.aluno.nome,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (widget.aluno.turma != null &&
                                widget.aluno.turma!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 5),
                                decoration: BoxDecoration(
                                  color: corCracha.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  widget.aluno.turma!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: corCracha,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                tagExibicao,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
              const SizedBox(height: 14),
              Text(
                'Salve o crachá em PNG (imagem) ou PDF pronto para impressão.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _exportando ? null : () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
        OutlinedButton.icon(
          onPressed: _exportando ? null : () => _exportar(comoPdf: false),
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('Salvar PNG'),
        ),
        FilledButton.icon(
          onPressed: _exportando ? null : () => _exportar(comoPdf: true),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('Salvar PDF'),
        ),
      ],
    );
  }
}
