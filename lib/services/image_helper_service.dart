import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../database/models.dart';

typedef AvatarInfo = ({
  String nome,
  String assetPath,
  String squareAssetPath,
  Color corFundo,
});

class ImageHelperService {
  /// Limite máximo seguro (~48 KB em bytes / ~65 KB em Base64) para manter
  /// documentos leves no Firestore e baixo uso de RAM em hardware modesto.
  static const int maxFotoBase64Length = 65000;
  static const int defaultFotoMaxDim = 144;

  /// Paleta leve para customização de cor de fundo e cor de detalhe/borda do avatar.
  static const Map<String, Color> avatarPalette = {
    'azul': Color(0xFF38BDF8),
    'verde': Color(0xFF4ADE80),
    'amarelo': Color(0xFFFACC15),
    'laranja': Color(0xFFFB923C),
    'rosa': Color(0xFFF472B6),
    'roxo': Color(0xFFA78BFA),
    'ardosia': Color(0xFF64748B),
  };

  /// Adereços vetoriais leves disponíveis para o avatar.
  static const Map<String, String> aderecos = {
    'nenhum': 'Nenhum',
    'oculos': 'Óculos',
    'chapeu': 'Chapéu',
    'coroa': 'Coroa',
    'estrela': 'Estrela',
    'laco': 'Laço',
  };

  /// Modos de exibição entre foto e avatar.
  static const Map<String, String> modosExibicao = {
    'ambos': 'Foto + Selo',
    'avatar': 'Só Avatar',
    'foto': 'Só Foto',
    'aleatorio': 'Aleatório',
  };

  static Color? resolvePaletteColor(String? key) {
    if (key == null) return null;
    return avatarPalette[key];
  }

  /// Catálogo completo dos 30 animais cartunescos (Kenney Animal Pack Remastered - CC0).
  static const Map<String, AvatarInfo> avatares = {
    'bear': (nome: 'Urso', assetPath: 'assets/avatars/bear.png', squareAssetPath: 'assets/avatars_square/bear.png', corFundo: Color(0xFFD7CCC8)),
    'buffalo': (nome: 'Búfalo', assetPath: 'assets/avatars/buffalo.png', squareAssetPath: 'assets/avatars_square/buffalo.png', corFundo: Color(0xFFEFEBE9)),
    'chick': (nome: 'Pintinho', assetPath: 'assets/avatars/chick.png', squareAssetPath: 'assets/avatars_square/chick.png', corFundo: Color(0xFFFFF9C4)),
    'chicken': (nome: 'Galinha', assetPath: 'assets/avatars/chicken.png', squareAssetPath: 'assets/avatars_square/chicken.png', corFundo: Color(0xFFFFF3E0)),
    'cow': (nome: 'Vaquinha', assetPath: 'assets/avatars/cow.png', squareAssetPath: 'assets/avatars_square/cow.png', corFundo: Color(0xFFF1F5F9)),
    'crocodile': (nome: 'Crocodilo', assetPath: 'assets/avatars/crocodile.png', squareAssetPath: 'assets/avatars_square/crocodile.png', corFundo: Color(0xFFDCFCE7)),
    'dog': (nome: 'Cachorrinho', assetPath: 'assets/avatars/dog.png', squareAssetPath: 'assets/avatars_square/dog.png', corFundo: Color(0xFFFFE0B2)),
    'duck': (nome: 'Patinho', assetPath: 'assets/avatars/duck.png', squareAssetPath: 'assets/avatars_square/duck.png', corFundo: Color(0xFFE0F2FE)),
    'elephant': (nome: 'Elefante', assetPath: 'assets/avatars/elephant.png', squareAssetPath: 'assets/avatars_square/elephant.png', corFundo: Color(0xFFE2E8F0)),
    'frog': (nome: 'Sapinho', assetPath: 'assets/avatars/frog.png', squareAssetPath: 'assets/avatars_square/frog.png', corFundo: Color(0xFFDCFCE7)),
    'giraffe': (nome: 'Girafa', assetPath: 'assets/avatars/giraffe.png', squareAssetPath: 'assets/avatars_square/giraffe.png', corFundo: Color(0xFFFEF3C7)),
    'goat': (nome: 'Cabrinha', assetPath: 'assets/avatars/goat.png', squareAssetPath: 'assets/avatars_square/goat.png', corFundo: Color(0xFFF3F4F6)),
    'gorilla': (nome: 'Gorila', assetPath: 'assets/avatars/gorilla.png', squareAssetPath: 'assets/avatars_square/gorilla.png', corFundo: Color(0xFFE5E7EB)),
    'hippo': (nome: 'Hipopótamo', assetPath: 'assets/avatars/hippo.png', squareAssetPath: 'assets/avatars_square/hippo.png', corFundo: Color(0xFFEDE9FE)),
    'horse': (nome: 'Cavalinho', assetPath: 'assets/avatars/horse.png', squareAssetPath: 'assets/avatars_square/horse.png', corFundo: Color(0xFFFFEDD5)),
    'monkey': (nome: 'Macaquinho', assetPath: 'assets/avatars/monkey.png', squareAssetPath: 'assets/avatars_square/monkey.png', corFundo: Color(0xFFFEF3C7)),
    'moose': (nome: 'Alce', assetPath: 'assets/avatars/moose.png', squareAssetPath: 'assets/avatars_square/moose.png', corFundo: Color(0xFFFFE4E6)),
    'narwhal': (nome: 'Narval', assetPath: 'assets/avatars/narwhal.png', squareAssetPath: 'assets/avatars_square/narwhal.png', corFundo: Color(0xFFE0F2FE)),
    'owl': (nome: 'Coruja', assetPath: 'assets/avatars/owl.png', squareAssetPath: 'assets/avatars_square/owl.png', corFundo: Color(0xFFFEF9C3)),
    'panda': (nome: 'Panda', assetPath: 'assets/avatars/panda.png', squareAssetPath: 'assets/avatars_square/panda.png', corFundo: Color(0xFFF1F5F9)),
    'parrot': (nome: 'Papagaio', assetPath: 'assets/avatars/parrot.png', squareAssetPath: 'assets/avatars_square/parrot.png', corFundo: Color(0xFFFEE2E2)),
    'penguin': (nome: 'Pinguim', assetPath: 'assets/avatars/penguin.png', squareAssetPath: 'assets/avatars_square/penguin.png', corFundo: Color(0xFFE0F2FE)),
    'pig': (nome: 'Porquinho', assetPath: 'assets/avatars/pig.png', squareAssetPath: 'assets/avatars_square/pig.png', corFundo: Color(0xFFFCE7F3)),
    'rabbit': (nome: 'Coelhinho', assetPath: 'assets/avatars/rabbit.png', squareAssetPath: 'assets/avatars_square/rabbit.png', corFundo: Color(0xFFFCE7F3)),
    'rhino': (nome: 'Rinoceronte', assetPath: 'assets/avatars/rhino.png', squareAssetPath: 'assets/avatars_square/rhino.png', corFundo: Color(0xFFE2E8F0)),
    'sloth': (nome: 'Preguiça', assetPath: 'assets/avatars/sloth.png', squareAssetPath: 'assets/avatars_square/sloth.png', corFundo: Color(0xFFECFCCB)),
    'snake': (nome: 'Cobrinha', assetPath: 'assets/avatars/snake.png', squareAssetPath: 'assets/avatars_square/snake.png', corFundo: Color(0xFFDCFCE7)),
    'walrus': (nome: 'Morsa', assetPath: 'assets/avatars/walrus.png', squareAssetPath: 'assets/avatars_square/walrus.png', corFundo: Color(0xFFE0E7FF)),
    'whale': (nome: 'Baleia', assetPath: 'assets/avatars/whale.png', squareAssetPath: 'assets/avatars_square/whale.png', corFundo: Color(0xFFDBEAFE)),
    'zebra': (nome: 'Zebra', assetPath: 'assets/avatars/zebra.png', squareAssetPath: 'assets/avatars_square/zebra.png', corFundo: Color(0xFFF3F4F6)),
  };

  /// Mapeamento de retrocompatibilidade para IDs salvos em versões anteriores.
  static const Map<String, String> _legacyAvatarAliases = {
    'leao': 'monkey',
    'ovelha': 'goat',
    'aguia': 'owl',
    'urso': 'bear',
    'raposa': 'dog',
  };

  static AvatarInfo? resolveAvatar(String? avatarId) {
    if (avatarId == null || avatarId.isEmpty) return null;
    final key = _legacyAvatarAliases[avatarId] ?? avatarId;
    return avatares[key];
  }

  static const Map<String, ({String nome, String emoji, Color corFundo})> iconesProduto = {
    'brinquedo': (nome: 'Brinquedo', emoji: '🧸', corFundo: Color(0xFFFFECB3)),
    'lanche': (nome: 'Lanchinho', emoji: '🥪', corFundo: Color(0xFFFFCCBC)),
    'material': (nome: 'Material Escolar', emoji: '✏️', corFundo: Color(0xFFC8E6C9)),
    'biblia': (nome: 'Bíblia / Livro', emoji: '📖', corFundo: Color(0xFFBBDEFB)),
    'doce': (nome: 'Guloseima', emoji: '🍬', corFundo: Color(0xFFF8BBD0)),
    'adesivo': (nome: 'Adesivo / Brinde', emoji: '⭐', corFundo: Color(0xFFFFF9C4)),
  };

  static final Random _random = Random();

  static String sortearAvatar() {
    final keys = avatares.keys.toList();
    return keys[_random.nextInt(keys.length)];
  }

  /// Redimensiona e comprime bytes de imagem para Base64 compacto usando dart:ui,
  /// sem dependências pesadas e seguro para Firestore + hardware com 2GB RAM.
  static Future<String?> comprimirFotoParaBase64(
    Uint8List bytes, {
    int maxDimension = defaultFotoMaxDim,
  }) async {
    if (bytes.isEmpty) return null;

    Future<String?> tentarDimensao(int dim) async {
      ui.Codec? codec;
      ui.FrameInfo? frame;
      try {
        codec = await ui.instantiateImageCodec(bytes, targetWidth: dim);
        frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) return null;
        return base64Encode(data.buffer.asUint8List());
      } catch (e) {
        debugPrint('ImageHelperService erro ao comprimir imagem ($dim px): $e');
        return null;
      } finally {
        frame?.image.dispose();
        codec?.dispose();
      }
    }

    final encoded = await tentarDimensao(maxDimension);
    if (encoded != null && encoded.length <= maxFotoBase64Length) {
      return encoded;
    }

    final menor = await tentarDimensao(96);
    if (menor != null && menor.length <= maxFotoBase64Length) {
      return menor;
    }

    final mini = await tentarDimensao(64);
    if (mini != null && mini.length <= maxFotoBase64Length) {
      return mini;
    }

    return null;
  }

  /// Normaliza e comprime uma string Base64 (ou Data URI) fornecida.
  static Future<String?> comprimirBase64(String raw) async {
    final limpo = raw.trim();
    if (limpo.isEmpty) return null;
    final payload = limpo.contains(',') ? limpo.split(',').last.trim() : limpo;
    try {
      final bytes = base64Decode(payload);
      return await comprimirFotoParaBase64(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Retorna o widget do aluno suportando os 4 modos de exibição:
  /// - 'avatar': apenas avatar customizável
  /// - 'foto': apenas foto comprimida (fallback para avatar se não houver foto)
  /// - 'ambos': foto principal + avatar customizado como selo de canto
  /// - 'aleatorio': alterna entre foto e avatar (usa [randomSeed] para estabilidade na animação)
  static Widget buildAvatarWidget({
    String? fotoBase64,
    String? avatarId,
    AvatarConfig? avatarConfig,
    required String nome,
    double size = 80,
    double borderWidth = 2.5,
    Color borderColor = const Color(0xFF94A3B8),
    int? randomSeed,
  }) {
    final cfg = avatarConfig ?? const AvatarConfig();
    final effectiveBorder = resolvePaletteColor(cfg.corDetalhe) ?? borderColor;
    final temFoto = fotoBase64 != null && fotoBase64.isNotEmpty;
    final avatarData = resolveAvatar(avatarId);

    // Resolve o modo efetivo
    String modoEfetivo = cfg.modoExibicao;
    if (modoEfetivo == 'aleatorio') {
      if (temFoto && avatarData != null) {
        final pickPhoto = randomSeed != null
            ? (randomSeed.isEven)
            : _random.nextBool();
        modoEfetivo = pickPhoto ? 'foto' : 'avatar';
      } else {
        modoEfetivo = temFoto ? 'foto' : 'avatar';
      }
    }

    if (modoEfetivo == 'avatar') {
      return _buildCustomAvatar(
        avatarId,
        cfg,
        nome,
        size,
        borderWidth,
        effectiveBorder,
      );
    }

    if (temFoto) {
      try {
        final bytes = base64Decode(fotoBase64);
        final isSquare = cfg.formato == 'quadrado';
        final radius = BorderRadius.circular(size * 0.22);

        final fotoWidget = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: isSquare ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: isSquare ? radius : null,
            border: Border.all(color: effectiveBorder, width: borderWidth),
          ),
          child: isSquare
              ? ClipRRect(
                  borderRadius: radius,
                  child: Image.memory(
                    bytes,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => _buildCustomAvatar(
                      avatarId,
                      cfg,
                      nome,
                      size,
                      borderWidth,
                      effectiveBorder,
                    ),
                  ),
                )
              : ClipOval(
                  child: Image.memory(
                    bytes,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => _buildCustomAvatar(
                      avatarId,
                      cfg,
                      nome,
                      size,
                      borderWidth,
                      effectiveBorder,
                    ),
                  ),
                ),
        );

        // No modo 'ambos' (Foto + Selo), sobrepõe o avatar customizado no canto inferior direito
        if (modoEfetivo == 'ambos' && avatarData != null) {
          final badgeSize = (size * 0.44).clamp(24.0, 46.0);
          return SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                fotoWidget,
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: _buildCustomAvatar(
                    avatarId,
                    cfg,
                    nome,
                    badgeSize,
                    1.8,
                    effectiveBorder,
                  ),
                ),
              ],
            ),
          );
        }

        return fotoWidget;
      } catch (_) {
        // Fallback para avatar
      }
    }

    return _buildCustomAvatar(
      avatarId,
      cfg,
      nome,
      size,
      borderWidth,
      effectiveBorder,
    );
  }

  static Widget _buildCustomAvatar(
    String? avatarId,
    AvatarConfig cfg,
    String nome,
    double size,
    double borderWidth,
    Color borderColor,
  ) {
    final avatarData = resolveAvatar(avatarId);
    final isSquare = cfg.formato == 'quadrado';
    final bg = resolvePaletteColor(cfg.corFundo)?.withValues(alpha: 0.25) ??
        avatarData?.corFundo ??
        const Color(0xFFE2E8F0);
    final asset = avatarData == null
        ? null
        : (isSquare ? avatarData.squareAssetPath : avatarData.assetPath);

    final base = Container(
      width: size,
      height: size,
      padding: asset != null ? EdgeInsets.all(size * 0.08) : null,
      decoration: BoxDecoration(
        color: bg,
        shape: isSquare ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: isSquare ? BorderRadius.circular(size * 0.22) : null,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      alignment: Alignment.center,
      child: asset != null
          ? Image.asset(
              asset,
              fit: BoxFit.contain,
              cacheWidth: 160,
              errorBuilder: (_, _, _) => _buildInitial(nome, size),
            )
          : _buildInitial(nome, size),
    );

    if (cfg.adereco == 'nenhum' || avatarData == null) {
      return base;
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          base,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _AderecoPainter(
                  adereco: cfg.adereco,
                  accent: borderColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildInitial(String nome, double size) {
    return Text(
      nome.isNotEmpty ? nome[0].toUpperCase() : '?',
      style: TextStyle(
        fontSize: size * 0.44,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF1E293B),
      ),
    );
  }

  /// Retorna o widget do produto (foto Base64 ou ícone temático)
  static Widget buildProdutoIconWidget({
    String? fotoBase64,
    String? iconeId,
    required String nome,
    double size = 56,
  }) {
    if (fotoBase64 != null && fotoBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(fotoBase64);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) =>
                _buildFallbackProdutoIcon(iconeId, nome, size),
          ),
        );
      } catch (_) {}
    }

    return _buildFallbackProdutoIcon(iconeId, nome, size);
  }

  static Widget _buildFallbackProdutoIcon(
    String? iconeId,
    String nome,
    double size,
  ) {
    final iconeData = iconeId != null ? iconesProduto[iconeId] : null;
    final emoji = iconeData?.emoji ?? '🎁';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: iconeData?.corFundo ?? const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        emoji,
        style: TextStyle(fontSize: size * 0.52),
      ),
    );
  }
}

/// Desenha adereços vetoriais leves sobre o avatar (zero shaders/blurs).
class _AderecoPainter extends CustomPainter {
  final String adereco;
  final Color accent;

  const _AderecoPainter({required this.adereco, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (adereco) {
      case 'oculos':
        final framePaint = Paint()
          ..color = const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.045).clamp(1.6, 4.0);
        final lensPaint = Paint()
          ..color = const Color(0xFF0F172A).withValues(alpha: 0.28);
        final r = w * 0.14;
        final leftCenter = Offset(w * 0.34, h * 0.48);
        final rightCenter = Offset(w * 0.66, h * 0.48);
        canvas.drawCircle(leftCenter, r, lensPaint);
        canvas.drawCircle(rightCenter, r, lensPaint);
        canvas.drawCircle(leftCenter, r, framePaint);
        canvas.drawCircle(rightCenter, r, framePaint);
        canvas.drawLine(
          Offset(w * 0.48, h * 0.48),
          Offset(w * 0.52, h * 0.48),
          framePaint,
        );
        break;

      case 'coroa':
        final fill = Paint()..color = const Color(0xFFFACC15);
        final stroke = Paint()
          ..color = const Color(0xFFB45309)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.03).clamp(1.2, 2.5);
        final path = Path()
          ..moveTo(w * 0.26, h * 0.14)
          ..lineTo(w * 0.30, h * -0.05)
          ..lineTo(w * 0.42, h * 0.06)
          ..lineTo(w * 0.50, h * -0.10)
          ..lineTo(w * 0.58, h * 0.06)
          ..lineTo(w * 0.70, h * -0.05)
          ..lineTo(w * 0.74, h * 0.14)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        break;

      case 'chapeu':
        final brim = Paint()..color = const Color(0xFF334155);
        final top = Paint()..color = accent;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.28, h * -0.12, w * 0.44, h * 0.22),
            Radius.circular(w * 0.06),
          ),
          top,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.16, h * 0.06, w * 0.68, h * 0.09),
            Radius.circular(w * 0.05),
          ),
          brim,
        );
        break;

      case 'estrela':
        final starFill = Paint()..color = const Color(0xFFFACC15);
        final starStroke = Paint()
          ..color = const Color(0xFFB45309)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        final cx = w * 0.82;
        final cy = h * 0.16;
        final outer = w * 0.16;
        final inner = w * 0.07;
        final p = Path();
        for (int i = 0; i < 10; i++) {
          final rad = (i * 36 - 90) * pi / 180;
          final dist = i.isEven ? outer : inner;
          final x = cx + dist * cos(rad);
          final y = cy + dist * sin(rad);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, starFill);
        canvas.drawPath(p, starStroke);
        break;

      case 'laco':
        final bow = Paint()..color = const Color(0xFFEC4899);
        final center = Paint()..color = const Color(0xFFBE185D);
        final leftWing = Path()
          ..moveTo(w * 0.50, h * 0.08)
          ..lineTo(w * 0.30, h * -0.04)
          ..lineTo(w * 0.30, h * 0.16)
          ..close();
        final rightWing = Path()
          ..moveTo(w * 0.50, h * 0.08)
          ..lineTo(w * 0.70, h * -0.04)
          ..lineTo(w * 0.70, h * 0.16)
          ..close();
        canvas.drawPath(leftWing, bow);
        canvas.drawPath(rightWing, bow);
        canvas.drawCircle(Offset(w * 0.50, h * 0.07), w * 0.06, center);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _AderecoPainter oldDelegate) =>
      oldDelegate.adereco != adereco || oldDelegate.accent != accent;
}
