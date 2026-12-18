import 'dart:collection';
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
    'turquesa': Color(0xFF2DD4BF),
    'verde': Color(0xFF4ADE80),
    'lima': Color(0xFFA3E635),
    'amarelo': Color(0xFFFACC15),
    'laranja': Color(0xFFFB923C),
    'vermelho': Color(0xFFF87171),
    'rosa': Color(0xFFF472B6),
    'roxo': Color(0xFFA78BFA),
    'indigo': Color(0xFF818CF8),
    'ardosia': Color(0xFF64748B),
  };

  static const Map<String, String> avatarPaletteLabels = {
    'azul': 'Azul',
    'turquesa': 'Turquesa',
    'verde': 'Verde',
    'lima': 'Lima',
    'amarelo': 'Amarelo',
    'laranja': 'Laranja',
    'vermelho': 'Vermelho',
    'rosa': 'Rosa',
    'roxo': 'Roxo',
    'indigo': 'Índigo',
    'ardosia': 'Ardósia',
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

  static String? resolveAvatarKey(String? avatarId) {
    if (avatarId == null || avatarId.isEmpty) return null;
    final key = _legacyAvatarAliases[avatarId] ?? avatarId;
    return avatares.containsKey(key) ? key : null;
  }

  static AvatarInfo? resolveAvatar(String? avatarId) {
    final key = resolveAvatarKey(avatarId);
    return key != null ? avatares[key] : null;
  }

  @visibleForTesting
  static bool hasAnchorFor(String key) =>
      _roundAnchors.containsKey(key) && _squareAnchors.containsKey(key);

  static const Map<String, ({String nome, String emoji, Color corFundo})> iconesProduto = {
    'brinquedo': (nome: 'Brinquedo', emoji: '🧸', corFundo: Color(0xFFFFECB3)),
    'lanche': (nome: 'Lanchinho', emoji: '🥪', corFundo: Color(0xFFFFCCBC)),
    'material': (nome: 'Material Escolar', emoji: '✏️', corFundo: Color(0xFFC8E6C9)),
    'biblia': (nome: 'Bíblia / Livro', emoji: '📖', corFundo: Color(0xFFBBDEFB)),
    'doce': (nome: 'Guloseima', emoji: '🍬', corFundo: Color(0xFFF8BBD0)),
    'adesivo': (nome: 'Adesivo / Brinde', emoji: '⭐', corFundo: Color(0xFFFFF9C4)),
  };

  static final Random _random = Random();

  static const int _maxBase64CacheEntries = 120;
  static final LinkedHashMap<String, Uint8List> _base64Cache =
      LinkedHashMap<String, Uint8List>();

  /// Decodifica Base64 com cache LRU em memória para evitar re-decodificação
  /// a cada rebuild/rolagem e preservar o cache de Image.memory.
  static Uint8List? decodeBase64Cached(String? base64Str) {
    if (base64Str == null || base64Str.isEmpty) return null;
    final cached = _base64Cache.remove(base64Str);
    if (cached != null) {
      _base64Cache[base64Str] = cached;
      return cached;
    }
    try {
      final bytes = base64Decode(base64Str);
      if (_base64Cache.length >= _maxBase64CacheEntries) {
        _base64Cache.remove(_base64Cache.keys.first);
      }
      _base64Cache[base64Str] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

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
      final bytes = decodeBase64Cached(fotoBase64);
      if (bytes != null) {
        final isSquare = cfg.formato == 'quadrado';
        final radius = BorderRadius.circular(size * 0.22);
        final decodeWidth = (size * 2).round().clamp(64, 240);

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
                    cacheWidth: decodeWidth,
                    filterQuality: FilterQuality.low,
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
                    cacheWidth: decodeWidth,
                    filterQuality: FilterQuality.low,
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
    final resolvedKey = resolveAvatarKey(avatarId);
    final avatarData = resolvedKey != null ? avatares[resolvedKey] : null;
    final isSquare = cfg.formato == 'quadrado';
    final bg = resolvePaletteColor(cfg.corFundo)?.withValues(alpha: 0.30) ??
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
              cacheWidth: (size * 2).round().clamp(64, 240),
              filterQuality: FilterQuality.low,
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
                  avatarKey: resolvedKey,
                  isSquare: isSquare,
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
    final bytes = decodeBase64Cached(fotoBase64);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          cacheWidth: (size * 2).round().clamp(64, 240),
          filterQuality: FilterQuality.low,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallbackProdutoIcon(iconeId, nome, size),
        ),
      );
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

class _AvatarAnchor {
  final double aspect;
  final double topY;
  final double eyeY;
  final double eyeHalfSpan;

  const _AvatarAnchor(this.aspect, this.topY, this.eyeY, this.eyeHalfSpan);
}

const _defaultAnchor = _AvatarAnchor(1.0, 0.01, 0.48, 0.21);

const Map<String, _AvatarAnchor> _roundAnchors = {
  'bear': _AvatarAnchor(162 / 140, 0.029, 0.420, 0.205),
  'buffalo': _AvatarAnchor(191 / 160, 0.044, 0.413, 0.185),
  'chick': _AvatarAnchor(137 / 136, 0.007, 0.518, 0.260),
  'chicken': _AvatarAnchor(136 / 153, 0.000, 0.571, 0.262),
  'cow': _AvatarAnchor(153 / 136, 0.007, 0.385, 0.203),
  'crocodile': _AvatarAnchor(137 / 136, 0.007, 0.172, 0.194),
  'dog': _AvatarAnchor(137 / 165, 0.182, 0.562, 0.246),
  'duck': _AvatarAnchor(137 / 136, 0.007, 0.452, 0.194),
  'elephant': _AvatarAnchor(191 / 162, 0.006, 0.481, 0.185),
  'frog': _AvatarAnchor(138 / 152, 0.092, 0.160, 0.200),
  'giraffe': _AvatarAnchor(162 / 170, 0.200, 0.633, 0.223),
  'goat': _AvatarAnchor(192 / 179, 0.128, 0.458, 0.173),
  'gorilla': _AvatarAnchor(137 / 136, 0.007, 0.509, 0.230),
  'hippo': _AvatarAnchor(162 / 136, 0.007, 0.548, 0.220),
  'horse': _AvatarAnchor(137 / 149, 0.034, 0.425, 0.262),
  'monkey': _AvatarAnchor(182 / 136, 0.007, 0.490, 0.151),
  'moose': _AvatarAnchor(277 / 170, 0.159, 0.496, 0.130),
  'narwhal': _AvatarAnchor(146 / 163, 0.006, 0.538, 0.263),
  'owl': _AvatarAnchor(136 / 136, 0.007, 0.502, 0.200),
  'panda': _AvatarAnchor(182 / 136, 0.007, 0.425, 0.258),
  'parrot': _AvatarAnchor(137 / 136, 0.007, 0.534, 0.177),
  'penguin': _AvatarAnchor(148 / 136, 0.007, 0.530, 0.192),
  'pig': _AvatarAnchor(152 / 136, 0.007, 0.517, 0.236),
  'rabbit': _AvatarAnchor(137 / 184, 0.239, 0.547, 0.202),
  'rhino': _AvatarAnchor(162 / 136, 0.007, 0.549, 0.220),
  'sloth': _AvatarAnchor(137 / 136, 0.007, 0.504, 0.244),
  'snake': _AvatarAnchor(136 / 150, 0.007, 0.554, 0.261),
  'walrus': _AvatarAnchor(136 / 146, 0.007, 0.370, 0.135),
  'whale': _AvatarAnchor(146 / 162, 0.006, 0.455, 0.220),
  'zebra': _AvatarAnchor(136 / 149, 0.047, 0.421, 0.208),
};

const Map<String, _AvatarAnchor> _squareAnchors = {
  'bear': _AvatarAnchor(170 / 136, 0.000, 0.410, 0.196),
  'buffalo': _AvatarAnchor(192 / 162, 0.049, 0.402, 0.184),
  'chick': _AvatarAnchor(136 / 136, 0.000, 0.496, 0.263),
  'chicken': _AvatarAnchor(136 / 153, 0.000, 0.580, 0.262),
  'cow': _AvatarAnchor(194 / 136, 0.000, 0.385, 0.165),
  'crocodile': _AvatarAnchor(136 / 136, 0.000, 0.167, 0.174),
  'dog': _AvatarAnchor(136 / 169, 0.195, 0.531, 0.247),
  'duck': _AvatarAnchor(136 / 136, 0.000, 0.452, 0.196),
  'elephant': _AvatarAnchor(192 / 146, 0.068, 0.373, 0.184),
  'frog': _AvatarAnchor(146 / 136, 0.000, 0.180, 0.200),
  'giraffe': _AvatarAnchor(170 / 169, 0.195, 0.635, 0.211),
  'goat': _AvatarAnchor(192 / 179, 0.123, 0.449, 0.174),
  'gorilla': _AvatarAnchor(136 / 136, 0.000, 0.521, 0.243),
  'hippo': _AvatarAnchor(174 / 136, 0.000, 0.549, 0.205),
  'horse': _AvatarAnchor(136 / 151, 0.099, 0.428, 0.264),
  'monkey': _AvatarAnchor(182 / 136, 0.000, 0.436, 0.152),
  'moose': _AvatarAnchor(276 / 170, 0.159, 0.491, 0.130),
  'narwhal': _AvatarAnchor(154 / 153, 0.007, 0.619, 0.248),
  'owl': _AvatarAnchor(136 / 136, 0.000, 0.489, 0.199),
  'panda': _AvatarAnchor(186 / 136, 0.000, 0.436, 0.251),
  'parrot': _AvatarAnchor(136 / 136, 0.000, 0.517, 0.179),
  'penguin': _AvatarAnchor(155 / 136, 0.000, 0.475, 0.183),
  'pig': _AvatarAnchor(178 / 136, 0.000, 0.422, 0.200),
  'rabbit': _AvatarAnchor(136 / 184, 0.234, 0.520, 0.203),
  'rhino': _AvatarAnchor(171 / 136, 0.000, 0.549, 0.209),
  'sloth': _AvatarAnchor(136 / 136, 0.000, 0.482, 0.244),
  'snake': _AvatarAnchor(136 / 147, 0.000, 0.543, 0.261),
  'walrus': _AvatarAnchor(136 / 142, 0.000, 0.345, 0.135),
  'whale': _AvatarAnchor(156 / 165, 0.006, 0.406, 0.205),
  'zebra': _AvatarAnchor(136 / 153, 0.111, 0.416, 0.203),
};

/// Desenha adereços vetoriais leves e calibrados por animal (zero shaders/blurs).
class _AderecoPainter extends CustomPainter {
  final String adereco;
  final Color accent;
  final String? avatarKey;
  final bool isSquare;

  const _AderecoPainter({
    required this.adereco,
    required this.accent,
    required this.avatarKey,
    required this.isSquare,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final anchor = (isSquare
            ? _squareAnchors[avatarKey]
            : _roundAnchors[avatarKey]) ??
        _defaultAnchor;

    // Calcula o retângulo exato da imagem dentro do BoxFit.contain com padding 8%
    final pad = w * 0.08;
    final innerW = w - pad * 2;
    final innerH = h - pad * 2;
    final double drawW;
    final double drawH;
    final double drawX;
    final double drawY;
    if (anchor.aspect >= 1.0) {
      drawW = innerW;
      drawH = innerW / anchor.aspect;
      drawX = pad;
      drawY = pad + (innerH - drawH) / 2;
    } else {
      drawH = innerH;
      drawW = innerH * anchor.aspect;
      drawY = pad;
      drawX = pad + (innerW - drawW) / 2;
    }

    final headCenterX = drawX + drawW * 0.5;
    final headTopY = drawY + drawH * anchor.topY;
    final eyeY = drawY + drawH * anchor.eyeY;
    final eyeSpanPx = drawW * anchor.eyeHalfSpan;

    switch (adereco) {
      case 'oculos':
        final strokeW = (w * 0.038).clamp(1.4, 3.6);
        final framePaint = Paint()
          ..color = const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeW;
        final lensPaint = Paint()
          ..color = const Color(0xFF0F172A).withValues(alpha: 0.24);
        final glarePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (strokeW * 0.55).clamp(0.8, 2.0);

        final r = (eyeSpanPx * 0.62).clamp(drawW * 0.085, drawW * 0.145);
        final leftCenter = Offset(headCenterX - eyeSpanPx, eyeY);
        final rightCenter = Offset(headCenterX + eyeSpanPx, eyeY);

        canvas.drawCircle(leftCenter, r, lensPaint);
        canvas.drawCircle(rightCenter, r, lensPaint);
        canvas.drawCircle(leftCenter, r, framePaint);
        canvas.drawCircle(rightCenter, r, framePaint);

        // Ponte entre as lentes
        canvas.drawLine(
          Offset(leftCenter.dx + r, eyeY),
          Offset(rightCenter.dx - r, eyeY),
          framePaint,
        );
        // Hastes laterais curtas
        canvas.drawLine(
          Offset(leftCenter.dx - r, eyeY - r * 0.15),
          Offset(leftCenter.dx - r - drawW * 0.05, eyeY - r * 0.35),
          framePaint,
        );
        canvas.drawLine(
          Offset(rightCenter.dx + r, eyeY - r * 0.15),
          Offset(rightCenter.dx + r + drawW * 0.05, eyeY - r * 0.35),
          framePaint,
        );
        // Reflexo sutil
        canvas.drawLine(
          Offset(leftCenter.dx - r * 0.45, eyeY - r * 0.35),
          Offset(leftCenter.dx - r * 0.15, eyeY - r * 0.55),
          glarePaint,
        );
        canvas.drawLine(
          Offset(rightCenter.dx - r * 0.45, eyeY - r * 0.35),
          Offset(rightCenter.dx - r * 0.15, eyeY - r * 0.55),
          glarePaint,
        );
        break;

      case 'coroa':
        final fill = Paint()..color = const Color(0xFFFACC15);
        final stroke = Paint()
          ..color = const Color(0xFFB45309)
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = (w * 0.028).clamp(1.1, 2.4);
        final crownW = (eyeSpanPx * 1.65).clamp(w * 0.30, w * 0.48);
        final crownH = h * 0.21;
        final baseY = headTopY + h * 0.03;
        final path = Path()
          ..moveTo(headCenterX - crownW * 0.50, baseY)
          ..lineTo(headCenterX - crownW * 0.42, baseY - crownH * 0.78)
          ..lineTo(headCenterX - crownW * 0.18, baseY - crownH * 0.35)
          ..lineTo(headCenterX, baseY - crownH)
          ..lineTo(headCenterX + crownW * 0.18, baseY - crownH * 0.35)
          ..lineTo(headCenterX + crownW * 0.42, baseY - crownH * 0.78)
          ..lineTo(headCenterX + crownW * 0.50, baseY)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        break;

      case 'chapeu':
        final brim = Paint()..color = const Color(0xFF334155);
        final top = Paint()..color = accent;
        final hatW = (eyeSpanPx * 1.75).clamp(w * 0.34, w * 0.52);
        final brimW = hatW * 1.45;
        final baseY = headTopY + h * 0.03;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              headCenterX - hatW * 0.5,
              baseY - h * 0.20,
              hatW,
              h * 0.20,
            ),
            Radius.circular(w * 0.05),
          ),
          top,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              headCenterX - brimW * 0.5,
              baseY - h * 0.04,
              brimW,
              h * 0.08,
            ),
            Radius.circular(w * 0.04),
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
        final cx = w * 0.83;
        final cy = h * 0.17;
        final outer = w * 0.15;
        final inner = w * 0.065;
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
        final bowY = headTopY + h * 0.03;
        final bowW = (eyeSpanPx * 1.45).clamp(w * 0.26, w * 0.42);
        final bowH = h * 0.10;
        final leftWing = Path()
          ..moveTo(headCenterX, bowY)
          ..lineTo(headCenterX - bowW * 0.5, bowY - bowH)
          ..lineTo(headCenterX - bowW * 0.5, bowY + bowH)
          ..close();
        final rightWing = Path()
          ..moveTo(headCenterX, bowY)
          ..lineTo(headCenterX + bowW * 0.5, bowY - bowH)
          ..lineTo(headCenterX + bowW * 0.5, bowY + bowH)
          ..close();
        canvas.drawPath(leftWing, bow);
        canvas.drawPath(rightWing, bow);
        canvas.drawCircle(Offset(headCenterX, bowY), w * 0.052, center);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _AderecoPainter oldDelegate) =>
      oldDelegate.adereco != adereco ||
      oldDelegate.accent != accent ||
      oldDelegate.avatarKey != avatarKey ||
      oldDelegate.isSquare != isSquare;
}
