import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talento_digital/theme/app_themes.dart';
import 'package:talento_digital/theme/totem_skins/totem_animation.dart';
import 'package:talento_digital/theme/totem_skins/totem_skin.dart';
import 'package:talento_digital/widgets/saldo_animado_widget.dart';

void main() {
  test('AppThemes gera tema Claro e Escuro com cor de destaque neutra', () {
    final light = AppThemes.buildTheme(
      const AppThemeConfig(isDark: false, accent: AppAccentColor.teal),
    );
    final dark = AppThemes.buildTheme(
      const AppThemeConfig(isDark: true, accent: AppAccentColor.azul),
    );

    expect(light.brightness, Brightness.light);
    expect(light.colorScheme.primary, AppAccentColor.teal.resolve(false));
    expect(dark.brightness, Brightness.dark);
    expect(dark.colorScheme.primary, AppAccentColor.azul.resolve(true));
  });

  testWidgets('TotemSkin resolve Tema Limpo, Vale das Colinas e Aleatório', (tester) async {
    final limpo = TotemSkin.fromId(TotemSkinId.limpo);
    final vale = TotemSkin.fromId(TotemSkinId.valeDasColinas);
    final aleatorio = TotemSkin.fromId(TotemSkinId.aleatorio);

    expect(limpo.id, TotemSkinId.limpo);
    expect(vale.id, TotemSkinId.valeDasColinas);
    expect(
      aleatorio.id == TotemSkinId.limpo || aleatorio.id == TotemSkinId.valeDasColinas,
      isTrue,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            expect(limpo.buildBackdrop(ctx), isNull);
            expect(vale.buildBackdrop(ctx), isNotNull);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  });

  test('TotemAnimationController sorteia sem repetir em sequência e suporta fixação', () {
    final ctrl = TotemAnimationController.instance;
    ctrl.value = null; // Aleatório

    SaldoAnimacaoVariant? anterior;
    for (int i = 0; i < 20; i++) {
      final atual = ctrl.resolveVariant();
      if (anterior != null) {
        expect(atual, isNot(equals(anterior)));
      }
      anterior = atual;
    }

    ctrl.value = SaldoAnimacaoVariant.marteladaComica;
    expect(ctrl.resolveVariant(), SaldoAnimacaoVariant.marteladaComica);

    ctrl.value = null;
  });

  testWidgets('SaldoAnimadoWidget respeita regra do delta (+delta T somente quando saldo aumentou)', (tester) async {
    // 1. Com ganho (25 > 20 => exibe +5 T ao final)
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SaldoAnimadoWidget(
              saldoAtual: 25,
              saldoAnterior: 20,
              variante: SaldoAnimacaoVariant.cofreTremulo,
              accentColor: Colors.teal,
              balanceStyle: TextStyle(fontSize: 48, fontWeight: FontWeight.w900),
              duration: Duration(milliseconds: 200),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('25 T'), findsOneWidget);
    expect(find.text('+5 T'), findsOneWidget);

    // 2. Sem ganho (15 <= 20 => NÃO exibe selo +delta T)
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SaldoAnimadoWidget(
              key: ValueKey('sem_ganho'),
              saldoAtual: 15,
              saldoAnterior: 20,
              variante: SaldoAnimacaoVariant.marteladaComica,
              accentColor: Colors.teal,
              balanceStyle: TextStyle(fontSize: 48, fontWeight: FontWeight.w900),
              duration: Duration(milliseconds: 200),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('15 T'), findsOneWidget);
    expect(find.textContaining('+'), findsNothing);
  });
}
