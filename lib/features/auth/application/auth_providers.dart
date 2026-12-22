import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/user_profile.dart';

enum AuthStatus { unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  const AuthState.unauthenticated({
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  })  : status = AuthStatus.unauthenticated,
        user = null;

  const AuthState.authenticated(
    UserProfile this.user, {
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  }) : status = AuthStatus.authenticated;

  final AuthStatus status;
  final UserProfile? user;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? user,
    bool clearUser = false,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  final firestore = ref.watch(firestoreProvider);
  if (auth == null || firestore == null) {
    return const UnconfiguredAuthRepository();
  }
  return FirebaseAuthRepository(auth, firestore);
});

class AuthController extends Notifier<AuthState> {
  StreamSubscription<UserProfile?>? _subscription;

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final repo = ref.watch(authRepositoryProvider);

    _subscription?.cancel();
    _subscription = repo.authStateChanges.listen((profile) {
      if (profile != null) {
        state = AuthState.authenticated(profile);
      } else {
        state = const AuthState.unauthenticated();
      }
    });

    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });

    final current = repo.currentUser;
    if (current != null) {
      Future<void>.microtask(refreshProfile);
      return AuthState.authenticated(current);
    }
    return const AuthState.unauthenticated();
  }

  void clearMessages() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refreshProfile() async {
    try {
      final profile = await _repository.fetchCurrentProfile();
      if (profile != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: profile,
        );
      }
    } catch (_) {
      // Abaikan kegagalan sinkronisasi background bila sesi lokal tetap valid.
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final profile = await _repository.signIn(
        email: email,
        password: password,
      );
      state = AuthState.authenticated(profile);
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }

  /// Masuk/daftar dengan Google. Mengembalikan `false` bila dibatalkan
  /// pengguna (tanpa pesan error) atau gagal (pesan error terisi).
  Future<bool> signInWithGoogle() async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final profile = await _repository.signInWithGoogle();
      if (profile == null) {
        state = state.copyWith(isSubmitting: false);
        return false;
      }
      state = AuthState.authenticated(profile);
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }

  Future<SignUpResult?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final result = await _repository.signUp(
        name: name,
        email: email,
        password: password,
      );

      if (result.requiresEmailConfirmation) {
        state = const AuthState.unauthenticated(
          infoMessage:
              'Registrasi berhasil! Silakan cek email Anda untuk konfirmasi akun sebelum masuk.',
        );
      } else if (result.profile != null) {
        state = AuthState.authenticated(result.profile!);
      } else {
        state = state.copyWith(isSubmitting: false);
      }
      return result;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return null;
    }
  }

  Future<bool> updateProfileName(String name) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final updated = await _repository.updateProfileName(name: name);
      state = AuthState.authenticated(
        updated,
        infoMessage: 'Nama profil berhasil diperbarui.',
      );
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }

  Future<bool> resetPasswordForEmail(String email) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.resetPasswordForEmail(email: email);
      state = state.copyWith(
        isSubmitting: false,
        infoMessage:
            'Tautan atur ulang kata sandi telah dikirim ke ${email.trim().toLowerCase()}.',
      );
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.signOut();
      state = const AuthState.unauthenticated(
        infoMessage: 'Anda telah keluar dari sesi DOMAS.',
      );
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Listenable untuk memberi tahu `GoRouter` agar mengevaluasi ulang redirect guard
/// setiap kali status autentikasi berubah.
class AuthRouterNotifier extends ChangeNotifier {
  AuthRouterNotifier(Ref ref) {
    ref.listen<AuthStatus>(
      authControllerProvider.select((state) => state.status),
      (_, _) => notifyListeners(),
    );
  }
}

final authRouterNotifierProvider = Provider<AuthRouterNotifier>((ref) {
  final notifier = AuthRouterNotifier(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});
