import 'package:flutter_test/flutter_test.dart';
import 'package:domas/features/auth/domain/auth_validators.dart';
import 'package:domas/features/auth/domain/user_profile.dart';

void main() {
  group('UserProfile.initials', () {
    test('returns first and last initials for multi-word names', () {
      const user = UserProfile(
        id: 'u1',
        name: 'Raka Pratama',
        email: 'raka@kampus.id',
      );
      expect(user.initials, 'RP');
    });

    test('returns first two letters for single-word names', () {
      const user = UserProfile(
        id: 'u2',
        name: 'Alya',
        email: 'alya@kampus.id',
      );
      expect(user.initials, 'AL');
    });

    test('falls back to email initial when name is blank', () {
      const user = UserProfile(
        id: 'u3',
        name: '   ',
        email: 'ferdi@kampus.id',
      );
      expect(user.initials, 'F');
    });
  });

  group('AuthValidators', () {
    test('validates name length', () {
      expect(AuthValidators.validateName(''), isNotNull);
      expect(AuthValidators.validateName('A'), isNotNull);
      expect(AuthValidators.validateName('Raka Pratama'), isNull);
    });

    test('validates email format', () {
      expect(AuthValidators.validateEmail(''), isNotNull);
      expect(AuthValidators.validateEmail('bukan-email'), isNotNull);
      expect(AuthValidators.validateEmail('raka@kampus.id'), isNull);
    });

    test('validates password and confirm password', () {
      expect(AuthValidators.validatePassword(''), isNotNull);
      expect(AuthValidators.validatePassword('1', isSignUp: true), isNotNull);
      expect(AuthValidators.validatePassword('12345'), isNull);
      expect(AuthValidators.validatePassword('123456', isSignUp: true), isNull);
      expect(
        AuthValidators.validateConfirmPassword('123456', '654321'),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('123456', '123456'),
        isNull,
      );
    });
  });
}
