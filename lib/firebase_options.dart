import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'core/config/app_config.dart';

/// Opsi Firebase untuk semua platform, dibaca dari `--dart-define`
/// (lihat `.env.example`).
///
/// File ini adalah pengganti sementara hasil `flutterfire configure`.
/// Untuk build produksi, jalankan FlutterFire CLI pada proyek Firebase
/// Anda lalu ganti berkas ini dengan hasil generate tersebut.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return linux;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions belum dikonfigurasi untuk platform ini.',
        );
    }
  }

  static final FirebaseOptions web = _fromEnvironment();

  static final FirebaseOptions android = _fromEnvironment();

  static final FirebaseOptions ios = _fromEnvironment();

  static final FirebaseOptions macos = _fromEnvironment();

  static final FirebaseOptions windows = _fromEnvironment();

  static final FirebaseOptions linux = _fromEnvironment();

  static FirebaseOptions _fromEnvironment() {
    return FirebaseOptions(
      apiKey: AppConfig.firebaseApiKey,
      appId: AppConfig.firebaseAppId,
      messagingSenderId: AppConfig.firebaseMessagingSenderId,
      projectId: AppConfig.firebaseProjectId,
      storageBucket: AppConfig.firebaseStorageBucket.trim().isEmpty
          ? null
          : AppConfig.firebaseStorageBucket,
    );
  }
}
