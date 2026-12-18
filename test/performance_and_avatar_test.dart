import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talento_digital/services/image_helper_service.dart';
import 'package:talento_digital/services/performance_service.dart';
import 'package:talento_digital/theme/totem_skins/totem_animation.dart';
import 'package:talento_digital/widgets/saldo_animado_widget.dart';

void main() {
  group('ImageHelperService cache & avatar anchors', () {
    test('decodeBase64Cached retorna a mesma instância em chamadas repetidas', () {
      final raw = base64Encode(Uint8List.fromList([1, 2, 3, 4, 5]));
      final first = ImageHelperService.decodeBase64Cached(raw);
      final second = ImageHelperService.decodeBase64Cached(raw);

      expect(first, isNotNull);
      expect(identical(first, second), isTrue);
    });

    test('decodeBase64Cached trata string inválida ou vazia sem lançar exceção', () {
      expect(ImageHelperService.decodeBase64Cached(null), isNull);
      expect(ImageHelperService.decodeBase64Cached(''), isNull);
      expect(ImageHelperService.decodeBase64Cached('@@@invalido@@@'), isNull);
    });

    test('todos os 30 animais possuem âncoras calibradas (redondo e quadrado)', () {
      expect(ImageHelperService.avatares.length, 30);
      for (final key in ImageHelperService.avatares.keys) {
        expect(
          ImageHelperService.hasAnchorFor(key),
          isTrue,
          reason: 'Animal $key deveria ter âncoras round e square',
        );
      }
    });
  });

  group('PerformanceService', () {
    test('detectAndStart executa sem lançar exceções', () async {
      PerformanceService.instance.resetForTest();
      await PerformanceService.instance.detectAndStart();
      expect(PerformanceService.instance.isLowEndMode.value, isA<bool>());
      PerformanceService.instance.resetForTest();
    });
  });

  group('Novas animações cartunescas/gacha', () {
    test('existem 10 variantes de animação no total', () {
      expect(SaldoAnimacaoVariant.values.length, 10);
    });

    testWidgets('renderiza as 5 novas animações sem erros', (tester) async {
      const novas = [
        SaldoAnimacaoVariant.capsulaGacha,
        SaldoAnimacaoVariant.cartaLendaria,
        SaldoAnimacaoVariant.pinhataEstrelas,
        SaldoAnimacaoVariant.roletaTalentos,
        SaldoAnimacaoVariant.presenteMagico,
      ];

      for (final variante in novas) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SaldoAnimadoWidget(
                  key: ValueKey(variante.name),
                  saldoAtual: 42,
                  saldoAnterior: 35,
                  variante: variante,
                  accentColor: const Color(0xFF0D9488),
                  balanceStyle: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
