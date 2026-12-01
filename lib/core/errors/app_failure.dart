import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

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

/// Memetakan exception dari Supabase/jaringan ke [AppFailure] berbahasa Indonesia.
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

    if (error is AuthException) {
      return AuthFailure(
        _mapAuthMessage(error.message),
        code: error.statusCode,
        cause: error,
      );
    }

    if (error is PostgrestException) {
      return _mapPostgrest(error);
    }

    if (error is ArgumentError || error is FormatException) {
      return ValidationFailure(error.toString());
    }

    return UnexpectedFailure(
      'Terjadi kendala saat memproses permintaan.',
      error,
    );
  }

  static String _mapAuthMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (lower.contains('already registered') ||
        lower.contains('already exists')) {
      return 'Email sudah terdaftar. Silakan masuk dengan akun tersebut.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Periksa kotak masuk Anda.';
    }
    if (lower.contains('password')) {
      return 'Kata sandi belum memenuhi persyaratan keamanan.';
    }
    return raw;
  }

  static AppFailure _mapPostgrest(PostgrestException error) {
    if (error.code == '23505') {
      return const ValidationFailure(
        'Data duplikat terdeteksi untuk kombinasi yang sudah ada.',
        code: '23505',
      );
    }
    if (error.code == '23503') {
      return const ValidationFailure(
        'Data masih terkait dengan entri lain dan tidak dapat dihapus/diubah.',
        code: '23503',
      );
    }
    if (error.code == 'PGRST116') {
      return const NotFoundFailure();
    }
    if (error.code == '42501') {
      return const AuthFailure(
        'Anda tidak memiliki izin untuk mengakses atau mengubah data ini.',
        code: '42501',
      );
    }
    return DatabaseFailure(
      error.message.isNotEmpty
          ? error.message
          : 'Gagal menyimpan atau mengambil data dari database.',
      code: error.code,
      cause: error,
    );
  }
}
