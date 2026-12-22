import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/user_profile.dart';

/// Implementasi [AuthRepository] berbasis Firebase Auth + koleksi `users`.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  UserProfile? get currentUser {
    final authUser = _auth.currentUser;
    if (authUser == null) return null;
    return _mapAuthUser(authUser);
  }

  @override
  Stream<UserProfile?> get authStateChanges {
    return _auth.authStateChanges().asyncMap((user) async {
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

      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw const AuthFailure(
          'Registrasi gagal diproses. Silakan coba beberapa saat lagi.',
        );
      }

      if (_auth.currentUser == null) {
        return const SignUpResult(requiresEmailConfirmation: true);
      }

      final profile = await _ensureProfileRow(
        user,
        preferredName: normalizedName,
      );
      return SignUpResult(profile: profile, requiresEmailConfirmation: false);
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
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Sesi masuk tidak valid.');
      }

      return await _ensureProfileRow(user);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile?> signInWithGoogle() async {
    try {
      final User user;
      if (kIsWeb) {
        // Web: popup Firebase, hindari inisialisasi google_sign_in (DWDS hang).
        final credential =
            await _auth.signInWithPopup(GoogleAuthProvider());
        final signedIn = credential.user;
        if (signedIn == null) {
          throw const AuthFailure('Sesi masuk Google tidak valid.');
        }
        user = signedIn;
      } else {
        // google_sign_in 7.x: initialize() wajib sebelum authenticate();
        // authentication hanya menyediakan idToken (tanpa accessToken).
        await GoogleSignIn.instance.initialize();
        final googleUser = await GoogleSignIn.instance.authenticate();
        final credential = GoogleAuthProvider.credential(
          idToken: googleUser.authentication.idToken,
        );
        final signedIn = await _auth.signInWithCredential(credential);
        final current = signedIn.user;
        if (current == null) {
          throw const AuthFailure('Sesi masuk Google tidak valid.');
        }
        user = current;
      }
      return await _ensureProfileRow(user);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'popup-closed-by-user' ||
          error.code == 'cancelled-popup-request') {
        return null;
      }
      throw FailureMapper.fromException(error);
    } on GoogleSignInException catch (error) {
      // Dialog dibatalkan pengguna di Android: null = batal tanpa error UI.
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw FailureMapper.fromException(error);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile?> fetchCurrentProfile() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      return await _ensureProfileRow(user);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<UserProfile> updateProfileName({required String name}) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Sesi pengguna tidak aktif.');
      }

      final normalizedName = name.trim();
      if (normalizedName.length < 2) {
        throw const ValidationFailure('Nama lengkap minimal 2 karakter.');
      }

      await user.updateDisplayName(normalizedName);

      final docRef = _firestore.collection('users').doc(user.uid);
      await docRef.set(<String, dynamic>{
        'id': user.uid,
        'name': normalizedName,
        'email': user.email ?? '',
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      final snap = await docRef.get();
      final data = snap.data();
      if (data == null) {
        return _mapAuthUser(user, preferredName: normalizedName);
      }
      return _mapProfileRow(_normalizeProfileMap(data), fallbackId: user.uid);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> resetPasswordForEmail({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      if (!kIsWeb) {
        // Web tidak menginisialisasi google_sign_in sehingga signOut di
        // sana hanya lewat FirebaseAuth (hindari crash uninitialized).
        await GoogleSignIn.instance.signOut();
      }
      await _auth.signOut();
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
    final docRef = _firestore.collection('users').doc(user.uid);
    final snap = await docRef.get();
    final existing = snap.data();

    if (snap.exists && existing != null) {
      return _mapProfileRow(
        _normalizeProfileMap(existing),
        fallbackId: user.uid,
      );
    }

    final fallback = _mapAuthUser(user, preferredName: preferredName);
    final now = DateTime.now();
    final data = <String, dynamic>{
      'id': user.uid,
      'name': fallback.name,
      'email': fallback.email,
      'created_at': (fallback.createdAt ?? now).toIso8601String(),
      'updated_at': now.toIso8601String(),
    };
    await docRef.set(data);

    return _mapProfileRow(data, fallbackId: user.uid);
  }

  Map<String, dynamic> _normalizeProfileMap(Map<String, dynamic> data) {
    return data.map(
      (key, value) => MapEntry(
        key,
        value is Timestamp ? value.toDate().toIso8601String() : value,
      ),
    );
  }

  UserProfile _mapAuthUser(User user, {String? preferredName}) {
    final rawName = (preferredName ?? user.displayName ?? '').trim();
    final email = (user.email ?? '').trim();
    final displayName = rawName.isNotEmpty
        ? rawName
        : (email.contains('@') ? email.split('@').first : 'Mahasiswa');

    return UserProfile(
      id: user.uid,
      name: displayName,
      email: email,
      createdAt: user.metadata.creationTime,
    );
  }

  UserProfile _mapProfileRow(Map<String, dynamic> row, {String? fallbackId}) {
    return UserProfile(
      id: (row['id'] ?? fallbackId ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      email: (row['email'] ?? '').toString(),
      createdAt: DateTime.tryParse((row['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((row['updated_at'] ?? '').toString()),
    );
  }
}

/// Repositori fallback ketika variabel `--dart-define` Firebase belum diisi.
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  static const AuthFailure _unconfiguredError = AuthFailure(
    'Konfigurasi Firebase (.env / --dart-define) belum tersedia. '
    'Jalankan aplikasi dengan FIREBASE_API_KEY, FIREBASE_APP_ID, '
    'FIREBASE_MESSAGING_SENDER_ID, dan FIREBASE_PROJECT_ID.',
    code: 'firebase_unconfigured',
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
  Future<UserProfile?> signInWithGoogle() async {
    throw _unconfiguredError;
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<UserProfile> updateProfileName({required String name}) async {
    throw _unconfiguredError;
  }
}
