import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/user_profile.dart';

/// Implementasi [AuthRepository] berbasis Supabase Auth + tabel `public.users`.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  UserProfile? get currentUser {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    return _mapAuthUser(authUser);
  }

  @override
  Stream<UserProfile?> get authStateChanges {
    return _client.auth.onAuthStateChange.asyncMap((authState) async {
      final user = authState.session?.user ?? _client.auth.currentUser;
      if (user == null) return null;
      return _loadProfileSafely(user);
    });
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final normalizedName = name.trim();
      final normalizedEmail = email.trim().toLowerCase();

      final response = await _client.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: <String, dynamic>{'name': normalizedName},
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure(
          'Registrasi gagal diproses. Silakan coba beberapa saat lagi.',
        );
      }

      if (response.session == null) {
        return const SignUpResult(requiresEmailConfirmation: true);
      }

      final profile = await _ensureProfileRow(
        user,
        preferredName: normalizedName,
      );
      return SignUpResult(
        profile: profile,
        requiresEmailConfirmation: false,
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Sesi masuk tidak valid.');
      }

      return await _ensureProfileRow(user);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile?> fetchCurrentProfile() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) return null;
      return await _ensureProfileRow(user);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile> updateProfileName({required String name}) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Sesi pengguna tidak aktif.');
      }

      final normalizedName = name.trim();
      if (normalizedName.length < 2) {
        throw const ValidationFailure('Nama lengkap minimal 2 karakter.');
      }

      await _client.auth.updateUser(
        UserAttributes(data: <String, dynamic>{'name': normalizedName}),
      );

      final row = await _client
          .from('users')
          .upsert(<String, dynamic>{
            'id': user.id,
            'name': normalizedName,
            'email': user.email ?? '',
          })
          .select()
          .single();

      return _mapProfileRow(row);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> resetPasswordForEmail({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  Future<UserProfile> _loadProfileSafely(User user) async {
    try {
      return await _ensureProfileRow(user);
    } catch (_) {
      return _mapAuthUser(user);
    }
  }

  Future<UserProfile> _ensureProfileRow(
    User user, {
    String? preferredName,
  }) async {
    final existing = await _client
        .from('users')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (existing != null) {
      return _mapProfileRow(existing);
    }

    final fallback = _mapAuthUser(user, preferredName: preferredName);
    final inserted = await _client
        .from('users')
        .upsert(<String, dynamic>{
          'id': user.id,
          'name': fallback.name,
          'email': fallback.email,
        })
        .select()
        .single();

    return _mapProfileRow(inserted);
  }

  UserProfile _mapAuthUser(User user, {String? preferredName}) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final rawName = (preferredName ??
            metadata['name']?.toString() ??
            metadata['full_name']?.toString() ??
            '')
        .trim();
    final email = (user.email ?? '').trim();
    final displayName = rawName.isNotEmpty
        ? rawName
        : (email.contains('@') ? email.split('@').first : 'Mahasiswa');

    return UserProfile(
      id: user.id,
      name: displayName,
      email: email,
      createdAt: DateTime.tryParse(user.createdAt),
    );
  }

  UserProfile _mapProfileRow(Map<String, dynamic> row) {
    return UserProfile(
      id: row['id'].toString(),
      name: (row['name'] ?? '').toString(),
      email: (row['email'] ?? '').toString(),
      createdAt: DateTime.tryParse((row['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((row['updated_at'] ?? '').toString()),
    );
  }
}

/// Repositori fallback ketika variabel `--dart-define` Supabase belum diisi.
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  static const AuthFailure _unconfiguredError = AuthFailure(
    'Konfigurasi Supabase (.env / --dart-define) belum tersedia. '
    'Jalankan aplikasi dengan SUPABASE_URL dan SUPABASE_ANON_KEY.',
    code: 'supabase_unconfigured',
  );

  @override
  UserProfile? get currentUser => null;

  @override
  Stream<UserProfile?> get authStateChanges =>
      const Stream<UserProfile?>.empty();

  @override
  Future<UserProfile?> fetchCurrentProfile() async => null;

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    throw _unconfiguredError;
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    throw _unconfiguredError;
  }

  @override
  Future<void> resetPasswordForEmail({required String email}) async {
    throw _unconfiguredError;
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<UserProfile> updateProfileName({required String name}) async {
    throw _unconfiguredError;
  }
}
