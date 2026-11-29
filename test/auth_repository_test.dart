import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/repositories/auth_repository.dart';

void main() {
  test('auth errors map to friendly messages', () {
    expect(
      authErrorMessage(Exception('AuthException: Invalid login credentials')),
      'Invalid email or password.',
    );
    expect(
      authErrorMessage(Exception('User already registered')),
      'An account with this email already exists.',
    );
    expect(
      authErrorMessage(Exception('Password should be at least 6 characters')),
      'Password is too weak. Use at least 6 characters.',
    );
    expect(
      authErrorMessage(Exception('Failed host lookup')),
      'Cannot reach the server. Check your connection and Supabase config.',
    );
    expect(
      authErrorMessage(const AuthFailure('Custom message')),
      'Custom message',
    );
  });

  test('unconfigured repository rejects auth actions', () {
    const repository = UnconfiguredAuthRepository();

    expect(repository.isConfigured, isFalse);
    expect(repository.currentUser, isNull);
    expect(
      () => repository.signIn(email: 'test@example.com', password: 'password'),
      throwsA(isA<AuthFailure>()),
    );
    expect(
      () => repository.signUp(email: 'test@example.com', password: 'password'),
      throwsA(isA<AuthFailure>()),
    );
    expect(repository.signOut, throwsA(isA<AuthFailure>()));
  });
}
