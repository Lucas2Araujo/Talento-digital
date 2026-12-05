import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'web_nfc_helper.dart';

typedef OnNfcTagScanned = void Function(String uid);

/// Serviço híbrido para capturar eventos de NFC:
/// 1. Hardware HID USB (Web, Desktop e Android com adaptador USB-OTG ou Hub).
/// 2. Antena NFC interna nativa do celular (Android via Reader Mode puro,
///    sobrepondo o dispatcher do sistema e extraindo apenas o hardware UID).
///
/// Utiliza pilha LIFO de inscritos: apenas o ouvinte mais recente (topo da navegação/modal atual)
/// recebe o evento da tag, impedindo que telas de fundo interfiram ou fechem diálogos ativos.
class NfcUsbListener {
  static final List<OnNfcTagScanned> _subscribers = [];
  static bool _keyboardHandlerAttached = false;
  static bool _nativeAndroidNfcActive = false;
  static Future<void> _nfcOpQueue = Future<void>.value();
  static _NfcLifecycleObserver? _lifecycleObserver;
  static StreamSubscription<NfcAdapterStateAndroid>? _adapterStateSub;
  static String? _lastNativeUid;
  static DateTime? _lastNativeScanAt;

  static final StringBuffer _buffer = StringBuffer();
  static DateTime? _lastCharTime;

  final OnNfcTagScanned onTagScanned;
  bool _isActive = false;

  NfcUsbListener({required this.onTagScanned});

  void start() {
    if (_isActive) return;
    _isActive = true;
    _subscribers.add(onTagScanned);

    if (!_keyboardHandlerAttached) {
      HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
      _keyboardHandlerAttached = true;
    }

    if (kIsWeb) {
      registerWebNfcCallback(_dispatchToTopSubscriber);
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      _ensureAndroidObservers();
      _scheduleNativeAndroidNfcSync();
    }
  }

  void stop() {
    if (!_isActive) return;
    _isActive = false;
    _subscribers.remove(onTagScanned);

    if (_subscribers.isEmpty) {
      _buffer.clear();
      if (_keyboardHandlerAttached) {
        HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
        _keyboardHandlerAttached = false;
      }
      if (kIsWeb) {
        registerWebNfcCallback(null);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        _scheduleNativeAndroidNfcSync();
      }
    }
  }

  static void _dispatchToTopSubscriber(String uid) {
    if (_subscribers.isNotEmpty) {
      _subscribers.last(uid);
    }
  }

  static void _ensureAndroidObservers() {
    if (_lifecycleObserver == null) {
      _lifecycleObserver = _NfcLifecycleObserver();
      WidgetsBinding.instance.addObserver(_lifecycleObserver!);
    }
    _adapterStateSub ??= NfcManagerAndroid.instance.onStateChanged.listen((state) {
      if (state == NfcAdapterStateAndroid.on && _subscribers.isNotEmpty) {
        _scheduleNativeAndroidNfcSync(forceRestart: true);
      } else if (state == NfcAdapterStateAndroid.off) {
        _nativeAndroidNfcActive = false;
      }
    });
  }

  /// Serializa enable/disable do Reader Mode nativo para evitar race conditions
  /// ao abrir modais, trocar de abas ou retornar do background no Android.
  static void _scheduleNativeAndroidNfcSync({bool forceRestart = false}) {
    _nfcOpQueue = _nfcOpQueue.then((_) async {
      if (_subscribers.isEmpty) {
        if (_nativeAndroidNfcActive) {
          _nativeAndroidNfcActive = false;
          try {
            await NfcManagerAndroid.instance.disableReaderMode();
          } catch (_) {}
        }
        return;
      }

      if (_nativeAndroidNfcActive && !forceRestart) {
        return;
      }

      try {
        final isEnabled = await NfcManagerAndroid.instance.isEnabled();
        if (!isEnabled || _subscribers.isEmpty) {
          _nativeAndroidNfcActive = false;
          return;
        }

        // Reader Mode puro com skipNdefCheck: sobrepõe o sistema Android
        // (sem popup/leitura NDEF) e entrega imediatamente o hardware UID.
        await NfcManagerAndroid.instance.enableReaderMode(
          flags: const {
            NfcReaderFlagAndroid.nfcA,
            NfcReaderFlagAndroid.nfcB,
            NfcReaderFlagAndroid.nfcF,
            NfcReaderFlagAndroid.nfcV,
            NfcReaderFlagAndroid.nfcBarcode,
            NfcReaderFlagAndroid.skipNdefCheck,
          },
          onTagDiscovered: (NfcTag tag) {
            final tagAndroid = NfcTagAndroid.from(tag);
            if (tagAndroid == null || tagAndroid.id.isEmpty) return;
            final uid = tagAndroid.id
                .map((e) => e.toRadixString(16).padLeft(2, '0'))
                .join()
                .toUpperCase();
            if (uid.isEmpty) return;

            final now = DateTime.now();
            if (_lastNativeUid == uid &&
                _lastNativeScanAt != null &&
                now.difference(_lastNativeScanAt!) < const Duration(milliseconds: 600)) {
              return;
            }
            _lastNativeUid = uid;
            _lastNativeScanAt = now;

            _dispatchToTopSubscriber(uid);
          },
        );
        _nativeAndroidNfcActive = true;
      } catch (e) {
        _nativeAndroidNfcActive = false;
        debugPrint('Erro ao iniciar NFC Reader Mode Android: $e');
      }
    });
  }

  static bool _handleGlobalKeyEvent(KeyEvent event) {
    if (_subscribers.isEmpty || event is! KeyDownEvent) return false;

    final now = DateTime.now();
    if (_lastCharTime != null && now.difference(_lastCharTime!) > const Duration(milliseconds: 600)) {
      _buffer.clear();
    }
    _lastCharTime = now;

    // Se detectou Enter (fim da leitura da tag HID)
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _buffer.toString().trim();
      _buffer.clear();

      if (code.isNotEmpty && _isValidHexUid(code)) {
        _dispatchToTopSubscriber(code.toUpperCase());
        return true;
      }
      return false;
    }

    // Extrai o caractere digitado (ou converte de teclas numéricas/letras caso event.character seja nulo)
    String? char = event.character;
    if (char == null || char.isEmpty) {
      char = _resolveCharacterFromKey(event.logicalKey);
    }

    // Se for hexadecimal (0-9, A-F)
    if (char != null && char.length == 1 && RegExp(r'[0-9a-fA-F]').hasMatch(char)) {
      _buffer.write(char.toUpperCase());
      return false;
    }

    // Se não for tecla modificadora (Shift, Ctrl, Alt, CapsLock) e não for quebra de linha, limpa
    if (event.logicalKey != LogicalKeyboardKey.shiftLeft &&
        event.logicalKey != LogicalKeyboardKey.shiftRight &&
        event.logicalKey != LogicalKeyboardKey.capsLock &&
        event.logicalKey != LogicalKeyboardKey.numLock &&
        event.logicalKey != LogicalKeyboardKey.controlLeft &&
        event.logicalKey != LogicalKeyboardKey.controlRight) {
      if (char != null && char.isNotEmpty && !char.contains(RegExp(r'[\r\n]'))) {
        _buffer.clear();
      }
    }

    return false;
  }

  static String? _resolveCharacterFromKey(LogicalKeyboardKey key) {
    // 1. Tenta pegar direto do label da tecla se for um único caractere hex
    final label = key.keyLabel;
    if (label.length == 1 && RegExp(r'^[0-9a-fA-F]$').hasMatch(label)) {
      return label.toUpperCase();
    }

    // 2. Mapeamento explícito de dígitos normais e do teclado numérico
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) return '0';
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) return '1';
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) return '2';
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) return '3';
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) return '4';
    if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) return '5';
    if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) return '6';
    if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) return '7';
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) return '8';
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) return '9';

    // 3. Letras hexadecimais A-F
    if (key == LogicalKeyboardKey.keyA) return 'A';
    if (key == LogicalKeyboardKey.keyB) return 'B';
    if (key == LogicalKeyboardKey.keyC) return 'C';
    if (key == LogicalKeyboardKey.keyD) return 'D';
    if (key == LogicalKeyboardKey.keyE) return 'E';
    if (key == LogicalKeyboardKey.keyF) return 'F';

    // 4. Fallback por faixa ASCII do keyId
    final id = key.keyId;
    if (id >= 0x30 && id <= 0x39) return String.fromCharCode(id);
    if (id >= 0x41 && id <= 0x46) return String.fromCharCode(id);
    if (id >= 0x61 && id <= 0x66) return String.fromCharCode(id - 0x20);

    return null;
  }

  static bool _isValidHexUid(String code) {
    return RegExp(r'^[0-9a-fA-F]{4,32}$').hasMatch(code);
  }

  /// Método para simulação em ambiente de desenvolvimento sem leitor físico
  void simulateScan(String uid) {
    _dispatchToTopSubscriber(uid.trim().toUpperCase());
  }
}

class _NfcLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (state == AppLifecycleState.resumed && NfcUsbListener._subscribers.isNotEmpty) {
      NfcUsbListener._scheduleNativeAndroidNfcSync(forceRestart: true);
    } else if (state == AppLifecycleState.paused) {
      NfcUsbListener._nativeAndroidNfcActive = false;
    }
  }
}
