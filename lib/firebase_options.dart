// Configuração segura do Firebase: chaves injetadas via --dart-define
// (GitHub Secrets em CI/CD ou --dart-define-from-file=.env.firebase.json localmente).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const String _webApiKey =
      String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const String _androidApiKey =
      String.fromEnvironment('FIREBASE_ANDROID_API_KEY');

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions: Linux utiliza o cliente REST do Firestore.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions não está configurado para esta plataforma.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: _webApiKey,
    appId: '1:460047173431:web:d2c26e26fbc467d5773cb2',
    messagingSenderId: '460047173431',
    projectId: 'talentos-f34f3',
    authDomain: 'talentos-f34f3.firebaseapp.com',
    storageBucket: 'talentos-f34f3.firebasestorage.app',
    measurementId: 'G-9P2J905V81',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _androidApiKey,
    appId: '1:460047173431:android:a450fc3519ab73a0773cb2',
    messagingSenderId: '460047173431',
    projectId: 'talentos-f34f3',
    storageBucket: 'talentos-f34f3.firebasestorage.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: _webApiKey,
    appId: '1:460047173431:web:203a6ae8a6f2d90a773cb2',
    messagingSenderId: '460047173431',
    projectId: 'talentos-f34f3',
    authDomain: 'talentos-f34f3.firebaseapp.com',
    storageBucket: 'talentos-f34f3.firebasestorage.app',
    measurementId: 'G-2JSXY76E2Q',
  );
}
