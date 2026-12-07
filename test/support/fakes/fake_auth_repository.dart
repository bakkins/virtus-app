import 'dart:async';

import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/repositories/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.user,
    this.signInError,
    this.signUpError,
    this.resetPasswordError,
  });

  AuthUser? user;
  final AuthFailure? signInError;
  final AuthFailure? signUpError;
  final AuthFailure? resetPasswordError;
  AuthFailure? deleteAccountError;
  int resetPasswordCalls = 0;
  int deleteAccountCalls = 0;
  String? lastResetEmail;

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  @override
  bool get isConfigured => true;

  @override
  AuthUser? get currentUser => user;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (signInError != null) throw signInError!;
    _emit(AuthUser(id: 'user-1', email: email));
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    if (signUpError != null) throw signUpError!;
    _emit(AuthUser(id: 'user-1', email: email));
  }

  @override
  Future<void> signOut() async {
    _emit(null);
  }

  @override
  Future<void> resetPassword(String email) async {
    resetPasswordCalls++;
    lastResetEmail = email;
    if (resetPasswordError != null) throw resetPasswordError!;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalls++;
    if (deleteAccountError != null) throw deleteAccountError!;
    _emit(null);
  }

  void dispose() {
    _controller.close();
  }

  void emitUser(AuthUser? user) => _emit(user);

  void _emit(AuthUser? value) {
    user = value;
    _controller.add(value);
  }
}
