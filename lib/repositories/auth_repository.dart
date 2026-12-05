import 'package:virtus_app/models/auth_user.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => 'AuthFailure: $message';
}

String authErrorMessage(Object error) {
  if (error is AuthFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('invalid login credentials') ||
      message.contains('invalid email or password')) {
    return 'Invalid email or password.';
  }
  if (message.contains('user already registered') ||
      message.contains('already registered')) {
    return 'An account with this email already exists.';
  }
  if (message.contains('password should be at least') ||
      message.contains('weak password') ||
      message.contains('password is too short')) {
    return 'Password is too weak. Use at least 6 characters.';
  }
  if (message.contains('email not confirmed')) {
    return 'Confirm your email before signing in.';
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not complete the request. Please try again.';
}

abstract class AuthRepository {
  bool get isConfigured;

  AuthUser? get currentUser;

  Stream<AuthUser?> authStateChanges();

  Future<void> signUp({required String email, required String password});

  Future<void> signIn({required String email, required String password});

  Future<void> signOut();

  Future<void> resetPassword(String email);

  Future<void> deleteAccount();
}

class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  @override
  bool get isConfigured => false;

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> authStateChanges() => const Stream<AuthUser?>.empty();

  @override
  Future<void> signUp({required String email, required String password}) {
    throw const AuthFailure(
      'Online features are not configured. Add Supabase values to run with dart-define.',
    );
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    throw const AuthFailure(
      'Online features are not configured. Add Supabase values to run with dart-define.',
    );
  }

  @override
  Future<void> signOut() {
    throw const AuthFailure(
      'Online features are not configured. Add Supabase values to run with dart-define.',
    );
  }

  @override
  Future<void> resetPassword(String email) {
    throw const AuthFailure(
      'Online features are not configured. Add Supabase values to run with dart-define.',
    );
  }

  @override
  Future<void> deleteAccount() {
    throw const AuthFailure(
      'Online features are not configured. Add Supabase values to run with dart-define.',
    );
  }
}
