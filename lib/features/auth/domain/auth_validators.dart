/// Validator murni untuk form autentikasi & profil (`UC-01` - `UC-03`).
class AuthValidators {
  const AuthValidators._();

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Nama lengkap wajib diisi.';
    if (trimmed.length < 2) return 'Nama lengkap minimal 2 karakter.';
    if (trimmed.length > 100) return 'Nama lengkap maksimal 100 karakter.';
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Email wajib diisi.';
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  static String? validatePassword(String? value, {bool isSignUp = false}) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Kata sandi wajib diisi.';
    // Batas minimum default Firebase Auth; aturan lebih ketat (mis. simbol
    // atau cek kebocoran) tetap ditangani respons `weak_password` server.
    if (isSignUp && raw.length < 6) {
      return 'Kata sandi minimal 6 karakter.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Konfirmasi kata sandi wajib diisi.';
    if (raw != password) return 'Konfirmasi kata sandi tidak cocok.';
    return null;
  }
}
