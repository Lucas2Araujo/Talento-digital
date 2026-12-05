import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serviço leve de efeitos sonoros originais (livres de direitos) para o Totem e Pagamento.
/// Usa audioplayers com fallback silencioso seguro, evita sobreposição de áudio
/// e respeita a opção "Mutar sons" do Painel Admin.
class SoundService {
  static const String _mutePrefsKey = 'totem_sound_muted';
  static const String defaultRevealAsset = 'audio/fanfarra_bau.wav';
  static final SoundService instance = SoundService._();

  SoundService._();

  final ValueNotifier<bool> isMutedNotifier = ValueNotifier<bool>(false);
  AudioPlayer? _player;
  int _playNonce = 0;

  /// Mapeamento explícito entre o ID do animal (incluindo aliases legados)
  /// e o arquivo de áudio correspondente em `assets/audio/som_<animal>.wav`.
  static const Map<String, String> animalAudioAssets = {
    'bear': 'audio/som_bear.wav',
    'buffalo': 'audio/som_buffalo.wav',
    'chick': 'audio/som_chick.wav',
    'chicken': 'audio/som_chicken.wav',
    'cow': 'audio/som_cow.wav',
    'crocodile': 'audio/som_crocodile.wav',
    'dog': 'audio/som_dog.wav',
    'duck': 'audio/som_duck.wav',
    'elephant': 'audio/som_elephant.wav',
    'frog': 'audio/som_frog.wav',
    'giraffe': 'audio/som_giraffe.wav',
    'goat': 'audio/som_goat.wav',
    'gorilla': 'audio/som_gorilla.wav',
    'hippo': 'audio/som_hippo.wav',
    'horse': 'audio/som_horse.wav',
    'monkey': 'audio/som_monkey.wav',
    'moose': 'audio/som_moose.wav',
    'narwhal': 'audio/som_narwhal.wav',
    'owl': 'audio/som_owl.wav',
    'panda': 'audio/som_panda.wav',
    'parrot': 'audio/som_parrot.wav',
    'penguin': 'audio/som_penguin.wav',
    'pig': 'audio/som_pig.wav',
    'rabbit': 'audio/som_rabbit.wav',
    'rhino': 'audio/som_rhino.wav',
    'sloth': 'audio/som_sloth.wav',
    'snake': 'audio/som_snake.wav',
    'walrus': 'audio/som_walrus.wav',
    'whale': 'audio/som_whale.wav',
    'zebra': 'audio/som_zebra.wav',
    // Aliases legados
    'leao': 'audio/som_monkey.wav',
    'ovelha': 'audio/som_goat.wav',
    'aguia': 'audio/som_owl.wav',
    'urso': 'audio/som_bear.wav',
    'raposa': 'audio/som_dog.wav',
  };

  /// Resolve o asset de áudio para um dado `avatarId` (ou retorna o som padrão).
  static String resolveAnimalAsset(String? avatarId) {
    if (avatarId == null || avatarId.isEmpty) return defaultRevealAsset;
    return animalAudioAssets[avatarId] ?? defaultRevealAsset;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      isMutedNotifier.value = prefs.getBool(_mutePrefsKey) ?? false;
    } catch (_) {}
  }

  Future<void> setMuted(bool muted) async {
    isMutedNotifier.value = muted;
    if (muted) {
      await stopAll();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mutePrefsKey, muted);
    } catch (_) {}
  }

  /// Interrompe imediatamente qualquer reprodução em andamento (evita sobreposição).
  Future<void> stopAll() async {
    _playNonce++;
    try {
      await _player?.stop();
    } catch (_) {}
  }

  Future<void> _playAsset(String assetPath, {String? fallbackAsset}) async {
    if (isMutedNotifier.value) return;
    final token = ++_playNonce;

    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      if (token != _playNonce || isMutedNotifier.value) return;
      await _player!.play(AssetSource(assetPath));
    } catch (e) {
      debugPrint('SoundService fallback ($assetPath): $e');
      if (token != _playNonce || isMutedNotifier.value) return;
      if (fallbackAsset != null && fallbackAsset != assetPath) {
        try {
          _player ??= AudioPlayer();
          await _player!.stop();
          if (token != _playNonce || isMutedNotifier.value) return;
          await _player!.play(AssetSource(fallbackAsset));
          return;
        } catch (e2) {
          debugPrint('SoundService fallback padrão falhou ($fallbackAsset): $e2');
        }
      }
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {}
    }
  }

  /// Fanfarra alegre ascendente padrão ao revelar talentos no Modo Totem.
  Future<void> playBauFanfarra() => _playAsset(defaultRevealAsset);

  /// Reproduz o som correspondente ao animal do avatar do aluno,
  /// com fallback seguro para a fanfarra padrão se o arquivo falhar ou não existir.
  Future<void> playAnimalOuFanfarra(String? avatarId) {
    final target = resolveAnimalAsset(avatarId);
    return _playAsset(target, fallbackAsset: defaultRevealAsset);
  }

  /// "Plim-plim" nítido estilo maquininha contactless ao aprovar pagamento.
  Future<void> playPagamentoAprovado() => _playAsset('audio/pagamento_ok.wav');

  /// Toque suave grave ao recusar pagamento (ex: saldo insuficiente).
  Future<void> playErroSaldo() => _playAsset('audio/erro_saldo.wav');

  void dispose() {
    _playNonce++;
    _player?.dispose();
    _player = null;
  }
}
