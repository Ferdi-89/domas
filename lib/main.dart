import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  await initializeDateFormatting('id_ID');

  // Inisialisasi Firebase bila konfigurasi tersedia, dari --dart-define
  // (.env) maupun hasil `flutterfire configure`. Bila belum tersedia,
  // aplikasi tetap jalan dengan repositori Unconfigured (mode lokal).
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (!kIsWeb) {
      // google_sign_in 7.x wajib initialize() sebelum authenticate().
      // Di Web sengaja dilewati: sign-in memakai popup FirebaseAuth.
      await GoogleSignIn.instance.initialize();
    }
  } catch (_) {
    if (AppConfig.isFirebaseConfigured) {
      AppConfig.validateFirebaseConfig();
      rethrow;
    }
  }

  runApp(
    const ProviderScope(
      child: InisiatorApp(),
    ),
  );
}
