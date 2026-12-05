import 'package:flutter/material.dart';

/// Centralizador leve de notificações (`SnackBar`) do app.
/// Garante que múltiplas ações em curto espaço de tempo nunca enfileirem
/// notificações sequenciais — substitui imediatamente a notificação ativa
/// por uma única mensagem atualizada.
class AppFeedback {
  static DateTime? _lastShownAt;
  static String? _lastGroupKey;
  static int _burstCount = 0;

  static void show(
    BuildContext context,
    String message, {
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 2),
    String? groupKey,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final now = DateTime.now();
    final isRapidBurst = _lastShownAt != null &&
        now.difference(_lastShownAt!) < const Duration(milliseconds: 2200) &&
        groupKey != null &&
        groupKey == _lastGroupKey;

    if (isRapidBurst) {
      _burstCount++;
    } else {
      _burstCount = 1;
      _lastGroupKey = groupKey;
    }
    _lastShownAt = now;

    final displayText =
        _burstCount > 1 ? '$message ($_burstCount ações)' : message;

    // Limpa qualquer SnackBar anterior ou pendente na fila antes de exibir o atual
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(displayText),
        backgroundColor: backgroundColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
