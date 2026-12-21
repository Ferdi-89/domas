/// Konfigurasi lingkungan aplikasi DOMAS yang dibaca pada compile-time
/// melalui mekanisme Flutter/Dart `--dart-define` atau `--dart-define-from-file=.env`.
///
/// Contoh penggunaan:
/// ```bash
/// flutter run -d chrome --dart-define-from-file=.env
/// ```
class AppConfig {
  const AppConfig._();

  /// Nama aplikasi resmi untuk header/title UI.
  static const String appName = 'DOMAS';

  /// API key proyek Firebase (Authentication + Cloud Firestore).
  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: '',
  );

  /// App ID aplikasi Firebase untuk platform yang sedang dibangun.
  static const String firebaseAppId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '',
  );

  /// Messaging sender ID proyek Firebase.
  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '',
  );

  /// Project ID proyek Firebase.
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: '',
  );

  /// Storage bucket proyek Firebase (opsional).
  static const String firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: '',
  );

  /// Base URL publik aplikasi web untuk menyusun tautan Guest Link
  /// (`/guest/bill/<token>`), misalnya `https://inisiator.app` atau `http://localhost:8080`.
  static const String guestBaseUrl = String.fromEnvironment(
    'GUEST_BASE_URL',
    defaultValue: '',
  );

  /// Mengembalikan `true` apabila kredensial minimal Firebase telah terisi.
  static bool get isFirebaseConfigured =>
      firebaseApiKey.trim().isNotEmpty &&
      firebaseAppId.trim().isNotEmpty &&
      firebaseMessagingSenderId.trim().isNotEmpty &&
      firebaseProjectId.trim().isNotEmpty;

  /// Mengembalikan `true` apabila `GUEST_BASE_URL` telah dikonfigurasi.
  static bool get hasGuestBaseUrl => guestBaseUrl.trim().isNotEmpty;

  /// Memvalidasi konfigurasi Firebase sebelum inisialisasi klien.
  ///
  /// Melempar [StateError] dengan pesan yang jelas bila variabel `--dart-define`
  /// wajib belum disediakan.
  static void validateFirebaseConfig() {
    if (!isFirebaseConfigured) {
      throw StateError(
        'Konfigurasi Firebase belum lengkap. Pastikan FIREBASE_API_KEY, '
        'FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID, dan '
        'FIREBASE_PROJECT_ID diteruskan melalui '
        '--dart-define-from-file=.env atau flag --dart-define.',
      );
    }
  }

  /// Menyusun tautan publik Guest Link untuk [guestToken] (`/guest/bill/<token>`).
  ///
  /// Jika `GUEST_BASE_URL` dikonfigurasi, mengembalikan URL penuh dengan slash
  /// akhir yang dinormalisasi (`<guestBaseUrl>/guest/bill/<token>`). Jika belum
  /// diisi, mengembalikan path relatif `/guest/bill/<token>`.
  static String guestBillUrl(String guestToken) {
    final normalizedToken = guestToken.trim();
    if (normalizedToken.isEmpty) {
      throw ArgumentError.value(
        guestToken,
        'Token guest split bill tidak boleh kosong.',
      );
    }

    final relativePath = '/guest/bill/$normalizedToken';
    final rawBase = guestBaseUrl.trim();
    if (rawBase.isEmpty) {
      return relativePath;
    }

    final normalizedBase = rawBase.replaceFirst(RegExp(r'/+$'), '');
    return '$normalizedBase$relativePath';
  }
}
