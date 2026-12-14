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

  /// URL proyek Supabase (mis. `https://<project-ref>.supabase.co`).
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  /// Anon / publishable key proyek Supabase.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Base URL publik aplikasi web untuk menyusun tautan Guest Link
  /// (`/guest/bill/<token>`), misalnya `https://inisiator.app` atau `http://localhost:8080`.
  static const String guestBaseUrl = String.fromEnvironment(
    'GUEST_BASE_URL',
    defaultValue: '',
  );

  /// Mengembalikan `true` apabila kredensial minimal Supabase telah terisi.
  static bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Mengembalikan `true` apabila `GUEST_BASE_URL` telah dikonfigurasi.
  static bool get hasGuestBaseUrl => guestBaseUrl.trim().isNotEmpty;

  /// Memvalidasi konfigurasi Supabase sebelum inisialisasi klien.
  ///
  /// Melempar [StateError] dengan pesan yang jelas bila variabel `--dart-define`
  /// wajib belum disediakan atau format `SUPABASE_URL` tidak valid.
  static void validateSupabaseConfig() {
    final trimmedUrl = supabaseUrl.trim();
    final trimmedKey = supabaseAnonKey.trim();

    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) {
      throw StateError(
        'Konfigurasi Supabase belum lengkap. Pastikan SUPABASE_URL dan '
        'SUPABASE_ANON_KEY diteruskan melalui --dart-define-from-file=.env '
        'atau flag --dart-define.',
      );
    }

    final parsed = Uri.tryParse(trimmedUrl);
    if (parsed == null ||
        !(parsed.isScheme('https') || parsed.isScheme('http')) ||
        parsed.host.isEmpty) {
      throw StateError(
        'SUPABASE_URL tidak valid: "$trimmedUrl". Gunakan URL penuh seperti '
        'https://<project-ref>.supabase.co.',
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
        'guestToken',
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
