import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// As 10 variações cartunescas de exibição de saldo no Modo Totem.
enum SaldoAnimacaoVariant {
  cofreTremulo('1. Cofre Trêmulo', 'Será que abre?', Icons.lock_clock_rounded),
  gangorraAbsurda('2. Gangorra Absurda', 'Pesa uma tonelada!', Icons.balance_rounded),
  lupaDetetive('3. Lupa de Detetive', 'Olha o tamanho!', Icons.search_rounded),
  estilingueCartunesco('4. Estilingue', 'Puxa... e solta!', Icons.bolt_rounded),
  marteladaComica('5. Carimbo Cômico', 'TÁ NA MÃO!', Icons.gavel_rounded),
  capsulaGacha('6. Cápsula Surpresa', 'Girando a cápsula...', Icons.catching_pokemon_rounded),
  cartaLendaria('7. Carta Lendária', 'Virando a carta!', Icons.style_rounded),
  pinhataEstrelas('8. Pinhata Estelar', 'Bate que estoura!', Icons.celebration_rounded),
  roletaTalentos('9. Roleta Mágica', 'Rodando a roleta!', Icons.casino_rounded),
  presenteMagico('10. Presente Mágico', 'O que tem dentro?', Icons.card_giftcard_rounded);

  final String label;
  final String subtitulo;
  final IconData icon;
  const SaldoAnimacaoVariant(this.label, this.subtitulo, this.icon);
}

/// Controlador de preferência da animação de revelação do Totem.
/// Quando `value == null`, opera em modo **Aleatório** garantindo que nunca
/// repita a mesma animação duas vezes seguidas.
class TotemAnimationController extends ValueNotifier<SaldoAnimacaoVariant?> {
  static const String _prefsKey = 'totem_saldo_animacao_variant';
  static final Random _random = Random();

  static final TotemAnimationController instance =
      TotemAnimationController._(null); // null = Aleatório (padrão)

  SaldoAnimacaoVariant? _ultimaSorteada;

  TotemAnimationController._(super.initial);

  bool get isAleatorio => value == null;

  /// Sorteia ou retorna a variante fixa configurada.
  /// No modo Aleatório, nunca repete exatamente a mesma variante em sequência.
  SaldoAnimacaoVariant resolveVariant({SaldoAnimacaoVariant? overrideVariant}) {
    if (overrideVariant != null) {
      _ultimaSorteada = overrideVariant;
      return overrideVariant;
    }
    if (value != null) {
      _ultimaSorteada = value;
      return value!;
    }

    final candidatas = SaldoAnimacaoVariant.values
        .where((v) => v != _ultimaSorteada)
        .toList();
    final escolhida = candidatas[_random.nextInt(candidatas.length)];
    _ultimaSorteada = escolhida;
    return escolhida;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved == null || saved == 'aleatorio') {
        value = null;
      } else {
        final match = SaldoAnimacaoVariant.values
            .where((v) => v.name == saved)
            .firstOrNull;
        value = match;
      }
    } catch (_) {}
  }

  Future<void> setVariant(SaldoAnimacaoVariant? variant) async {
    if (value == variant) return;
    value = variant;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, variant?.name ?? 'aleatorio');
    } catch (_) {}
  }
}
