import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Representasi error domain yang ramah pengguna di seluruh lapisan aplikasi.
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => 'AppFailure($code): $message';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Koneksi internet bermasalah. Periksa jaringan lalu coba lagi.',
    Object? cause,
  ]) : super(code: 'network_error', cause: cause);
}

final class AuthFailure extends AppFailure {
  const AuthFailure(super.message, {super.code, super.cause});
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.code});
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(super.message, {super.code, super.cause});
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([
    super.message = 'Data yang diminta tidak ditemukan.',
  ]) : super(code: 'not_found');
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure([
    super.message = 'Terjadi kesalahan tak terduga. Silakan coba lagi.',
    Object? cause,
  ]) : super(code: 'unexpected', cause: cause);
}

/// Memetakan exception dari Firebase/jaringan ke [AppFailure] berbahasa Indonesia.
class FailureMapper {
  const FailureMapper._();

  static AppFailure fromException(Object error) {
    if (error is AppFailure) return error;

    if (error is SocketException || error is TimeoutException) {
      return NetworkFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        error,
      );
    }

    if (error is FirebaseAuthException) {
      return AuthFailure(
        _mapAuthMessage(error.message ?? '', code: error.code),
        code: error.code,
        cause: error,
      );
    }

    if (error is FirebaseException) {
      return _mapFirebase(error);
    }

    if (error is ArgumentError || error is FormatException) {
      return ValidationFailure(error.toString());
    }

    return UnexpectedFailure(
      'Terjadi kendala saat memproses permintaan.',
      error,
    );
  }

  static String _mapAuthMessage(String raw, {String? code}) {
    final lower = raw.toLowerCase();
    if (code == 'invalid-credential' ||
        code == 'invalid_credentials' ||
        code == 'wrong-password' ||
        code == 'user-not-found' ||
        lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (code == 'email-already-in-use' ||
        code == 'user_already_exists' ||
        lower.contains('already registered') ||
        lower.contains('already exists') ||
        lower.contains('email address is already in use')) {
      return 'Email sudah terdaftar. Silakan masuk dengan akun tersebut.';
    }
    if (code == 'invalid-email') {
      return 'Format email tidak valid.';
    }
    if (code == 'user-disabled') {
      return 'Akun ini telah dinonaktifkan. Hubungi dukungan untuk bantuan.';
    }
    if (code == 'too-many-requests') {
      return 'Terlalu banyak percobaan. Silakan tunggu beberapa saat lalu coba lagi.';
    }
    if (code == 'network-request-failed') {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }
    // Kata sandi lemah hanya ditolak saat registrasi/ubah kata sandi.
    // Jangan samarkan error login lain dengan pesan ini hanya karena
    // pesannya mengandung kata "password".
    if (code == 'weak-password' ||
        code == 'weak_password' ||
        lower.contains('password should be') ||
        lower.contains('weak password')) {
      return _weakPasswordMessage(lower);
    }
    return raw.isNotEmpty ? raw : 'Autentikasi gagal. Silakan coba lagi.';
  }

  static String _weakPasswordMessage(String lower) {
    if (lower.contains('pwned') ||
        lower.contains('compromised') ||
        lower.contains('known to be')) {
      return 'Kata sandi ini pernah bocor dalam kebocoran data. '
          'Gunakan kata sandi lain yang unik.';
    }
    final lengthMatch = RegExp(r'at least (\d+)').firstMatch(lower);
    if (lengthMatch != null) {
      return 'Kata sandi terlalu pendek. '
          'Gunakan minimal ${lengthMatch.group(1)} karakter.';
    }
    if (lower.contains('symbol')) {
      return 'Kata sandi harus mengandung simbol (mis. !, @, #).';
    }
    if (lower.contains('digit') || lower.contains('number')) {
      return 'Kata sandi harus mengandung angka.';
    }
    if (lower.contains('letter') ||
        lower.contains('lower') ||
        lower.contains('upper')) {
      return 'Kata sandi harus mengandung kombinasi huruf besar dan kecil.';
    }
    return 'Kata sandi belum memenuhi persyaratan keamanan.';
  }

  static AppFailure _mapFirebase(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
      case 'unauthenticated':
        return AuthFailure(
          'Anda tidak memiliki izin untuk mengakses atau mengubah data ini.',
          code: error.code,
          cause: error,
        );
      case 'not-found':
        return NotFoundFailure();
      case 'unavailable':
        return NetworkFailure(
          'Layanan tidak tersedia saat ini. Silakan coba lagi sesaat.',
          error,
        );
      case 'already-exists':
        return const ValidationFailure(
          'Data duplikat terdeteksi untuk kombinasi yang sudah ada.',
          code: 'already-exists',
        );
      default:
        return DatabaseFailure(
          error.message?.isNotEmpty == true
              ? error.message!
              : 'Gagal menyimpan atau mengambil data dari database.',
          code: error.code,
          cause: error,
        );
    }
  }
}
