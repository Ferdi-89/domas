import 'user_profile.dart';

/// Kontrak repositori autentikasi dan manajemen profil pengguna (`UC-01` - `UC-03`).
abstract interface class AuthRepository {
  /// Mengembalikan pengguna yang sedang aktif pada sesi lokal, atau `null`.
  UserProfile? get currentUser;

  /// Aliran perubahan status autentikasi pengguna secara reaktif.
  Stream<UserProfile?> get authStateChanges;

  /// `UC-01`: Mendaftarkan akun mahasiswa baru.
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  });

  /// `UC-02`: Masuk dengan email dan kata sandi serta memulihkan profil.
  Future<UserProfile> signIn({
    required String email,
    required String password,
  });

  /// Masuk dengan Google (popup di Web, `google_sign_in` di Android).
  /// Mengembalikan `null` bila pengguna membatalkan dialog pemilihan akun.
  Future<UserProfile?> signInWithGoogle();

  /// Mengambil atau menyinkronkan profil pengguna aktif dari `users/{uid}`.
  Future<UserProfile?> fetchCurrentProfile();

  /// Memperbarui nama tampilan pengguna pada `users/{uid}` dan metadata Auth.
  Future<UserProfile> updateProfileName({required String name});

  /// Mengirimkan tautan atur ulang kata sandi ke email pengguna.
  Future<void> resetPasswordForEmail({required String email});

  /// `UC-03`: Keluar dari sesi aktif.
  Future<void> signOut();
}
