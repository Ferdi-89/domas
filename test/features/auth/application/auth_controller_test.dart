import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:domas/core/errors/app_failure.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/auth_repository.dart';
import 'package:domas/features/auth/domain/user_profile.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({UserProfile? initialUser, this.requireConfirmation = false})
      : _currentUser = initialUser;

  final bool requireConfirmation;
  UserProfile? _currentUser;
  final StreamController<UserProfile?> _controller =
      StreamController<UserProfile?>.broadcast();

  bool shouldThrowOnSignIn = false;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  Stream<UserProfile?> get authStateChanges => _controller.stream;

  @override
  Future<UserProfile?> fetchCurrentProfile() async => _currentUser;

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (shouldThrowOnSignIn) {
      throw const AuthFailure('Email atau kata sandi salah.');
    }
    final user = UserProfile(
      id: 'user-1',
      name: 'Raka Pratama',
      email: email.trim().toLowerCase(),
      createdAt: DateTime(2026, 11, 1),
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    if (requireConfirmation) {
      return const SignUpResult(requiresEmailConfirmation: true);
    }
    final user = UserProfile(
      id: 'user-new',
      name: name.trim(),
      email: email.trim().toLowerCase(),
      createdAt: DateTime(2026, 11, 29),
    );
    _currentUser = user;
    _controller.add(user);
    return SignUpResult(profile: user, requiresEmailConfirmation: false);
  }

  @override
  Future<UserProfile> updateProfileName({required String name}) async {
    final current = _currentUser;
    if (current == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    final updated = current.copyWith(name: name.trim());
    _currentUser = updated;
    _controller.add(updated);
    return updated;
  }

  @override
  Future<UserProfile?> signInWithGoogle() async {
    final user = UserProfile(
      id: 'user-google',
      name: 'Raka Pratama',
      email: 'raka@gmail.com',
      createdAt: DateTime(2026, 11, 1),
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> resetPasswordForEmail({required String email}) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  group('AuthController', () {
    test('signIn transitions to authenticated and signOut resets state',
        () async {
      final repo = FakeAuthRepository();
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      expect(container.read(authControllerProvider).isAuthenticated, isFalse);

      final ok = await container.read(authControllerProvider.notifier).signIn(
            email: 'raka@kampus.id',
            password: 'secret123',
          );

      expect(ok, isTrue);
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.user?.name, 'Raka Pratama');

      await container.read(authControllerProvider.notifier).signOut();
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(container.read(authControllerProvider).user, isNull);
    });

    test('signIn failure sets user-friendly errorMessage', () async {
      final repo = FakeAuthRepository()..shouldThrowOnSignIn = true;
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final ok = await container.read(authControllerProvider.notifier).signIn(
            email: 'raka@kampus.id',
            password: 'wrong',
          );

      expect(ok, isFalse);
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isFalse);
      expect(state.errorMessage, 'Email atau kata sandi salah.');
    });

    test('signUp handles email confirmation flow', () async {
      final repo = FakeAuthRepository(requireConfirmation: true);
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final result =
          await container.read(authControllerProvider.notifier).signUp(
                name: 'Alya Dhiya',
                email: 'alya@kampus.id',
                password: 'password123',
              );

      expect(result?.requiresEmailConfirmation, isTrue);
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isFalse);
      expect(state.infoMessage, isNotNull);
    });

    test('signInWithGoogle transitions to authenticated', () async {
      final repo = FakeAuthRepository();
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final ok =
          await container.read(authControllerProvider.notifier).signInWithGoogle();

      expect(ok, isTrue);
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.user?.email, 'raka@gmail.com');
    });

    test('updateProfileName updates authenticated user name', () async {
      final repo = FakeAuthRepository(
        initialUser: const UserProfile(
          id: 'u1',
          name: 'Raka',
          email: 'raka@kampus.id',
        ),
      );
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final ok = await container
          .read(authControllerProvider.notifier)
          .updateProfileName('Raka Pratama');

      expect(ok, isTrue);
      expect(
        container.read(authControllerProvider).user?.name,
        'Raka Pratama',
      );
    });
  });
}
